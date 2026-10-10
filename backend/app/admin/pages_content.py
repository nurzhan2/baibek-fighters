"""Новости, рассылки, настройки, сотрудники, платежи, журнал действий."""
from datetime import datetime

from fastapi import APIRouter, Depends, File, Form, Request, UploadFile
from fastapi.responses import RedirectResponse
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import flash, render, require
from app.config import settings
from app.db import get_session
from app.services.ai import provider
from app.models import AuditLog, News, Payment, Profile, Section, Staff, Trainer
from app.security import hash_password
from app.services import app_settings
from app.services.audit import audit
from app.services.broadcast import all_user_ids, notify_many, phones_user_ids, section_user_ids
from app.services.uploads import save_image
from app.timeutil import TZ

router = APIRouter()


def _redir(url: str) -> RedirectResponse:
    return RedirectResponse(url, status_code=303)


def _parse_local(v: str) -> datetime | None:
    """Пустая или кривая дата = без ограничения (раньше кривая строка роняла форму в 500)."""
    try:
        return datetime.fromisoformat(v).replace(tzinfo=TZ) if v else None
    except ValueError:
        return None


# ---------- новости ----------
@router.get("/news")
async def news_page(request: Request, staff: Staff = Depends(require("admin")),
                    session: AsyncSession = Depends(get_session)):
    items = (await session.execute(select(News).order_by(News.id.desc()))).scalars().all()
    return await render(request, "news.html", staff, session, active="news", items=items)


