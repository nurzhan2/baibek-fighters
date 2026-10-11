"""API приложения для сотрудников Baibek Staff (s10): вход, сканер QR, ручная отметка, продажа абонемента,
клиенты, «Сегодня», группа на занятие. Права проверяются здесь, на сервере; каждое действие — в журнал
(audit_log, source=staff_app) для аналитики s11."""
import secrets
from datetime import date, time, timedelta
from typing import Annotated

from fastapi import APIRouter, Depends, Header, HTTPException, Query, Request
from pydantic import BaseModel, Field, StringConstraints
from sqlalchemy import func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.db import get_session
from app.deps import api_error
from app.models import (Attendance, Membership, Payment, Plan, Profile, ScheduleSlot, Section, Staff,
                        TrainerNote, User, UserAchievement)
from app.security import STAFF_ACCESS, STAFF_REFRESH, create_staff_tokens, decode_token, verify_password
from app.services import achievements, promos, ratelimit
from app.services.attendance import check_in
from app.services.audit import audit
from app.services.memberships import effective_status, membership_dict, profile_memberships, record_sale
from app.services.notifications import notify
from app.services.schedule import occurrence, slot_active_on
from app.services.staff_app import (SALE_METHODS, can, cash_summary, focus_slot, main_membership, profile_brief,
                                    replay_get, replay_put, roster, staff_classes, staff_dict, trainer_sections)
from app.services.streaks import recalculate, streak_dict
from app.timeutil import combine_local, local_now, local_today, to_local

router = APIRouter(prefix="/staff", tags=["staff"])
SRC = "staff_app"


# ---------- авторизация ----------
async def current_staff_api(authorization: str | None = Header(default=None),
                            session: AsyncSession = Depends(get_session)) -> Staff:
    if not authorization or not authorization.lower().startswith("bearer "):
        raise api_error(401, "unauthorized", "Требуется авторизация")
    data = decode_token(authorization[7:].strip(), STAFF_ACCESS)
    if data is None:
        raise api_error(401, "token_invalid", "Токен недействителен или просрочен")
    staff = await session.get(Staff, int(data["sub"]))
    # отключили в админке или сменили пароль/роль — токен больше не действует
    if staff is None or not staff.active or (staff.token_version or 0) != data.get("ver"):
        raise api_error(401, "token_invalid", "Токен недействителен или просрочен")
    return staff


def _day(day: date | None) -> date:
    """День для «Сегодня»/«Группы»: не дальше года от сегодня (кривая дата не должна давать 400/пустой экран)."""
    today = local_today()
    if day is None:
        return today
    if abs((day - today).days) > 366:
        raise api_error(422, "bad_day", "Дата должна быть в пределах года от сегодня")
    return day


def need(staff: Staff, perm: str) -> None:
    if not can(staff, perm):
        raise api_error(403, "forbidden", "Недостаточно прав")


class LoginBody(BaseModel):
    login: str = Field(min_length=1, max_length=64)  # телефон или логин из админки
    password: str = Field(min_length=1, max_length=128)


class RefreshBody(BaseModel):
    refresh_token: str


def _norm_phone(raw: str) -> str | None:
    digits = "".join(ch for ch in raw if ch.isdigit())
    if len(digits) == 11 and digits[0] in "78":
        return "+7" + digits[1:]
    if len(digits) == 10:
        return "+7" + digits
    return None


@router.post("/auth/login", dependencies=[Depends(ratelimit.limiter("staff-login", 40, 600))])
async def staff_login(body: LoginBody, request: Request, session: AsyncSession = Depends(get_session)):
    ident = body.login.strip()
    ip = request.client.host if request.client else "?"
    keys = (f"staff-login-ip:{ip}", f"staff-login:{ident.lower()}")
    # те же правила, что у входа в админку: 8 неудач за 15 минут блокируют IP и логин
    if any(ratelimit.blocked(k, 8, 900) for k in keys):
        raise api_error(429, "too_many_attempts", "Слишком много попыток, подождите 15 минут")
    phone = _norm_phone(ident)
    q = select(Staff).where(or_(Staff.login == ident, Staff.phone == phone) if phone else Staff.login == ident)
    staff = (await session.execute(q)).scalars().first()
    if staff is None or not staff.active or not verify_password(body.password, staff.password_hash):
        for k in keys:
            ratelimit.hit(k, 10**6, 900)
        raise api_error(401, "bad_credentials", "Неверный телефон/логин или пароль")
    ratelimit.reset(keys[1])
    audit(session, staff.id, "login", f"staff:{staff.id}", "Baibek Staff", source=SRC)
    await session.commit()
    return {**create_staff_tokens(staff.id, staff.token_version or 0), "staff": staff_dict(staff)}


