"""Напоминания по ТЗ 4.5. Запускаются почасово и ночью; повторы исключает dedupe-ключ."""
from datetime import datetime

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Attendance, Booking, Membership, Profile, ScheduleSlot
from app.services import app_settings
from app.services.app_config import notif_text
from app.services.memberships import effective_status, membership_query
from app.services.notifications import notify
from app.services.schedule import occurrence, slot_start
from app.timeutil import local_now


async def run_reminders(session: AsyncSession, now: datetime | None = None) -> dict[str, int]:
    now = now or local_now()
    today = now.date()
    cfg = await app_settings.get_all(session)
    low = int(cfg["remind_low_visits"])
    days_before = int(cfg["remind_days_before_end"])
    hours_before = float(cfg["remind_before_class_hours"])
    inactive_days = int(cfg["remind_inactive_days"])
    counts = {"low_visits": 0, "ending": 0, "expired": 0, "class": 0, "inactive": 0}

    rows = (await session.execute(
        membership_query().join(Profile, Profile.id == Membership.profile_id)
        .where(Membership.status == "active", Profile.deleted_at.is_(None)))).scalars().all()
    profiles = {p.id: p for p in (await session.execute(select(Profile).where(
        Profile.id.in_({m.profile_id for m in rows} or {0})))).scalars()}
    live = [m for m in rows if effective_status(m, today) == "active"]
    for m in rows:
        p = profiles[m.profile_id]
        st = effective_status(m, today)
        base = {"membership_id": m.id}
        if st == "expired" or st == "exhausted":
            # не пугаем тех, кто уже продлился на ту же секцию, и не поднимаем «древние» абонементы
            renewed = any(o.profile_id == m.profile_id and o.id != m.id and set(o.section_ids) & set(m.section_ids)
                          for o in live)
            fresh = m.ends_on is None or (today - m.ends_on).days <= 7
            if not renewed and fresh and await notify(session, p.user_id, "expired",
                            *notif_text(cfg, "expired", plan=m.name),
                            profile_id=p.id, data={**base, "action": "renew"}, dedupe=f"expired:{m.id}"):
                counts["expired"] += 1
            if st == "expired":
                m.status = "expired"
            continue
        if m.visits_left is not None and 0 < m.visits_left <= low:
            if await notify(session, p.user_id, "low_visits", *notif_text(cfg, "low_visits", plan=m.name, left=m.visits_left),
                            profile_id=p.id, data=base, dedupe=f"low_visits:{m.id}"):
                counts["low_visits"] += 1
        if m.ends_on is not None and 0 <= (m.ends_on - today).days <= days_before:
            left = (m.ends_on - today).days
            if await notify(session, p.user_id, "ending", *notif_text(cfg, "ending", plan=m.name, days=left), profile_id=p.id,
                            data={**base, "action": "renew"}, dedupe=f"ending:{m.id}"):
                counts["ending"] += 1

    # за N часов до записанной тренировки
    bookings = (await session.execute(select(Booking, ScheduleSlot, Profile).join(
        ScheduleSlot, ScheduleSlot.id == Booking.slot_id).join(Profile, Profile.id == Booking.profile_id).where(
        Booking.status == "booked", Booking.date >= today))).all()
    for b, slot, p in bookings:
        delta = (slot_start(slot, b.date) - now).total_seconds() / 3600
        if delta > hours_before + 24:  # перенос на дату не сдвигает занятие больше чем на сутки — дальние не трогаем
            continue
        occ, cancelled = await occurrence(session, slot, b.date)
        delta = (slot_start(occ, b.date) - now).total_seconds() / 3600
        if not cancelled and 0 < delta <= hours_before:
            if await notify(session, p.user_id, "class",
                            *notif_text(cfg, "class", time=f"{occ.start_time:%H:%M}", section=slot.section.name),
                            profile_id=p.id,
                            data={"slot_id": slot.id, "date": b.date.isoformat()}, dedupe=f"class:{b.id}"):
                counts["class"] += 1

    # «давно не был»: только тем, у кого есть живой абонемент
    last = dict((await session.execute(
        select(Attendance.profile_id, func.max(Attendance.date)).group_by(Attendance.profile_id))).all())
    active_ids = {m.profile_id for m in rows if effective_status(m, today) == "active"}
    for pid in active_ids:
        d = last.get(pid)
        if d is None or (today - d).days < inactive_days:
            continue
        p = profiles[pid]
        if await notify(session, p.user_id, "inactive", *notif_text(cfg, "inactive", days=(today - d).days),
                        profile_id=pid, dedupe=f"inactive:{pid}:{d.isoformat()}"):
            counts["inactive"] += 1
    return counts
