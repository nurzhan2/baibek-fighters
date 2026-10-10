from datetime import date, datetime, timedelta

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db import get_session
from app.deps import current_user, own_profile
from app.models import Booking, ScheduleSlot, Section, Trainer, User
from app.services import app_settings
from app.services.schedule import SlotView, slot_end, slot_start, slots_for_range
from app.timeutil import local_now, local_today, week_start

router = APIRouter(tags=["schedule"])


def trainer_dict(t: Trainer, sections: list[Section] | None = None) -> dict:
    d = {"id": t.id, "name": t.name, "bio": t.bio, "regalia": t.regalia, "photo_url": t.photo_url}
    if sections is not None:
        d["section_ids"] = [s.id for s in sections]
    return d


def section_dict(s: Section) -> dict:
    return {"id": s.id, "name": s.name, "name_kk": s.name_kk, "description": s.description,
            "description_kk": s.description_kk, "photo_url": s.photo_url, "age_min": s.age_min, "age_max": s.age_max,
            "color": s.color, "icon": s.icon, "capacity": s.capacity, "requires_booking": s.requires_booking,
            "is_kids": s.is_kids, "sort": s.sort, "trainer_ids": [t.id for t in s.trainers]}


async def booked_counts(session: AsyncSession, keys: list[tuple[int, date]]) -> dict[tuple[int, date], int]:
    if not keys:
        return {}
    rows = (await session.execute(
        select(Booking.slot_id, Booking.date, func.count()).where(
            Booking.status == "booked", Booking.slot_id.in_({k[0] for k in keys}),
            Booking.date >= min(k[1] for k in keys), Booking.date <= max(k[1] for k in keys),
        ).group_by(Booking.slot_id, Booking.date))).all()
    return {(r[0], r[1]): r[2] for r in rows}


def slot_item(slot: ScheduleSlot, d: date, cancelled: bool, booked: int, mine: Booking | None = None) -> dict:
    cap = slot.capacity or slot.section.capacity
    return {
        "slot_id": slot.id, "date": d.isoformat(), "weekday": slot.weekday,
        "start_time": slot.start_time.strftime("%H:%M"), "end_time": slot.end_time.strftime("%H:%M"),
        "starts_at": slot_start(slot, d).isoformat(), "ends_at": slot_end(slot, d).isoformat(),
        "section": {"id": slot.section.id, "name": slot.section.name, "color": slot.section.color,
                    "requires_booking": slot.section.requires_booking},
        "trainer": None if slot.trainer is None else {"id": slot.trainer.id, "name": slot.trainer.name,
                                                      "photo_url": slot.trainer.photo_url},
        "room": slot.room_name, "room_id": slot.room_id, "capacity": cap, "booked": booked, "cancelled": cancelled,
        # изменение на эту дату (s9): время/тренер/зал уже подставлены, приложение показывает пометку
        "changed": isinstance(slot, SlotView), "note": slot.exception.reason if isinstance(slot, SlotView) else "",
        "my_booking": None if mine is None else {"id": mine.id, "status": mine.status},
    }


@router.get("/sections")
async def list_sections(session: AsyncSession = Depends(get_session), user: User = Depends(current_user)):
    rows = (await session.execute(select(Section).where(Section.active.is_(True)).order_by(Section.sort, Section.id))).scalars().all()
    return {"items": [section_dict(s) for s in rows]}


@router.get("/trainers")
async def list_trainers(session: AsyncSession = Depends(get_session), user: User = Depends(current_user)):
    rows = (await session.execute(select(Trainer).where(Trainer.active.is_(True)).order_by(Trainer.sort, Trainer.id))).scalars().all()
    sections = (await session.execute(select(Section).where(Section.active.is_(True)))).scalars().all()
    return {"items": [trainer_dict(t, [s for s in sections if t in s.trainers]) for t in rows]}


@router.get("/trainers/{trainer_id}")
async def get_trainer(trainer_id: int, session: AsyncSession = Depends(get_session), user: User = Depends(current_user)):
    from app.deps import api_error
    t = await session.get(Trainer, trainer_id)
    if t is None or not t.active:
        raise api_error(404, "not_found", "Тренер не найден")
    sections = (await session.execute(select(Section).where(Section.active.is_(True)))).scalars().all()
    return trainer_dict(t, [s for s in sections if t in s.trainers])


@router.get("/schedule")
async def schedule(
    date_from: date | None = Query(None, alias="from"), date_to: date | None = Query(None, alias="to"),
    section_id: int | None = None, trainer_id: int | None = None, profile_id: int | None = None,
    session: AsyncSession = Depends(get_session), user: User = Depends(current_user),
):
    """Занятия за период (по умолчанию — текущая неделя, максимум 31 день)."""
    start = date_from or week_start(local_today())
    end = date_to or start + timedelta(days=6)
    end = min(end, start + timedelta(days=30))
    profile = await own_profile(session, user, profile_id)
    items = await slots_for_range(session, start, end, section_ids=[section_id] if section_id else None)
    items = [(s, d, c) for s, d, c in items if s.section.active and (trainer_id is None or s.trainer_id == trainer_id)]
    counts = await booked_counts(session, [(s.id, d) for s, d, _ in items])
    mine = {}
    if items:
        for b in (await session.execute(select(Booking).where(
                Booking.profile_id == profile.id, Booking.status != "cancelled",
                Booking.date >= start, Booking.date <= end))).scalars():
            mine[(b.slot_id, b.date)] = b
    return {"from": start.isoformat(), "to": end.isoformat(),
            "items": [slot_item(s, d, c, counts.get((s.id, d), 0), mine.get((s.id, d))) for s, d, c in items]}