@router.post("/auth/refresh")
async def staff_refresh(body: RefreshBody, session: AsyncSession = Depends(get_session)):
    data = decode_token(body.refresh_token, STAFF_REFRESH)
    staff = await session.get(Staff, int(data["sub"])) if data else None
    if staff is None or not staff.active or (staff.token_version or 0) != data.get("ver"):
        raise api_error(401, "token_invalid", "Войдите заново")
    return create_staff_tokens(staff.id, staff.token_version or 0)


@router.post("/auth/logout")
async def staff_logout(staff: Staff = Depends(current_staff_api), session: AsyncSession = Depends(get_session)):
    """Выход отзывает все токены сотрудника (телефон ресепшена мог остаться у другого человека)."""
    staff.token_version = (staff.token_version or 0) + 1
    audit(session, staff.id, "logout", f"staff:{staff.id}", source=SRC)
    await session.commit()
    return {"ok": True}


@router.get("/me")
async def staff_me(staff: Staff = Depends(current_staff_api)):
    return staff_dict(staff)


# ---------- сканер и ручная отметка ----------
class ScanBody(BaseModel):
    token: str = Field(max_length=300)
    section_id: int | None = None
    request_id: str | None = Field(None, max_length=64)


class CheckinBody(BaseModel):
    profile_id: int
    section_id: int | None = None
    request_id: str | None = Field(None, max_length=64)


async def _enrich(session: AsyncSession, res: dict) -> dict:
    """Экрану результата нужны стрик и остаток даже при отказе (красный экран тоже с фото и именем)."""
    p = res.get("profile")
    if p and "streak" not in res:
        state = await recalculate(session, p["id"], local_today())
        res["streak"] = streak_dict(state)
    if p and "membership" not in res:
        mems = await profile_memberships(session, p["id"])
        m = main_membership(mems, local_today())
        res["membership"] = membership_dict(m) if m else None
    return res


async def _do_checkin(session: AsyncSession, staff: Staff, *, token: str | None = None, profile_id: int | None = None,
                      section_id: int | None = None, request_id: str | None = None) -> dict:
    cached = replay_get(staff.id, request_id)
    if cached is not None:
        return {**cached, "replayed": True}
    allowed = await trainer_sections(session, staff)
    res = await check_in(session, token=token, profile_id=profile_id, section_id=section_id, staff_id=staff.id,
                         allowed_sections=allowed)
    res = await _enrich(session, res)
    target = f"profile:{res['profile']['id']}" if res.get("profile") else ""
    how = "QR" if token is not None else "вручную"
    if res["ok"]:
        audit(session, staff.id, "checkin" if token is not None else "checkin_manual", target,
              f"{how}, {res['section']['name']}", source=SRC)
    elif res["code"] != "choose_section":
        audit(session, staff.id, "checkin_denied", target, f"{how}: {res['code']}", source=SRC)
    await session.commit()
    if res["code"] != "choose_section":
        replay_put(staff.id, request_id, res)
    return res


@router.post("/scan", dependencies=[Depends(ratelimit.limiter("staff-scan", 90, 60, per_token=True))])
async def staff_scan(body: ScanBody, staff: Staff = Depends(current_staff_api),
                     session: AsyncSession = Depends(get_session)):
    need(staff, "scan")
    return await _do_checkin(session, staff, token=body.token.strip(), section_id=body.section_id,
                             request_id=body.request_id)


@router.post("/checkin", dependencies=[Depends(ratelimit.limiter("staff-checkin", 60, 60, per_token=True))])
async def staff_checkin(body: CheckinBody, staff: Staff = Depends(current_staff_api),
                        session: AsyncSession = Depends(get_session)):
    """Ручная отметка (у клиента сел телефон). Кто отметил — в attendances.staff_id и журнале."""
    need(staff, "checkin")
    await _client_or_404(session, staff, body.profile_id)
    return await _do_checkin(session, staff, profile_id=body.profile_id, section_id=body.section_id,
                             request_id=body.request_id)


