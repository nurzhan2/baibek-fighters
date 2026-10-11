"""Отметка посещения (ТЗ п. 6): проверка QR → выбор абонемента/секции → списание →
защита от двойной отметки → стрик и ачивки → ответ для экрана сканера."""
from datetime import datetime, timedelta

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Attendance, Profile, ScheduleSlot, Section, User
from app.security import mark_qr_used, parse_qr_token, qr_is_used
from app.services import achievements, app_settings
from app.services.app_config import notif_text
from app.services.memberships import effective_status, membership_dict, profile_memberships
from app.services.notifications import notify
from app.services.schedule import slot_end, slot_start, slots_for_range
from app.services.streaks import recalculate, streak_dict
from app.timeutil import local_now, to_local
from datetime import timedelta as _td

MESSAGES = {
    "ok": "Пропущен",
    "qr_invalid": "QR недействителен",
    "qr_expired": "QR просрочен — обновите QR в приложении",
    "qr_used": "QR уже использован — обновите QR в приложении",
    "not_found": "Клиент не найден",
    "no_membership": "Нет абонемента на эту секцию",
    "expired": "Абонемент истёк",
    "no_visits": "Посещения закончились",
    "already_checked_in": "Уже отмечен сегодня",
    "choose_section": "Выберите секцию",
    "other_section": "Клиент другой группы — отметит администратор",
}


def profile_brief(p: Profile) -> dict:
    return {"id": p.id, "name": p.name, "avatar_url": p.avatar_url, "is_child": p.is_child,
            "birth_date": p.birth_date.isoformat() if p.birth_date else None}


def _result(code: str, **extra) -> dict:
    return {"ok": code == "ok", "code": code, "message": MESSAGES[code], **extra}


async def current_slots(session: AsyncSession, now: datetime) -> dict[int, ScheduleSlot]:
    """Секция → слот, который идёт сейчас (допуск: за 30 минут до начала)."""
    today = now.date()
    res: dict[int, ScheduleSlot] = {}
    for slot, d, cancelled in await slots_for_range(session, today, today):
        if cancelled:
            continue
        if slot_start(slot, d) - _td(minutes=30) <= now <= slot_end(slot, d):
            res.setdefault(slot.section_id, slot)
    return res


