"""Клиенты: список, карточка, продажа/продление срока/начисление, заявки."""
import copy
import secrets
from collections import defaultdict
from datetime import date, datetime, timedelta, timezone

from fastapi import APIRouter, Depends, Form, HTTPException, Request
from fastapi.responses import RedirectResponse
from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import allowed_section_ids, current_staff, flash, render, require
from app.db import get_session
from app.models import (Achievement, AiPlan, FoodEntry, Attendance, Membership, Payment, Plan, Profile, Section, Staff,
                        StreakState, TrainerNote, TrialRequest, User, UserAchievement)
from app.services.ai import service as ai_service, workout as workout_svc
from app.services.attendance import check_in
from app.services.audit import audit
from app.services.memberships import DomainError, effective_status, membership_query, record_sale
from app.services.notifications import notify
from app.services.streaks import recalculate, streak_dict
from app.timeutil import local_today

router = APIRouter()
PAGE = 50
MANUAL_METHODS = ("cash", "transfer", "kaspi_manual")


def _back(pid: int) -> RedirectResponse:
    return RedirectResponse(f"/admin/clients/{pid}", status_code=303)


async def _profile_or_404(session: AsyncSession, pid: int) -> Profile:
    p = await session.get(Profile, pid)
    if p is None or p.deleted_at is not None:
        raise HTTPException(404, detail={"code": "not_found", "message": "Клиент не найден"})
    return p


async def _check_scope(session: AsyncSession, staff: Staff, profile_id: int) -> None:
    """Тренер видит только клиентов своих секций."""
    allowed = await allowed_section_ids(session, staff)
    if allowed is None:
        return
    mems = (await session.execute(select(Membership.section_ids).where(Membership.profile_id == profile_id))).scalars().all()
    atts = (await session.execute(select(Attendance.section_id).where(Attendance.profile_id == profile_id))).scalars().all()
    if not (set(allowed) & ({s for ids in mems for s in ids} | set(atts))):
        raise HTTPException(403, detail={"code": "forbidden", "message": "Это клиент другой секции"})


@router.get("/clients")
async def clients(request: Request, q: str = "", section_id: int | None = None, status: str = "", page: int = 1,
                  staff: Staff = Depends(current_staff), session: AsyncSession = Depends(get_session)):
    today = local_today()
    allowed = await allowed_section_ids(session, staff)
    query = select(Profile, User.phone).join(User, User.id == Profile.user_id).where(Profile.deleted_at.is_(None))
    q = q.strip()
    if q:
        query = query.where(or_(Profile.name.ilike(f"%{q}%"), User.phone.like(f"%{q.lstrip('+')}%")))
    rows = (await session.execute(query.order_by(Profile.name, Profile.id).limit(3000))).all()
    ids = [p.id for p, _ in rows]
    mems_by = defaultdict(list)
    for m in (await session.execute(membership_query().where(Membership.profile_id.in_(ids or [0])))).scalars():
        mems_by[m.profile_id].append(m)
    last = dict((await session.execute(
        select(Attendance.profile_id, func.max(Attendance.date)).group_by(Attendance.profile_id))).all())
    snames = {s.id: s.name for s in (await session.execute(select(Section))).scalars()}

    items = []
    for p, phone in rows:
        ms = mems_by.get(p.id, [])
        secs = {s for m in ms for s in m.section_ids}
        if allowed is not None and not (set(allowed) & secs):
            continue
        if section_id and section_id not in secs:
            continue
        sts = [effective_status(m, today) for m in ms]
        live = [m for m, s in zip(ms, sts) if s == "active"]
        main = min(live, key=lambda m: m.ends_on or date.max) if live else (ms[0] if ms else None)
        state = "none" if not ms else "active" if live else "expired"
        expiring = any((m.ends_on and (m.ends_on - today).days <= 5) or (m.visits_left is not None and m.visits_left <= 2)
                       for m in live)
        ld = last.get(p.id)
        lost = bool(live) and (ld is None or (today - ld).days >= 14)
        if status == "active" and state != "active":
            continue
        if status == "expired" and state != "expired":
            continue
        if status == "none" and state != "none":
            continue
        if status == "expiring" and not expiring:
            continue
        if status == "lost" and not lost:
            continue
        items.append({"p": p, "phone": phone, "main": main, "state": state, "expiring": expiring, "lost": lost,
                      "last": ld, "status": effective_status(main, today) if main else None,
                      "sections": [snames.get(s, "?") for s in sorted(secs)]})
    total = len(items)
    items = items[(page - 1) * PAGE: page * PAGE]
    sections = (await session.execute(select(Section).order_by(Section.sort, Section.id))).scalars().all()
    if allowed is not None:
        sections = [s for s in sections if s.id in allowed]
    return await render(request, "clients.html", staff, session, active="clients", items=items, total=total,
                        q=q, section_id=section_id, status=status, page=page, pages=(total + PAGE - 1) // PAGE,
                        sections=sections)