# ---------- клиенты ----------
async def _client_or_404(session: AsyncSession, staff: Staff, pid: int) -> Profile:
    p = await session.get(Profile, pid)
    if p is None or p.deleted_at is not None:
        raise api_error(404, "client_not_found", "Клиент не найден")
    allowed = await trainer_sections(session, staff)
    if allowed is not None:
        mems = (await session.execute(select(Membership.section_ids).where(Membership.profile_id == pid))).scalars().all()
        atts = (await session.execute(select(Attendance.section_id).where(Attendance.profile_id == pid))).scalars().all()
        if not set(allowed) & ({s for ids in mems for s in ids} | set(atts)):
            raise api_error(403, "forbidden", "Это клиент другой группы")
    return p


@router.get("/clients")
async def staff_clients(q: str = Query("", max_length=64), staff: Staff = Depends(current_staff_api),
                        session: AsyncSession = Depends(get_session)):
    q = q.strip()
    if len(q) < 2:
        return {"items": []}
    digits = "".join(ch for ch in q if ch.isdigit())
    cond = Profile.name.ilike(f"%{q}%")
    if len(digits) >= 3:  # «8 777 12…», «+7 (777)…» — ищем по цифрам без 8/7 в начале
        tail = digits[1:] if len(digits) == 11 and digits[0] in "78" else digits
        cond = or_(cond, User.phone.like(f"%{tail}%"))
    allowed = await trainer_sections(session, staff)
    # тренеру лишних отсекаем уже после выборки (по группам), поэтому берём больше строк — иначе «Айдар» из чужих групп съедал лимит
    rows = (await session.execute(select(Profile, User.phone).join(User, User.id == Profile.user_id).where(
        Profile.deleted_at.is_(None), User.deleted_at.is_(None), cond).order_by(Profile.name, Profile.id)
        .limit(60 if allowed is None else 600))).all()
    ids = [p.id for p, _ in rows]
    mems: dict[int, list[Membership]] = {}
    for m in (await session.execute(select(Membership).where(Membership.profile_id.in_(ids or [0]))
                                    .order_by(Membership.id.desc()))).scalars():
        mems.setdefault(m.profile_id, []).append(m)
    seen_secs: dict[int, set[int]] = {}
    if allowed is not None:
        for pid, sid in (await session.execute(select(Attendance.profile_id, Attendance.section_id).where(
                Attendance.profile_id.in_(ids or [0])))).all():
            seen_secs.setdefault(pid, set()).add(sid)
    today = local_today()
    items = []
    for p, phone in rows:
        ms = mems.get(p.id, [])
        if allowed is not None:
            secs = {s for m in ms for s in m.section_ids} | seen_secs.get(p.id, set())
            if not set(allowed) & secs:
                continue
        m = main_membership(ms, today)
        items.append({**profile_brief(p, phone), "membership": membership_dict(m, today) if m else None})
        if len(items) >= 30:
            break
    return {"items": items}


# имя/заметка из одних пробелов — не имя (s14: профиль без имени «терялся» в поиске и списках)
Name = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=120)]


class ClientCreateBody(BaseModel):
    phone: str = Field(max_length=32)
    name: Name


@router.post("/clients", status_code=201)
async def staff_client_create(body: ClientCreateBody, staff: Staff = Depends(current_staff_api),
                              session: AsyncSession = Depends(get_session)):
    """Клиент пришёл в зал без приложения: аккаунт по телефону, войдёт позже по SMS. Телефон уже есть — вернём его."""
    need(staff, "clients_create")
    phone = _norm_phone(body.phone)
    if phone is None:
        raise api_error(422, "phone_invalid", "Введите номер в формате +7XXXXXXXXXX")
    user = (await session.execute(select(User).where(User.phone == phone))).scalar_one_or_none()
    created = user is None
    if user is not None and user.deleted_at is not None:
        raise api_error(409, "client_deleted", "Аккаунт с этим номером удалён клиентом")
    if created:
        user = User(phone=phone, referral_code="BF" + secrets.token_hex(3).upper())
        session.add(user)
        await session.flush()
        session.add(Profile(user_id=user.id, name=body.name.strip()))
        await session.flush()
        from app.services.tg_events import on_new_client
        await on_new_client(session, phone, name=body.name.strip(), source="staff", staff_id=staff.id)
        audit(session, staff.id, "client_create", f"user:{user.id}", phone, source=SRC)
    p = (await session.execute(select(Profile).where(Profile.user_id == user.id, Profile.is_child.is_(False),
                                                     Profile.deleted_at.is_(None)))).scalars().first()
    if p is None:  # у номера остались только дети (взрослый профиль удалён) — карточке нужен взрослый профиль
        p = Profile(user_id=user.id, name=body.name)
        session.add(p)
        await session.flush()
    elif not p.name:
        p.name = body.name
    await session.commit()
    return {**profile_brief(p, phone), "created": created}


