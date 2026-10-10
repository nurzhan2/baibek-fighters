"""Расписание: вхождения слотов по датам с учётом периода действия и исключений на дату
(отмена или изменение времени / тренера / зала — s9)."""
from datetime import date, datetime, time, timedelta

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload

from app.models import Room, ScheduleSlot, SlotCancellation, Trainer
from app.timeutil import combine_local


def slot_active_on(slot: ScheduleSlot, d: date) -> bool:
    return slot.weekday == d.weekday() and slot.valid_from <= d and (slot.valid_to is None or d <= slot.valid_to)


class SlotView:
    """Слот с применённым изменением на конкретную дату. Остальные атрибуты берутся у исходного слота,
    поэтому везде, где ждут ScheduleSlot (записи, стрик, ИИ-план), вид подставляется прозрачно."""

    def __init__(self, slot: ScheduleSlot, exc: SlotCancellation, trainers: dict[int, Trainer], rooms: dict[int, Room]):
        self._slot = slot
        self.exception = exc
        self.start_time: time = exc.start_time or slot.start_time
        self.end_time: time = exc.end_time or slot.end_time
        self.trainer_id = exc.trainer_id or slot.trainer_id
        self.trainer = trainers.get(exc.trainer_id) if exc.trainer_id else slot.trainer
        self.room_id = exc.room_id or slot.room_id
        self.room_ref = rooms.get(exc.room_id) if exc.room_id else slot.room_ref

    @property
    def room_name(self) -> str:
        return self.room_ref.name if self.room_ref is not None else self._slot.room

    def __getattr__(self, name):
        return getattr(self._slot, name)


async def slots_for_range(session: AsyncSession, start: date, end: date, *,
                          section_ids: list[int] | None = None) -> list[tuple[ScheduleSlot, date, bool]]:
    """Все занятия в [start, end]: (слот или SlotView с изменением на дату, дата, отменено)."""
    q = select(ScheduleSlot).options(joinedload(ScheduleSlot.section), joinedload(ScheduleSlot.trainer),
                                     joinedload(ScheduleSlot.room_ref)).where(ScheduleSlot.valid_from <= end)
    if section_ids is not None:
        q = q.where(ScheduleSlot.section_id.in_(section_ids))
    slots = (await session.execute(q)).scalars().unique().all()
    excs = (await session.execute(select(SlotCancellation).where(
        SlotCancellation.date >= start, SlotCancellation.date <= end))).scalars().all()
    by_key = {(c.slot_id, c.date): c for c in excs}
    changes = [c for c in excs if c.kind == "change"]
    trainers, rooms = {}, {}
    if changes:
        tids = {c.trainer_id for c in changes if c.trainer_id}
        rids = {c.room_id for c in changes if c.room_id}
        if tids:
            trainers = {t.id: t for t in (await session.execute(select(Trainer).where(Trainer.id.in_(tids)))).scalars()}
        if rids:
            rooms = {r.id: r for r in (await session.execute(select(Room).where(Room.id.in_(rids)))).scalars()}
    result = []
    d = start
    while d <= end:
        for s in slots:
            if slot_active_on(s, d):
                exc = by_key.get((s.id, d))
                if exc is not None and exc.kind == "change":
                    result.append((SlotView(s, exc, trainers, rooms), d, False))
                else:
                    result.append((s, d, exc is not None))
        d += timedelta(days=1)
    result.sort(key=lambda x: (x[1], x[0].start_time))
    return result


async def occurrence(session: AsyncSession, slot: ScheduleSlot, d: date) -> tuple[ScheduleSlot, bool]:
    """Одно занятие на дату с учётом исключения: (слот или SlotView, отменено)."""
    exc = (await session.execute(select(SlotCancellation).where(
        SlotCancellation.slot_id == slot.id, SlotCancellation.date == d))).scalar_one_or_none()
    if exc is None:
        return slot, False
    if exc.kind != "change":
        return slot, True
    trainers = {exc.trainer_id: await session.get(Trainer, exc.trainer_id)} if exc.trainer_id else {}
    rooms = {exc.room_id: await session.get(Room, exc.room_id)} if exc.room_id else {}
    return SlotView(slot, exc, trainers, rooms), False


def slot_start(slot: ScheduleSlot, d: date) -> datetime:
    return combine_local(d, slot.start_time)


def slot_end(slot: ScheduleSlot, d: date) -> datetime:
    return combine_local(d, slot.end_time)
