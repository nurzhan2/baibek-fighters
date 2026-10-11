"""Оценка тренера после занятия (s18). Через ~1 ч после отметки на главной появляется ненавязчивая карточка
«Как прошла тренировка?» — один раз за занятие: оценил или закрыл — больше не показываем. Тренер видит только
средний балл (анонимно), владелец — всё в аналитике (вкладка «Тренеры»)."""
from datetime import datetime, timedelta

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Attendance, ClassRating, ScheduleSlot, Trainer
from app.services import app_settings
from app.services.schedule import occurrence
from app.timeutil import local_now, to_local

PROMPT_WINDOW_HOURS = 24  # позже суток о тренировке уже не спрашиваем


async def pending_prompt(session: AsyncSession, profile_id: int, now: datetime | None = None) -> dict | None:
    now = now or local_now()
    delay = int(await app_settings.get(session, "rating_delay_minutes") or 60)
    a = (await session.execute(
        select(Attendance).outerjoin(ClassRating, ClassRating.attendance_id == Attendance.id).where(
            Attendance.profile_id == profile_id, ClassRating.id.is_(None), Attendance.rating_dismissed_at.is_(None),
            Attendance.checked_at <= now - timedelta(minutes=delay),
            Attendance.checked_at >= now - timedelta(hours=PROMPT_WINDOW_HOURS))
        .order_by(Attendance.checked_at.desc()).limit(1))).scalars().first()
    if a is None:
        return None
    trainer = await trainer_for(session, a)
    return {"attendance_id": a.id, "date": a.date.isoformat(), "checked_at": to_local(a.checked_at).isoformat(),
            "section": {"id": a.section.id, "name": a.section.name, "name_kk": a.section.name_kk,
                        "color": a.section.color},
            "trainer": {"id": trainer.id, "name": trainer.name, "photo_url": trainer.photo_url} if trainer else None}


async def trainer_for(session: AsyncSession, a: Attendance) -> Trainer | None:
    """Кто вёл занятие: с учётом замены тренера на эту дату (s9). Ручная отметка без занятия — тренер неизвестен."""
    if not a.slot_id:
        return None
    slot = await session.get(ScheduleSlot, a.slot_id)
    if slot is None:
        return None
    occ, _ = await occurrence(session, slot, a.date)
    tid = occ.trainer_id
    return await session.get(Trainer, tid) if tid else None


async def trainer_summary(session: AsyncSession, trainer_id: int | None) -> dict:
    """Средний балл тренера без имён и комментариев — то, что видит сам тренер."""
    if not trainer_id:
        return {"avg": None, "count": 0, "dist": {}}
    rows = (await session.execute(select(ClassRating.stars, func.count()).where(
        ClassRating.trainer_id == trainer_id).group_by(ClassRating.stars))).all()
    count = sum(n for _, n in rows)
    avg = round(sum(s * n for s, n in rows) / count, 2) if count else None
    return {"avg": avg, "count": count, "dist": {int(s): n for s, n in rows}}