class ChildBody(BaseModel):
    name: Name
    birth_date: date | None = None


@router.post("/clients/{pid}/children", status_code=201)
async def staff_child_add(pid: int, body: ChildBody, staff: Staff = Depends(current_staff_api),
                          session: AsyncSession = Depends(get_session)):
    need(staff, "clients_create")
    parent = await _client_or_404(session, staff, pid)
    if parent.is_child:
        raise api_error(400, "child_of_child", "Ребёнка добавляют к взрослому профилю")
    if body.birth_date and not (date(1990, 1, 1) <= body.birth_date <= local_today()):
        raise api_error(422, "bad_birth_date", "Проверьте дату рождения")
    child = Profile(user_id=parent.user_id, is_child=True, name=body.name.strip(), birth_date=body.birth_date)
    session.add(child)
    await session.flush()
    audit(session, staff.id, "child_add", f"profile:{child.id}", f"родитель profile:{pid}", source=SRC)
    await session.commit()
    return profile_brief(child)


@router.get("/clients/{pid}")
async def staff_client_card(pid: int, staff: Staff = Depends(current_staff_api),
                            session: AsyncSession = Depends(get_session)):
    p = await _client_or_404(session, staff, pid)
    today = local_today()
    user = await session.get(User, p.user_id)
    family = (await session.execute(select(Profile).where(
        Profile.user_id == p.user_id, Profile.deleted_at.is_(None), Profile.id != pid).order_by(Profile.id))).scalars().all()
    mems = await profile_memberships(session, pid)
    atts = (await session.execute(select(Attendance).where(Attendance.profile_id == pid)
                                  .order_by(Attendance.checked_at.desc()).limit(40))).scalars().all()
    staff_names = {s.id: s.name for s in (await session.execute(select(Staff))).scalars()}
    notes = (await session.execute(select(TrainerNote).where(TrainerNote.profile_id == pid)
                                   .order_by(TrainerNote.id.desc()).limit(30))).scalars().all()
    state = await recalculate(session, pid, today)
    earned = (await session.execute(select(func.count()).select_from(UserAchievement).where(
        UserAchievement.profile_id == pid))).scalar_one()
    data = {
        "profile": profile_brief(p, user.phone if user else None),
        "parent": None, "children": [],
        "memberships": [membership_dict(m, today) for m in mems],
        "streak": streak_dict(state),
        "total_visits": await achievements.total_visits(session, pid),
        "achievements": earned,
        "attendances": [{"id": a.id, "date": a.date.isoformat(), "time": to_local(a.checked_at).strftime("%H:%M"),
                         "section": {"id": a.section.id, "name": a.section.name, "color": a.section.color},
                         "method": a.method, "by": staff_names.get(a.staff_id)} for a in atts],
        "notes": [{"id": n.id, "text": n.text, "by": n.staff.name if n.staff else None,
                   "created_at": to_local(n.created_at).isoformat()} for n in notes],
        "payments": None,  # тренер деньги не видит
    }
    if p.is_child:
        adult = next((f for f in family if not f.is_child), None)
        data["parent"] = profile_brief(adult, user.phone if user else None) if adult else None
    else:
        kids = [f for f in family if f.is_child]
        kid_mems: dict[int, list[Membership]] = {}
        for m in (await session.execute(select(Membership).where(Membership.profile_id.in_([k.id for k in kids] or [0]))
                                        .order_by(Membership.id.desc()))).scalars():
            kid_mems.setdefault(m.profile_id, []).append(m)
        data["children"] = []
        for k in kids:  # у ребёнка в карточке родителя сразу виден его абонемент
            km = main_membership(kid_mems.get(k.id, []), today)
            data["children"].append({**profile_brief(k), "membership": membership_dict(km, today) if km else None})
    if can(staff, "money"):
        pays = (await session.execute(select(Payment).where(Payment.profile_id == pid)
                                      .order_by(Payment.id.desc()).limit(30))).scalars().all()
        data["payments"] = [{"id": x.id, "amount": x.amount, "method": x.method, "status": x.status,
                             "plan": x.plan.name if x.plan else None, "comment": x.comment or "",
                             "by": staff_names.get(x.staff_id),
                             "created_at": to_local(x.paid_at or x.created_at).isoformat()} for x in pays]
    await session.commit()
    return data


