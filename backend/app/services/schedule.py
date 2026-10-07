"""Расписание: вхождения слотов по датам с учётом отмен и периода действия."""
from datetime import date, datetime, timedelta

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload

from app.models import ScheduleSlot, SlotCancellation
from app.timeutil import combine_local


def slot_active_on(slot: ScheduleSlot, d: date) -> bool:
    return slot.weekday == d.weekday() and slot.valid_from <= d and (slot.valid_to is None or d <= slot.valid_to)


async def slots_for_range(session: AsyncSession, start: date, end: date, *,
                          section_ids: list[int] | None = None) -> list[tuple[ScheduleSlot, date, bool]]:
    """Все занятия в [start, end]: (слот, дата, отменено)."""
    q = select(ScheduleSlot).options(joinedload(ScheduleSlot.section), joinedload(ScheduleSlot.trainer)).where(
        ScheduleSlot.valid_from <= end)
    if section_ids is not None:
        q = q.where(ScheduleSlot.section_id.in_(section_ids))
    slots = (await session.execute(q)).scalars().unique().all()
    cancels = (await session.execute(select(SlotCancellation).where(
        SlotCancellation.date >= start, SlotCancellation.date <= end))).scalars().all()
    cancelled = {(c.slot_id, c.date) for c in cancels}
    result = []
    d = start
    while d <= end:
        for s in slots:
            if slot_active_on(s, d):
                result.append((s, d, (s.id, d) in cancelled))
        d += timedelta(days=1)
    result.sort(key=lambda x: (x[1], x[0].start_time))
    return result


def slot_start(slot: ScheduleSlot, d: date) -> datetime:
    return combine_local(d, slot.start_time)


def slot_end(slot: ScheduleSlot, d: date) -> datetime:
    return combine_local(d, slot.end_time)