@router.post("/clients/create")
async def client_create(request: Request, phone: str = Form(...), name: str = Form(...),
                        staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    """Клиент без приложения (пришёл в зал): создаём аккаунт по телефону; войдёт позже по SMS."""
    from app.routers.auth import normalize_phone
    try:
        norm = normalize_phone(phone)
    except HTTPException:
        flash(request, "Телефон должен быть в формате +7XXXXXXXXXX", "err")
        return RedirectResponse("/admin/clients", status_code=303)
    user = (await session.execute(select(User).where(User.phone == norm))).scalar_one_or_none()
    if user is None:
        user = User(phone=norm, referral_code="BF" + secrets.token_hex(3).upper())
        session.add(user)
        await session.flush()
        session.add(Profile(user_id=user.id, name=name.strip()))
        await session.flush()
        audit(session, staff.id, "client_create", norm)
    profile = (await session.execute(select(Profile).where(
        Profile.user_id == user.id, Profile.is_child.is_(False)))).scalars().first()
    await session.commit()
    return _back(profile.id)


@router.get("/clients/{pid}")
async def client_card(pid: int, request: Request, staff: Staff = Depends(current_staff),
                      session: AsyncSession = Depends(get_session)):
    p = await _profile_or_404(session, pid)
    await _check_scope(session, staff, pid)
    today = local_today()
    user = await session.get(User, p.user_id)
    mems = list((await session.execute(membership_query().where(Membership.profile_id == pid)
                                       .order_by(Membership.id.desc()))).scalars())
    family = (await session.execute(select(Profile).where(
        Profile.user_id == p.user_id, Profile.deleted_at.is_(None), Profile.id != pid))).scalars().all()
    payments = (await session.execute(select(Payment).where(Payment.profile_id == pid)
                                      .order_by(Payment.id.desc()).limit(30))).scalars().all()
    atts = (await session.execute(select(Attendance).where(Attendance.profile_id == pid)
                                  .order_by(Attendance.checked_at.desc()).limit(40))).scalars().all()
    state = await recalculate(session, pid, today)
    notes = (await session.execute(select(TrainerNote).where(TrainerNote.profile_id == pid)
                                   .order_by(TrainerNote.id.desc()).limit(30))).scalars().all()
    earned = (await session.execute(select(UserAchievement).where(UserAchievement.profile_id == pid))).scalars().all()
    plans = (await session.execute(select(Plan).where(Plan.active.is_(True)).order_by(Plan.sort, Plan.id))).scalars().all()
    sections = {s.id: s for s in (await session.execute(select(Section))).scalars()}
    ai_plans = {}
    for kind in ("workout", "nutrition"):
        ai_plans[kind] = (await session.execute(select(AiPlan).where(AiPlan.profile_id == pid, AiPlan.kind == kind)
                                                .order_by(AiPlan.id.desc()).limit(1))).scalar_one_or_none()
    food = (await session.execute(select(FoodEntry).where(
        FoodEntry.profile_id == pid, FoodEntry.date >= today - timedelta(days=6)))).scalars().all()
    food_days = [{"date": today - timedelta(days=i),
                  "entries": [f for f in food if f.date == today - timedelta(days=i)]} for i in range(7)]
    food_days = [d for d in food_days if d["entries"]]
    ai_norm = await ai_service.profile_norm(session, p)
    live_secs = sorted({s for m in mems if effective_status(m, today) == "active" for s in m.section_ids})
    await session.commit()
    return await render(request, "client.html", staff, session, active="clients", p=p, user=user, mems=mems,
                        family=family, payments=payments, atts=atts, today=today, notes=notes, earned=earned,
                        streak=streak_dict(state), plans=plans,
                        sections=sections, live_secs=live_secs, ai_plans=ai_plans, food_days=food_days, ai_norm=ai_norm,
                        ai_on=await ai_service.is_enabled(session), effective_status=effective_status,
                        manual_methods=MANUAL_METHODS)


@router.post("/clients/{pid}/edit")
async def client_edit(pid: int, name: str = Form(""), birth_date: str = Form(""),
                      staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    p = await _profile_or_404(session, pid)
    p.name = name.strip() or p.name
    try:
        p.birth_date = date.fromisoformat(birth_date) if birth_date else None
    except ValueError:
        return _back(pid)
    audit(session, staff.id, "client_edit", f"profile:{pid}")
    await session.commit()
    return _back(pid)


@router.post("/clients/{pid}/sell")
async def sell(pid: int, request: Request, plan_id: int = Form(...), method: str = Form("cash"),
               amount: int | None = Form(None), staff: Staff = Depends(require("admin")),
               session: AsyncSession = Depends(get_session)):
    p = await _profile_or_404(session, pid)
    plan = await session.get(Plan, plan_id)
    if plan is None or method not in MANUAL_METHODS or (amount is not None and not 0 <= amount <= 10_000_000):
        flash(request, "Неверный тариф, сумма или способ оплаты", "err")
        return _back(pid)
    payment, m = await record_sale(session, p, plan, method=method, amount=amount, staff_id=staff.id)
    audit(session, staff.id, "sale", f"profile:{pid}", f"{plan.name}, {payment.amount} ₸, {method}")
    await notify(session, p.user_id, "membership", "Абонемент оформлен", f"«{plan.name}» — спасибо, что вы с нами!",
                 profile_id=p.id)
    await session.commit()
    flash(request, f"Продан абонемент «{plan.name}» — {payment.amount:,} ₸".replace(",", " "))
    return _back(pid)


@router.post("/clients/{pid}/grant")
async def grant(pid: int, request: Request, membership_id: int = Form(...), visits: int = Form(...),
                staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    m = await session.get(Membership, membership_id)
    if m is None or m.profile_id != pid or m.visits_left is None or not -50 <= visits <= 50 or visits == 0:
        flash(request, "Нельзя начислить посещения этому абонементу", "err")
        return _back(pid)
    m.visits_left = max(0, m.visits_left + visits)
    m.visits_total = max(m.visits_total or 0, m.visits_left)
    audit(session, staff.id, "grant_visits", f"membership:{m.id}", f"{visits:+d}")
    await session.commit()
    flash(request, f"Посещения скорректированы: {visits:+d}")
    return _back(pid)


@router.post("/clients/{pid}/checkin")
async def manual_checkin(pid: int, request: Request, section_id: int | None = Form(None),
                         staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    res = await check_in(session, profile_id=pid, section_id=section_id, staff_id=staff.id)
    if res["ok"]:
        audit(session, staff.id, "checkin_manual", f"profile:{pid}", res["section"]["name"])
    await session.commit()
    flash(request, res["message"], "ok" if res["ok"] else "err")
    return _back(pid)


@router.post("/clients/{pid}/note")
async def add_note(pid: int, text: str = Form(...), staff: Staff = Depends(current_staff),
                   session: AsyncSession = Depends(get_session)):
    await _profile_or_404(session, pid)
    await _check_scope(session, staff, pid)
    if text.strip():
        session.add(TrainerNote(profile_id=pid, staff_id=staff.id, text=text.strip()))
        await session.commit()
    return _back(pid)


@router.post("/memberships/{mid}/extend")
async def extend(mid: int, request: Request, days: int = Form(...), staff: Staff = Depends(require("admin")),
                 session: AsyncSession = Depends(get_session)):
    """Сдвиг даты окончания (заморозок нет с s9: болезнь/командировку зал компенсирует продлением срока вручную)."""
    m = await session.get(Membership, mid)
    if m is None or m.ends_on is None or not -90 <= days <= 365 or days == 0:
        flash(request, "Срок этого абонемента нельзя изменить", "err")
        return RedirectResponse(f"/admin/clients/{m.profile_id}" if m else "/admin/clients", status_code=303)
    m.ends_on = max(m.starts_on or m.ends_on, m.ends_on + timedelta(days=days))
    if m.status == "expired" and m.ends_on >= local_today():
        m.status = "active"
    audit(session, staff.id, "membership_extend", f"membership:{m.id}", f"{days:+d} дн. → {m.ends_on}")
    await session.commit()
    flash(request, f"Срок абонемента изменён: {days:+d} дн., до {m.ends_on:%d.%m.%Y}")
    return _back(m.profile_id)


# ---------- заявки на пробное ----------
@router.get("/requests")
async def requests_page(request: Request, staff: Staff = Depends(require("admin")),
                        session: AsyncSession = Depends(get_session)):
    trials = (await session.execute(select(TrialRequest).order_by(
        (TrialRequest.status == "new").desc(), TrialRequest.id.desc()).limit(100))).scalars().all()
    return await render(request, "requests.html", staff, session, active="requests", trials=trials)


@router.post("/trials/{tid}/status")
async def trial_status(tid: int, status: str = Form(...), staff: Staff = Depends(require("admin")),
                       session: AsyncSession = Depends(get_session)):
    t = await session.get(TrialRequest, tid)
    if t is not None and status in ("new", "contacted", "done", "rejected"):
        t.status = status
        audit(session, staff.id, "trial_status", f"trial:{tid}", status)
        await session.commit()
    return RedirectResponse("/admin/requests", status_code=303)


# ---------- правка плана тренировок ИИ тренером (s12) ----------
async def _latest_workout(session: AsyncSession, pid: int) -> AiPlan:
    pl = (await session.execute(select(AiPlan).where(AiPlan.profile_id == pid, AiPlan.kind == "workout")
                                .order_by(AiPlan.id.desc()).limit(1))).scalar_one_or_none()
    if pl is None:
        raise HTTPException(404, detail={"code": "not_found", "message": "У клиента нет плана тренировок ИИ"})
    return pl


@router.get("/clients/{pid}/ai-plan")
async def ai_plan_edit(pid: int, request: Request, staff: Staff = Depends(current_staff),
                       session: AsyncSession = Depends(get_session)):
    p = await _profile_or_404(session, pid)
    await _check_scope(session, staff, pid)
    pl = await _latest_workout(session, pid)
    content = workout_svc.upgrade_legacy(pl.content)
    return await render(request, "ai_plan_edit.html", staff, session, active="clients", p=p, plan=pl, content=content,
                        equipment=await workout_svc.load_equipment(session), spare=2,
                        done=workout_svc.done_percent(content, pl.progress or {}))


@router.post("/clients/{pid}/ai-plan")
async def ai_plan_save(pid: int, request: Request, staff: Staff = Depends(current_staff),
                       session: AsyncSession = Depends(get_session)):
    """Сохраняет правки тренера. Те же правила, что и для ответа модели: только тренажёры зала или упражнения
    с собственным весом; индексы выполненных упражнений пересчитываются, чтобы отметки клиента не «съехали»."""
    await _profile_or_404(session, pid)
    await _check_scope(session, staff, pid)
    pl = await _latest_workout(session, pid)
    form = await request.form()
    eq = await workout_svc.load_equipment(session)
    content = copy.deepcopy(workout_svc.upgrade_legacy(pl.content))  # копия: правка «на месте» не попала бы в UPDATE
    old_progress = pl.progress or {}
    new_progress: dict[str, list[int]] = {}
    for d, day in enumerate(content.get("days") or []):
        rows = []  # (старый индекс или None, упражнение)
        for i in range(len(day.get("exercises") or []) + 8):
            name = str(form.get(f"ex_{d}_{i}_name", "")).strip()
            if not name or form.get(f"ex_{d}_{i}_del"):
                continue
            eid = str(form.get(f"ex_{d}_{i}_eq", "")).strip()
            rows.append((i if i < len(day.get("exercises") or []) else None, {
                "name": name, "equipment_id": int(eid) if eid.isdigit() else None,
                "sets": form.get(f"ex_{d}_{i}_sets") or 3, "reps": form.get(f"ex_{d}_{i}_reps") or "10-12",
                "rest_sec": form.get(f"ex_{d}_{i}_rest") or 90, "note": form.get(f"ex_{d}_{i}_note") or ""}))
        kept = []
        for old_i, raw in rows:
            ex = workout_svc.validate_edit([raw], eq)
            if ex:
                kept.append((old_i, ex[0]))
        day["exercises"] = [ex for _, ex in kept]
        if day["type"] == "workout" and not kept:
            day["type"], day["title"], day["duration_min"] = "rest", "Отдых", 0
        elif day["type"] == "rest" and kept:
            day["type"], day["title"], day["duration_min"] = "workout", "Тренировка", 60
        marks = set(old_progress.get(day["date"], []))
        done = [n for n, (old_i, _) in enumerate(kept) if old_i is not None and old_i in marks]
        if done:
            new_progress[day["date"]] = done
    pl.content = content
    pl.progress = new_progress
    pl.edited_by, pl.edited_at = staff.id, datetime.now(timezone.utc)
    audit(session, staff.id, "ai_plan_edit", f"profile:{pid}", f"plan:{pl.id}")
    await session.commit()
    flash(request, "План сохранён — клиент увидит пометку «Скорректировано тренером»")
    return RedirectResponse(f"/admin/clients/{pid}#ai", status_code=303)