class NoteBody(BaseModel):
    text: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=1000)]


@router.post("/clients/{pid}/notes", status_code=201)
async def staff_note_add(pid: int, body: NoteBody, staff: Staff = Depends(current_staff_api),
                         session: AsyncSession = Depends(get_session)):
    await _client_or_404(session, staff, pid)
    n = TrainerNote(profile_id=pid, staff_id=staff.id, text=body.text.strip())
    session.add(n)
    await session.flush()
    audit(session, staff.id, "note_add", f"profile:{pid}", source=SRC)
    await session.commit()
    return {"id": n.id, "text": n.text, "by": staff.name, "created_at": local_now().isoformat()}


# ---------- продажа ----------
@router.get("/plans")
async def staff_plans(staff: Staff = Depends(current_staff_api), session: AsyncSession = Depends(get_session)):
    need(staff, "sell")
    today = local_today()
    plans = (await session.execute(select(Plan).where(Plan.active.is_(True)).order_by(Plan.sort, Plan.id))).scalars().all()
    names = {s.id: s.name for s in (await session.execute(select(Section))).scalars()}
    return {"items": [{
        "id": p.id, "name": p.name, "price": p.price, "visits": p.visits, "duration_days": p.duration_days,
        "audience": p.audience, "sections": [names.get(s, "?") for s in p.section_ids],
        "old_price": p.old_price if p.old_price and (p.promo_until is None or p.promo_until >= today) else None,
        "promo_label": p.promo_label if p.promo_label and (p.promo_until is None or p.promo_until >= today) else "",
    } for p in plans]}


class SaleBody(BaseModel):
    profile_id: int
    plan_id: int
    method: str
    amount: int | None = Field(None, ge=0, le=10_000_000)
    comment: str = Field("", max_length=200)
    request_id: str = Field(min_length=8, max_length=64)  # повтор той же продажи не создаёт второй платёж
    promo_code: str | None = Field(None, max_length=32)  # s18: сумму со скидкой считает сервер, amount игнорируется


class StaffPromoBody(BaseModel):
    code: str = Field(max_length=32)
    plan_id: int
    profile_id: int | None = None  # с клиентом проверяются и лимиты «на человека» / «только новым»


@router.post("/promo/check")
async def staff_promo_check(body: StaffPromoBody, staff: Staff = Depends(current_staff_api),
                            session: AsyncSession = Depends(get_session)):
    need(staff, "sell")
    plan = await session.get(Plan, body.plan_id)
    if plan is None or not plan.active:
        raise api_error(404, "plan_not_found", "Тариф не найден или выключен")
    user_id = None
    if body.profile_id is not None:
        user_id = (await _client_or_404(session, staff, body.profile_id)).user_id
    return (await promos.quote(session, body.code, plan, user_id)).as_dict()


def _receipt(pay: Payment, plan_name: str | None, p: Profile, phone: str | None, staff_name: str | None,
             membership: dict | None) -> dict:
    return {
        "payment_id": pay.id, "number": f"BF-{pay.id:06d}",
        "created_at": to_local(pay.paid_at or pay.created_at or local_now()).isoformat(),
        "client": profile_brief(p, phone), "plan": plan_name,
        "amount": pay.amount, "method": pay.method, "comment": pay.comment or "", "staff": staff_name,
        "membership": membership, "discount": pay.discount or 0, "promo": bool(pay.promo_id),
    }


