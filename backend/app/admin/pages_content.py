"""Новости и баннеры, рассылки, настройки, сотрудники и роли, платежи, журнал действий."""
import re
from datetime import datetime

from fastapi import APIRouter, Depends, File, Form, HTTPException, Request, UploadFile
from fastapi.responses import RedirectResponse
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import ROLE_RIGHTS, flash, render, require
from app.config import settings
from app.db import get_session
from app.services.ai import provider
from app.models import AuditLog, News, Payment, Profile, Section, Staff, Trainer
from app.security import hash_password
from app.services import app_settings
from app.services.audit import audit
from app.services.broadcast import all_user_ids, notify_many, phones_user_ids, section_user_ids
from app.services.uploads import remove_uploaded, save_image
from app.timeutil import TZ, now_utc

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
    items = (await session.execute(select(News).order_by((News.kind == "banner").desc(), News.sort,
                                                         News.id.desc()))).scalars().all()
    return await render(request, "news.html", staff, session, active="news", items=items, now=now_utc())


@router.post("/news/save")
async def news_save(request: Request, id: int | None = Form(None), title: str = Form(...), body: str = Form(""),
                    title_kk: str = Form(""), body_kk: str = Form(""), kind: str = Form("news"), sort: int = Form(0),
                    button_label: str = Form(""), button_label_kk: str = Form(""),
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
    link = link_url.strip()
    if link and not link.lower().startswith(("http://", "https://")):
        flash(request, "Ссылка должна начинаться с http:// или https://", "err")
        return _redir("/admin/news")
    start, end = _parse_local(starts_at), _parse_local(ends_at)
    if start and end and end <= start:
        flash(request, "«Показывать до» должно быть позже начала публикации", "err")
        return _redir("/admin/news")
    n.title, n.body, n.link_url = title.strip()[:160], body.strip(), link or None
    n.title_kk, n.body_kk = title_kk.strip()[:160], body_kk.strip()
    n.kind, n.sort = kind if kind in ("news", "banner") else "news", max(0, min(10000, sort))
    n.button_label, n.button_label_kk = button_label.strip()[:40], button_label_kk.strip()[:40]
    n.starts_at, n.ends_at, n.active = start, end, active or not id
    if image is not None and image.filename:
        old = n.image_url
        n.image_url = await save_image(image, "news")
        remove_uploaded(old)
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
    if not title.strip():
        flash(request, "Укажите заголовок", "err")
        return _redir("/admin/broadcast")
    # раньше «секция» без выбранной секции молча уходила ВСЕМ клиентам
    if audience == "section":
        if not section_id or await session.get(Section, section_id) is None:
            flash(request, "Выберите секцию для рассылки", "err")
            return _redir("/admin/broadcast")
        users = await section_user_ids(session, section_id)
    elif audience == "selected":
        users = await phones_user_ids(session, re.split(r"[,;\n]+", phones))  # номер может быть с пробелами внутри
        if not users:
            flash(request, "Ни один номер не найден среди клиентов", "err")
            return _redir("/admin/broadcast")
    elif audience == "all":
        users = await all_user_ids(session)
    else:
        flash(request, "Неизвестная аудитория рассылки", "err")
        return _redir("/admin/broadcast")
    n = await notify_many(session, users, "broadcast", title.strip(), body.strip())
    audit(session, staff.id, "broadcast", audience, f"{title} → {n}")
    await session.commit()
    flash(request, f"Отправлено получателям: {n}")
    return _redir("/admin/broadcast")


# ---------- настройки ----------
# допустимые диапазоны целых настроек (min, max); остальные — 0…1000. Отрицательные пороги ломали напоминания и стрики
RANGES = {
    "weekly_streak_norm": (1, 14), "booking_days_ahead": (1, 90), "booking_cancel_hours": (0, 168),
    "referral_friend_discount_percent": (0, 100), "referral_referrer_bonus_visits": (0, 100),
    "remind_low_visits": (0, 100), "remind_days_before_end": (0, 365),
    "remind_before_class_hours": (0, 168), "remind_inactive_days": (1, 365), "ai_daily_limit": (0, 1000), "ai_free_food_photos": (0, 50), "ai_plans_per_week": (0, 50),
    "ai_usd_kzt": (1, 5000), "ai_store_fee_percent": (0, 50),
    "ai_price_monthly": (0, 1_000_000), "ai_price_yearly": (0, 10_000_000), "config_refresh_minutes": (1, 1440),
    "gift_activation_days": (1, 730), "rating_delay_minutes": (0, 720),
}

FIELDS = [
    ("Напоминания", [("remind_low_visits", "Осталось посещений (порог)"),
                     ("remind_days_before_end", "Дней до окончания (порог)"),
                     ("remind_before_class_hours", "За сколько часов до записанной тренировки"),
                     ("remind_inactive_days", "«Ты не был» через N дней")]),
    ("Стрик", [("weekly_streak_norm", "Норма тренировок в неделю")]),
    ("Записи и абонементы", [("booking_cancel_hours", "Отмена записи не позднее чем за N часов"),
                             ("booking_days_ahead", "Запись доступна на N дней вперёд"),
                             ("carry_over_visits", "Переносить остаток посещений при продлении"),
                             ("gift_activation_days", "Подарочный абонемент: дней на активацию кода получателем")]),
    ("Оценка тренировки", [("rating_delay_minutes", "Через сколько минут после отметки спросить «Как прошла тренировка?»")]),
    ("Рефералы", [("referral_friend_discount_percent", "Скидка другу, %"),
                  ("referral_referrer_bonus_visits", "Бонус пригласившему, посещений")]),
    ("ИИ-помощник", [("ai_enabled", "ИИ-помощник включён"), ("ai_daily_limit", "Запросов в день на подписчика"),
                     ("ai_free_food_photos", "Бесплатных анализов фото еды без подписки (пробный лимит)"),
                     ("ai_plans_per_week", "Планов (тренировок и питания) в неделю на клиента"),
                     ("ai_usd_kzt", "Курс USD → ₸ для расчёта расхода ИИ"),
                     ("ai_store_fee_percent", "Комиссия сторов с подписки, % (для чистого дохода в аналитике)"),
                     ("ai_price_monthly", "Цена подписки в месяц, ₸ (только показ, продаётся в App Store / Google Play)"),
                     ("ai_price_yearly", "Цена подписки в год, ₸ (только показ)")]),
    ("Приложение", [("config_refresh_minutes", "Как часто приложение проверяет изменения из админки, мин"),
                    ("min_app_version", "Минимальная версия приложения клиента (например 1.2.0; ниже — «Обновите приложение»)"),
                    ("min_staff_version", "Минимальная версия приложения Staff"),
                    ("update_url_android", "Ссылка на приложение в Google Play (пусто = по умолчанию)"),
                    ("update_url_ios", "Ссылка на приложение в App Store")]),
]


@router.get("/settings")
async def settings_page(request: Request, staff: Staff = Depends(require()),
                        session: AsyncSession = Depends(get_session)):
    return await render(request, "settings.html", staff, session, active="settings", fields=FIELDS,
                        defaults=app_settings.DEFAULTS, ai_key=provider.is_configured(),
                        ai_model=settings.ai_model)


@router.post("/settings/save")
async def settings_save(request: Request, staff: Staff = Depends(require()),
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
                lo, hi = RANGES.get(key, (0, 1000))
                value = max(lo, min(hi, value))
            else:
                value = str(form.get(key, "")).strip()
            await app_settings.set_value(session, key, value)
    audit(session, staff.id, "settings_save")
    await session.commit()
    flash(request, "Настройки сохранены")
    return _redir("/admin/settings")


# ---------- сотрудники ----------
@router.get("/staff")
async def staff_page(request: Request, staff: Staff = Depends(require()), session: AsyncSession = Depends(get_session)):
    rows = (await session.execute(select(Staff).order_by(Staff.id))).scalars().all()
    trainers = (await session.execute(select(Trainer).order_by(Trainer.name))).scalars().all()
    from app.services import tg
    return await render(request, "staff.html", staff, session, active="staff", rows=rows, trainers=trainers,
                        rights=ROLE_RIGHTS, tg_kinds=tg.KINDS, bot_username=settings.telegram_bot_username,
                        bot_on=bool(settings.telegram_bot_token))


@router.post("/staff/save")
async def staff_save(request: Request, id: int | None = Form(None), login: str = Form(...), name: str = Form(...),
                     role: str = Form(...), password: str = Form(""), trainer_id: int | None = Form(None),
                     phone: str = Form(""),
                     active: bool = Form(False), staff: Staff = Depends(require()),
                     session: AsyncSession = Depends(get_session)):
    if role not in ("owner", "admin", "trainer"):
        flash(request, "Неизвестная роль", "err")
        return _redir("/admin/staff")
    clash = (await session.execute(select(Staff).where(Staff.login == login.strip()))).scalar_one_or_none()
    if clash is not None and clash.id != id:
        flash(request, "Такой логин уже занят", "err")
        return _redir("/admin/staff")
    norm_phone = None
    if phone.strip():  # телефон — второй логин для приложения Baibek Staff
        from app.routers.auth import normalize_phone
        try:
            norm_phone = normalize_phone(phone)
        except HTTPException:
            flash(request, "Телефон должен быть в формате +7XXXXXXXXXX", "err")
            return _redir("/admin/staff")
        taken = (await session.execute(select(Staff).where(Staff.phone == norm_phone))).scalar_one_or_none()
        if taken is not None and taken.id != id:
            flash(request, "Этот телефон уже у другого сотрудника", "err")
            return _redir("/admin/staff")
    s = await session.get(Staff, id) if id else Staff()
    if id and s is None:
        flash(request, "Сотрудник не найден", "err")
        return _redir("/admin/staff")
    if id == staff.id and role != "owner":  # иначе владелец случайно лишит систему владельца
        flash(request, "Свою роль владельца менять нельзя", "err")
        return _redir("/admin/staff")
    if (not id and len(password) < 8) or (password and len(password) < 8) or not login.strip() or not name.strip():
        flash(request, "Укажите логин и имя; пароль — не короче 8 символов", "err")
        return _redir("/admin/staff")
    old_role, was_active = s.role, s.active
    s.login, s.name, s.role, s.phone = login.strip(), name.strip(), role, norm_phone
    s.trainer_id = trainer_id if role == "trainer" else None
    s.active = True if s.id == staff.id else (active or not id)  # себя отключить нельзя
    if password:
        s.password_hash = hash_password(password)
    if id and (password or not s.active or old_role != role or (was_active and not s.active)):
        # новый пароль, смена роли или отключение — разлогинить сотрудника в приложении Baibek Staff
        s.token_version = (s.token_version or 0) + 1
    if not id:
        session.add(s)
    await session.flush()
    audit(session, staff.id, "staff_save", f"staff:{s.id}", f"{s.login} ({s.role})")
    await session.commit()
    flash(request, f"Сотрудник «{s.name}» сохранён")
    return _redir("/admin/staff")


# ---------- Telegram-бот (s17) ----------
@router.post("/staff/{staff_id}/tg-link")
async def tg_link(staff_id: int, request: Request, staff: Staff = Depends(require()),
                  session: AsyncSession = Depends(get_session)):
    """Одноразовая ссылка-код (15 минут): сотрудник открывает её в Telegram, бот привязывает его чат."""
    from app.services import tg
    target = await session.get(Staff, staff_id)
    if target is None or not target.active:
        flash(request, "Сотрудник не найден или отключён", "err")
        return _redir("/admin/staff")
    code = await tg.make_link_code(session, target)
    audit(session, staff.id, "tg_link_create", f"staff:{target.id}")
    await session.commit()
    url = tg.link_url(code, settings.telegram_bot_username)
    flash(request, f"Ссылка для {target.name} (действует 15 минут, одноразовая): {url}" if url else
          f"Код для {target.name}: {code}. Откройте бота и отправьте ему: /start {code} (действует 15 минут)")
    return _redir("/admin/staff")


@router.post("/staff/{staff_id}/tg-unlink")
async def tg_unlink(staff_id: int, request: Request, staff: Staff = Depends(require()),
                    session: AsyncSession = Depends(get_session)):
    from app.services import tg
    target = await session.get(Staff, staff_id)
    if target is not None:
        await tg.unlink(session, target)
        audit(session, staff.id, "tg_unlink", f"staff:{target.id}")
        await session.commit()
        flash(request, "Telegram отключён")
    return _redir("/admin/staff")


@router.post("/staff/{staff_id}/tg-prefs")
async def tg_prefs(staff_id: int, request: Request, staff: Staff = Depends(require()),
                   session: AsyncSession = Depends(get_session)):
    """Какие уведомления приходят сотруднику: галочки по видам, доступным его роли."""
    from app.services import tg
    target = await session.get(Staff, staff_id)
    if target is None:
        return _redir("/admin/staff")
    form = await request.form()
    target.tg_prefs = {k: form.get(k) == "on" for k, (_, roles) in tg.KINDS.items() if target.role in roles}
    audit(session, staff.id, "tg_prefs", f"staff:{target.id}")
    await session.commit()
    flash(request, f"Уведомления для {target.name} сохранены")
    return _redir("/admin/staff")


@router.post("/tg/settings")
async def tg_settings(request: Request, report_time: str = Form("22:00"), staff: Staff = Depends(require()),
                      session: AsyncSession = Depends(get_session)):
    if not re.fullmatch(r"([01]\d|2[0-3]):[0-5]\d", report_time.strip()):
        flash(request, "Время отчёта — в формате ЧЧ:ММ, например 22:00", "err")
        return _redir("/admin/staff")
    await app_settings.set_value(session, "tg_report_time", report_time.strip())
    audit(session, staff.id, "tg_settings", "", report_time.strip())
    await session.commit()
    flash(request, f"Ежедневный отчёт — в {report_time.strip()} (Алматы)")
    return _redir("/admin/staff")


# ---------- платежи и журнал действий ----------
@router.get("/payments")
async def payments_page(request: Request, method: str = "", staff: Staff = Depends(require()),
                        session: AsyncSession = Depends(get_session)):
    q = select(Payment).order_by(Payment.id.desc()).limit(300)
    if method:
        q = q.where(Payment.method == method)
    rows = (await session.execute(q)).scalars().all()
    # итог считаем по всей выборке, а не по 300 показанным строкам
    tq = select(func.coalesce(func.sum(Payment.amount), 0)).where(Payment.status == "paid")
    if method:
        tq = tq.where(Payment.method == method)
    grand_total = (await session.execute(tq)).scalar_one()
    names = {p.id: p.name for p in (await session.execute(select(Profile).where(
        Profile.id.in_([r.profile_id for r in rows if r.profile_id] or [0])))).scalars()}
    staff_names = {s.id: s.name for s in (await session.execute(select(Staff))).scalars()}
    return await render(request, "payments.html", staff, session, active="payments", rows=rows, names=names,
                        staff_names=staff_names, method=method,
                        total=grand_total)


@router.get("/audit")
async def audit_page(request: Request, staff: Staff = Depends(require()), session: AsyncSession = Depends(get_session)):
    rows = (await session.execute(select(AuditLog).order_by(AuditLog.id.desc()).limit(300))).scalars().all()
    return await render(request, "audit.html", staff, session, active="audit", rows=rows)