async def check_in(
    session: AsyncSession, *, token: str | None = None, profile_id: int | None = None,
    section_id: int | None = None, staff_id: int | None = None, now: datetime | None = None,
    token_now: float | None = None, allowed_sections: list[int] | None = None,
) -> dict:
    """Либо token (скан QR), либо profile_id (ручная отметка). Вызывающий делает commit.
    allowed_sections — секции, которые сотруднику можно отмечать (тренер — только свои группы; None — все)."""
    method = "qr"
    if token is not None:
        status, profile_id = parse_qr_token(token, token_now)
        if status != "ok":
            return _result("qr_invalid" if status == "invalid" else "qr_expired")
    else:
        method = "manual"
    now = now or local_now()
    today = now.date()

    profile = (await session.execute(
        select(Profile).where(Profile.id == profile_id).with_for_update(of=Profile))).scalar_one_or_none()
    user = await session.get(User, profile.user_id) if profile else None
    if profile is None or profile.deleted_at is not None or user is None or user.deleted_at is not None:
        return _result("not_found")
    brief = profile_brief(profile)

    mems = await profile_memberships(session, profile.id)
    valid = [m for m in mems if effective_status(m, today) == "active"]
    if not valid:
        statuses = {effective_status(m, today) for m in mems}
        code = ("no_membership" if not mems else "no_visits" if "exhausted" in statuses else "expired")
        last = mems[0] if mems else None
        return _result(code, profile=brief, membership=membership_dict(m=last, today=today) if last else None)

    candidates: dict[int, list] = {}
    for m in valid:
        for sid in m.section_ids:
            if allowed_sections is None or sid in allowed_sections:
                candidates.setdefault(sid, []).append(m)
    if not candidates:  # абонемент есть, но на чужие группы — списывать тренеру нельзя
        return _result("other_section", profile=brief, membership=membership_dict(valid[0], today))
    sections = {s.id: s for s in (await session.execute(
        select(Section).where(Section.id.in_(list(candidates))))).scalars()}

    running = await current_slots(session, now)
    if section_id is None:
        live = [s for s in candidates if s in running]
        if len(live) == 1:
            section_id = live[0]
        elif len(candidates) == 1:
            section_id = next(iter(candidates))
        else:
            ordered = sorted(candidates, key=lambda s: (s not in running, sections[s].name))
            options = [{"section_id": s, "name": sections[s].name, "color": sections[s].color,
                        "current": s in running} for s in ordered]
            return _result("choose_section", profile=brief, options=options)
    elif section_id not in candidates:
        foreign = allowed_sections is not None and section_id not in allowed_sections
        return _result("other_section" if foreign else "no_membership", profile=brief)

    dup = (await session.execute(select(Attendance.id).where(
        Attendance.profile_id == profile.id, Attendance.section_id == section_id,
        Attendance.date == today))).first()
    section = sections[section_id]
    sec_brief = {"id": section.id, "name": section.name, "color": section.color}
    if dup:
        return _result("already_checked_in", profile=brief, section=sec_brief)

    if token is not None and qr_is_used(token):  # повтор того же QR (скриншот) не пускает снова
        return _result("qr_used", profile=brief, section=sec_brief)

    chosen = sorted(candidates[section_id], key=lambda m: (m.ends_on is None, m.ends_on or today, m.id))[0]
    if chosen.starts_on is None:  # тариф «срок с первого посещения»
        chosen.starts_on = today
        chosen.ends_on = today + timedelta(days=chosen.duration_days)
    if chosen.visits_left is not None:
        chosen.visits_left -= 1
    att = Attendance(profile_id=profile.id, membership_id=chosen.id, section_id=section_id,
                     slot_id=running[section_id].id if section_id in running else None, date=today,
                     checked_at=now, method=method, staff_id=staff_id)
    try:
        async with session.begin_nested():
            session.add(att)
            await session.flush()
    except IntegrityError:  # параллельная отметка успела раньше
        return _result("already_checked_in", profile=brief, section=sec_brief)

    if token is not None:
        mark_qr_used(token)
    cfg = await app_settings.get_all(session)
    state = await recalculate(session, profile.id, today)
    new_ach = await achievements.evaluate(session, profile.id, streak_best=state.best,
                                          week_best=state.week_best, last_checked_at=now)
    total = await achievements.total_visits(session, profile.id)

    # напоминание «осталось N посещений» сразу при списании
    if chosen.visits_left is not None and chosen.visits_left == int(cfg["remind_low_visits"]) > 0:
        await notify(session, user.id, "low_visits",
                     *notif_text(cfg, "low_visits", plan=chosen.name, left=chosen.visits_left),
                     profile_id=profile.id, data={"membership_id": chosen.id},
                     dedupe=f"low_visits:{chosen.id}")
    for a in new_ach:
        await notify(session, user.id, "achievement", f"Новая ачивка: {a.title}", a.description,
                     profile_id=profile.id, data={"achievement": a.code}, dedupe=f"ach:{profile.id}:{a.code}")
    if profile.is_child:  # s18: семейный аккаунт — родитель видит, что ребёнок дошёл до тренировки
        left = "∞" if chosen.visits_left is None else chosen.visits_left
        await notify(session, user.id, "child_visit",
                     *notif_text(cfg, "child_visit", lang=user.lang or "ru", name=(profile.name or "").split(" ")[0],
                                 section=section.name, time=f"{to_local(now):%H:%M}", left=left),
                     profile_id=profile.id, data={"profile_id": profile.id, "attendance_id": att.id},
                     dedupe=f"child_visit:{att.id}")

    return _result(
        "ok", profile=brief, section=sec_brief, attendance_id=att.id, method=method,
        membership=membership_dict(chosen, today), streak=streak_dict(state),
        total_visits=total,
        new_achievements=[{"code": a.code, "title": a.title} for a in new_ach],
        checked_at=to_local(now).isoformat(),
    )