async def _replay_sale(session: AsyncSession, prev: Payment, body: "SaleBody", staff_id: int, staff_name: str) -> dict:
    """Повтор продажи с тем же request_id. Чек отдаём только если это та же продажа (тот же сотрудник,
    клиент и тариф) — иначе по чужому request_id можно было получить чек другого клиента."""
    if (prev.staff_id, prev.profile_id, prev.plan_id) != (staff_id, body.profile_id, body.plan_id):
        raise api_error(409, "request_id_conflict", "Этот request_id уже использован для другой продажи")
    p = await session.get(Profile, prev.profile_id)
    user = await session.get(User, p.user_id) if p else None
    m = await session.get(Membership, prev.membership_id) if prev.membership_id else None
    plan = await session.get(Plan, prev.plan_id) if prev.plan_id else None
    return {**_receipt(prev, plan.name if plan else None, p, user.phone if user else None, staff_name,
                       membership_dict(m) if m else None), "replayed": True}


@router.post("/sales", status_code=201)
async def staff_sale(body: SaleBody, staff: Staff = Depends(current_staff_api),
                     session: AsyncSession = Depends(get_session)):
    need(staff, "sell")
    staff_id, staff_name = staff.id, staff.name  # после rollback (гонка) ORM-объект staff уже не прочитать
    if body.method not in SALE_METHODS:
        raise api_error(422, "bad_method", "Способ оплаты: наличные, Kaspi перевод или Kaspi QR")
    ext = f"staff:{body.request_id}"
    prev = (await session.execute(select(Payment).where(Payment.external_id == ext))).scalar_one_or_none()
    p = await _client_or_404(session, staff, body.profile_id)
    user = await session.get(User, p.user_id)
    if prev is not None:  # ответ на первую попытку потерялся — отдаём тот же чек
        return await _replay_sale(session, prev, body, staff_id, staff_name)
    plan = await session.get(Plan, body.plan_id)
    if plan is None or not plan.active:
        raise api_error(404, "plan_not_found", "Тариф не найден или выключен")
    amount, promo_id, discount = body.amount, None, 0
    if body.promo_code and promos.normalize(body.promo_code):
        q = await promos.quote(session, body.promo_code, plan, p.user_id, lock=True)
        amount, promo_id, discount = q.amount, q.promo.id, q.discount
    elif amount is not None and amount < plan.price:
        discount = plan.price - amount  # ручная скидка сотрудника — тоже видна в аналитике
    try:
        pay, m = await record_sale(session, p, plan, method=body.method, amount=amount, staff_id=staff.id,
                                  external_id=ext, promo_id=promo_id, discount=discount)
        pay.comment = body.comment.strip()
        promo_txt = f", промокод {promos.normalize(body.promo_code)}" if promo_id else ""
        audit(session, staff.id, "sale", f"profile:{p.id}",
              f"{plan.name}, {pay.amount} ₸, {body.method}{promo_txt}" + (f", {pay.comment}" if pay.comment else ""),
              source=SRC)
        await notify(session, p.user_id, "membership", "Абонемент оформлен",
                     f"«{plan.name}» — спасибо, что вы с нами!", profile_id=p.id,
                     data={"membership_id": m.id} if m else None)
        await session.commit()
    except IntegrityError:
        # два одинаковых запроса пришли одновременно (двойной тап на плохой сети): второй упёрся
        # в уникальный external_id — отдаём чек первого, а не ошибку
        await session.rollback()
        prev = (await session.execute(select(Payment).where(Payment.external_id == ext))).scalar_one_or_none()
        if prev is None:
            raise
        return await _replay_sale(session, prev, body, staff_id, staff_name)
    await session.refresh(pay)
    return _receipt(pay, plan.name, p, user.phone if user else None, staff.name, membership_dict(m) if m else None)