@router.post("/news/save")
async def news_save(request: Request, id: int | None = Form(None), title: str = Form(...), body: str = Form(""),
                    link_url: str = Form(""), starts_at: str = Form(""), ends_at: str = Form(""),
                    active: bool = Form(False), image: UploadFile | None = File(None),
                    staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    if not title.strip():
        flash(request, "Укажите заголовок", "err")
        return _redir("/admin/news")
    n = await session.get(News, id) if id else News()
    if n is None:
        flash(request, "Новость не найдена", "err")
        return _redir("/admin/news")
    n.title, n.body, n.link_url = title.strip(), body, link_url.strip() or None
    n.starts_at, n.ends_at, n.active = _parse_local(starts_at), _parse_local(ends_at), active or not id
    if image is not None and image.filename:
        n.image_url = await save_image(image, "news")
    if not id:
        session.add(n)
    await session.flush()
    audit(session, staff.id, "news_save", f"news:{n.id}", n.title)
    await session.commit()
    flash(request, "Новость сохранена")
    return _redir("/admin/news")


@router.post("/news/{nid}/delete")
async def news_delete(nid: int, staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    n = await session.get(News, nid)
    if n is not None:
        await session.delete(n)
        audit(session, staff.id, "news_delete", f"news:{nid}", n.title)
        await session.commit()
    return _redir("/admin/news")


# ---------- рассылка ----------
@router.get("/broadcast")
async def broadcast_page(request: Request, staff: Staff = Depends(require("admin")),
                         session: AsyncSession = Depends(get_session)):
    sections = (await session.execute(select(Section).where(Section.active.is_(True)))).scalars().all()
    return await render(request, "broadcast.html", staff, session, active="broadcast", sections=sections)


@router.post("/broadcast/send")
async def broadcast_send(request: Request, audience: str = Form(...), section_id: int | None = Form(None),
                         phones: str = Form(""), title: str = Form(...), body: str = Form(""),
                         staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    if audience == "section" and section_id:
        users = await section_user_ids(session, section_id)
    elif audience == "selected":
        users = await phones_user_ids(session, phones.replace(",", "\n").split())
    else:
        users = await all_user_ids(session)
    n = await notify_many(session, users, "broadcast", title.strip(), body.strip())
    audit(session, staff.id, "broadcast", audience, f"{title} → {n}")
    await session.commit()
    flash(request, f"Отправлено получателям: {n}")
    return _redir("/admin/broadcast")


# ---------- настройки ----------
FIELDS = [
    ("Зал", [("gym_name", "Название"), ("logo_url", "Лого (ссылка)"), ("color_primary", "Основной цвет"),
             ("color_accent", "Цвет акцента (золото)"), ("color_bg", "Фон"), ("contact_phone", "Телефон"),
             ("contact_address", "Адрес"), ("contact_instagram", "Instagram"), ("about_text", "О зале")]),
    ("Напоминания", [("remind_low_visits", "Осталось посещений (порог)"),
                     ("remind_days_before_end", "Дней до окончания (порог)"),
                     ("remind_before_class_hours", "За сколько часов до записанной тренировки"),
                     ("remind_inactive_days", "«Ты не был» через N дней")]),
    ("Стрик", [("streak_freezes_per_month", "Заморозок стрика в месяц"),
               ("weekly_streak_norm", "Норма тренировок в неделю")]),
    ("Записи и абонементы", [("booking_cancel_hours", "Отмена записи не позднее чем за N часов"),
                             ("booking_days_ahead", "Запись доступна на N дней вперёд"),
                             ("carry_over_visits", "Переносить остаток посещений при продлении")]),
    ("Рефералы", [("referral_friend_discount_percent", "Скидка другу, %"),
                  ("referral_referrer_bonus_visits", "Бонус пригласившему, посещений")]),
    ("ИИ-помощник", [("ai_enabled", "ИИ-помощник включён"), ("ai_daily_limit", "Запросов в день на клиента")]),
]


@router.get("/settings")
async def settings_page(request: Request, staff: Staff = Depends(require()),
                        session: AsyncSession = Depends(get_session)):
    return await render(request, "settings.html", staff, session, active="settings", fields=FIELDS,
                        defaults=app_settings.DEFAULTS, ai_key=provider.is_configured(),
                        ai_model=settings.ai_model)


@router.post("/settings/save")
async def settings_save(request: Request, logo: UploadFile | None = File(None), staff: Staff = Depends(require()),
                        session: AsyncSession = Depends(get_session)):
    form = await request.form()
    for _, items in FIELDS:
        for key, _label in items:
            default = app_settings.DEFAULTS[key]
            if isinstance(default, bool):
                value = form.get(key) == "on"
            elif isinstance(default, int):
                try:
                    value = int(form.get(key, default))
                except ValueError:
                    value = default
            else:
                value = str(form.get(key, "")).strip()
            await app_settings.set_value(session, key, value)
    if logo is not None and logo.filename:
        await app_settings.set_value(session, "logo_url", await save_image(logo, "branding"))
    audit(session, staff.id, "settings_save")
    await session.commit()
    flash(request, "Настройки сохранены")
    return _redir("/admin/settings")


# ---------- сотрудники ----------
@router.get("/staff")
async def staff_page(request: Request, staff: Staff = Depends(require()), session: AsyncSession = Depends(get_session)):
    rows = (await session.execute(select(Staff).order_by(Staff.id))).scalars().all()
    trainers = (await session.execute(select(Trainer).order_by(Trainer.name))).scalars().all()
    return await render(request, "staff.html", staff, session, active="staff", rows=rows, trainers=trainers)


@router.post("/staff/save")
async def staff_save(request: Request, id: int | None = Form(None), login: str = Form(...), name: str = Form(...),
                     role: str = Form(...), password: str = Form(""), trainer_id: int | None = Form(None),
                     active: bool = Form(False), staff: Staff = Depends(require()),
                     session: AsyncSession = Depends(get_session)):
    if role not in ("owner", "admin", "trainer"):
        flash(request, "Неизвестная роль", "err")
        return _redir("/admin/staff")
    clash = (await session.execute(select(Staff).where(Staff.login == login.strip()))).scalar_one_or_none()
    if clash is not None and clash.id != id:
        flash(request, "Такой логин уже занят", "err")
        return _redir("/admin/staff")
    s = await session.get(Staff, id) if id else Staff()
    if id and s is None:
        flash(request, "Сотрудник не найден", "err")
        return _redir("/admin/staff")
    if id == staff.id and role != "owner":  # иначе владелец случайно лишит систему владельца
        flash(request, "Свою роль владельца менять нельзя", "err")
        return _redir("/admin/staff")
    if not id and len(password) < 6:
        flash(request, "Пароль нового сотрудника — не короче 6 символов", "err")
        return _redir("/admin/staff")
    s.login, s.name, s.role = login.strip(), name.strip(), role
    s.trainer_id = trainer_id if role == "trainer" else None
    s.active = True if s.id == staff.id else (active or not id)  # себя отключить нельзя
    if password:
        s.password_hash = hash_password(password)
    if not id:
        session.add(s)
    await session.flush()
    audit(session, staff.id, "staff_save", f"staff:{s.id}", f"{s.login} ({s.role})")
    await session.commit()
    flash(request, f"Сотрудник «{s.name}» сохранён")
    return _redir("/admin/staff")


# ---------- платежи и журнал действий ----------
@router.get("/payments")
async def payments_page(request: Request, method: str = "", staff: Staff = Depends(require()),
                        session: AsyncSession = Depends(get_session)):
    q = select(Payment).order_by(Payment.id.desc()).limit(300)
    if method:
        q = q.where(Payment.method == method)
    rows = (await session.execute(q)).scalars().all()
    names = {p.id: p.name for p in (await session.execute(select(Profile).where(
        Profile.id.in_([r.profile_id for r in rows if r.profile_id] or [0])))).scalars()}
    staff_names = {s.id: s.name for s in (await session.execute(select(Staff))).scalars()}
    return await render(request, "payments.html", staff, session, active="payments", rows=rows, names=names,
                        staff_names=staff_names, method=method,
                        total=sum(r.amount for r in rows if r.status == "paid"))


@router.get("/audit")
async def audit_page(request: Request, staff: Staff = Depends(require()), session: AsyncSession = Depends(get_session)):
    rows = (await session.execute(select(AuditLog).order_by(AuditLog.id.desc()).limit(300))).scalars().all()
    return await render(request, "audit.html", staff, session, active="audit", rows=rows)