# ---------- сегодня ----------
@router.get("/today")
async def staff_today(day: date | None = None, staff: Staff = Depends(current_staff_api),
                      session: AsyncSession = Depends(get_session)):
    day = _day(day)
    allowed = await trainer_sections(session, staff)
    q = select(Attendance).where(Attendance.date == day).order_by(Attendance.checked_at.desc())
    if allowed is not None:
        q = q.where(Attendance.section_id.in_(allowed or [0]))
    atts = (await session.execute(q.limit(500))).scalars().all()
    names = {s.id: s.name for s in (await session.execute(select(Staff))).scalars()}
    res = {
        "date": day.isoformat(),
        "checkins": [{"id": a.id, "time": to_local(a.checked_at).strftime("%H:%M"), "profile": profile_brief(a.profile),
                      "section": {"id": a.section.id, "name": a.section.name, "color": a.section.color},
                      "method": a.method, "by": names.get(a.staff_id)} for a in atts],
        "cash": None, "sales": None,
    }
    if can(staff, "money"):
        start = combine_local(day, time(0))
        pays = (await session.execute(select(Payment).where(
            Payment.status == "paid", Payment.paid_at >= start, Payment.paid_at < start + timedelta(days=1))
            .order_by(Payment.paid_at.desc()))).scalars().all()
        pnames = {p.id: p.name for p in (await session.execute(select(Profile).where(
            Profile.id.in_([x.profile_id for x in pays if x.profile_id] or [0])))).scalars()}
        res["cash"] = cash_summary(pays)
        res["sales"] = [{"id": x.id, "time": to_local(x.paid_at).strftime("%H:%M"), "amount": x.amount,
                         "method": x.method, "plan": x.plan.name if x.plan else None,
                         "client": pnames.get(x.profile_id), "by": names.get(x.staff_id)} for x in pays]
    return res


# ---------- группа на занятие ----------
@router.get("/classes")
async def staff_classes_day(day: date | None = None, staff: Staff = Depends(current_staff_api),
                            session: AsyncSession = Depends(get_session)):
    day = _day(day)
    items = await staff_classes(session, staff, day, local_now())
    return {"date": day.isoformat(), "items": items, "focus_slot_id": focus_slot(items) if day == local_today() else None}


async def _slot_for(session: AsyncSession, staff: Staff, slot_id: int, day: date):
    slot = await session.get(ScheduleSlot, slot_id)
    if slot is None or not slot_active_on(slot, day):
        raise api_error(404, "class_not_found", "Занятие не найдено")
    occ, cancelled = await occurrence(session, slot, day)
    if staff.role == "trainer" and (not staff.trainer_id or occ.trainer_id != staff.trainer_id):
        raise api_error(403, "forbidden", "Это группа другого тренера")
    return occ, cancelled


@router.get("/classes/{slot_id}")
async def staff_class_roster(slot_id: int, day: date | None = None, staff: Staff = Depends(current_staff_api),
                             session: AsyncSession = Depends(get_session)):
    day = _day(day)
    occ, cancelled = await _slot_for(session, staff, slot_id, day)
    items = await roster(session, occ, day)
    sec = occ.section
    return {
        "slot_id": slot_id, "date": day.isoformat(), "start_time": occ.start_time.strftime("%H:%M"),
        "end_time": occ.end_time.strftime("%H:%M"), "cancelled": cancelled,
        "section": {"id": sec.id, "name": sec.name, "color": sec.color, "is_kids": sec.is_kids},
        "trainer": occ.trainer.name if occ.trainer else None, "room": occ.room_name,
        "items": items, "came": sum(1 for i in items if i["came"]),
        "booked": sum(1 for i in items if i["booked"]),
    }


class MarkBody(BaseModel):
    profile_ids: list[int] = Field(min_length=1, max_length=100)
    request_id: str | None = Field(None, max_length=64)


@router.post("/classes/{slot_id}/mark")
async def staff_class_mark(slot_id: int, body: MarkBody, staff: Staff = Depends(current_staff_api),
                           session: AsyncSession = Depends(get_session)):
    """Отметить пришедших списком — только на сегодняшнее занятие (списание идёт «сейчас»)."""
    need(staff, "checkin")
    day = local_today()
    occ, cancelled = await _slot_for(session, staff, slot_id, day)
    if cancelled:
        raise api_error(409, "class_cancelled", "Занятие отменено")
    results = []
    for pid in dict.fromkeys(body.profile_ids):
        rid = f"{body.request_id}:{pid}" if body.request_id else None
        try:
            await _client_or_404(session, staff, pid)
        except HTTPException:
            results.append({"profile_id": pid, "ok": False, "code": "not_found", "message": "Клиент не найден"})
            continue
        res = await _do_checkin(session, staff, profile_id=pid, section_id=occ.section_id, request_id=rid)
        results.append({"profile_id": pid, "ok": res["ok"], "code": res["code"], "message": res["message"],
                        "membership": res.get("membership")})
    return {"results": results, "marked": sum(1 for r in results if r["ok"])}
