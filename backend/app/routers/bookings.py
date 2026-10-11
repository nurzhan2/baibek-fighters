"""Запись на занятия и лист ожидания."""
from datetime import date, timedelta

from fastapi import APIRouter, Depends
from pydantic import BaseModel
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db import get_session
from app.deps import api_error, current_user, own_profile
from app.models import Booking, Profile, ScheduleSlot, User
from app.services import app_settings
from app.services.memberships import effective_status, profile_memberships
from app.services.notifications import notify
from app.services.schedule import occurrence, slot_active_on, slot_start
from app.timeutil import local_now, local_today

router = APIRouter(prefix="/bookings", tags=["bookings"])


def booking_dict(b: Booking) -> dict:
    s = b.slot
    return {"id": b.id, "slot_id": b.slot_id, "profile_id": b.profile_id, "date": b.date.isoformat(),
            "status": b.status, "start_time": s.start_time.strftime("%H:%M"),
            "end_time": s.end_time.strftime("%H:%M"), "section": {"id": s.section.id, "name": s.section.name},
            "trainer": s.trainer.name if s.trainer else None, "room": s.room_name}


class BookingBody(BaseModel):
    slot_id: int
    date: date
    profile_id: int | None = None


async def _capacity_used(session: AsyncSession, slot_id: int, d: date) -> int:
    return (await session.execute(select(func.count()).select_from(Booking).where(
        Booking.slot_id == slot_id, Booking.date == d, Booking.status == "booked"))).scalar_one()


@router.post("", status_code=201)
async def create_booking(body: BookingBody, user: User = Depends(current_user),
                         session: AsyncSession = Depends(get_session)):
    profile = await own_profile(session, user, body.profile_id)
    # блокируем слот, чтобы две записи на последнее место не прошли одновременно
    slot = (await session.execute(select(ScheduleSlot).where(ScheduleSlot.id == body.slot_id)
                                  .with_for_update(of=ScheduleSlot))).scalars().first()
    if slot is None or not slot_active_on(slot, body.date):
        raise api_error(404, "slot_not_found", "Занятие не найдено")
    if not slot.section.requires_booking:
        raise api_error(400, "booking_not_required", "На эту секцию запись не нужна")
    cfg = await app_settings.get_all(session)
    today = local_today()
    if body.date < today or body.date > today + timedelta(days=int(cfg["booking_days_ahead"])):
        raise api_error(400, "date_out_of_range", "Дата вне допустимого периода записи")
    occ, cancelled = await occurrence(session, slot, body.date)  # время могли перенести на эту дату
    if cancelled:
        raise api_error(409, "class_cancelled", "Занятие отменено")
    if slot_start(occ, body.date) <= local_now():
        raise api_error(400, "class_started", "Занятие уже началось")
    if not any(effective_status(m, body.date) == "active" and slot.section_id in m.section_ids
               for m in await profile_memberships(session, profile.id)):
        raise api_error(403, "no_membership", "Нужен действующий абонемент на эту секцию")
    existing = (await session.execute(select(Booking).where(
        Booking.slot_id == slot.id, Booking.date == body.date, Booking.profile_id == profile.id,
        Booking.status != "cancelled"))).scalars().first()
    if existing:
        raise api_error(409, "already_booked", "Вы уже записаны")
    cap = slot.capacity or slot.section.capacity
    status = "booked" if await _capacity_used(session, slot.id, body.date) < cap else "waitlist"
    b = Booking(slot_id=slot.id, profile_id=profile.id, date=body.date, status=status)
    session.add(b)
    await session.commit()
    await session.refresh(b)
    out = booking_dict(b)
    if status == "waitlist":
        pos = (await session.execute(select(func.count()).select_from(Booking).where(
            Booking.slot_id == slot.id, Booking.date == body.date, Booking.status == "waitlist",
            Booking.id <= b.id))).scalar_one()
        out["waitlist_position"] = pos
    return out


@router.get("")
async def my_bookings(profile_id: int | None = None, user: User = Depends(current_user),
                      session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, profile_id)
    rows = (await session.execute(select(Booking).where(
        Booking.profile_id == p.id, Booking.status != "cancelled", Booking.date >= local_today())
        .order_by(Booking.date, Booking.id))).scalars().all()
    return {"items": [booking_dict(b) for b in rows]}


@router.delete("/{booking_id}")
async def cancel_booking(booking_id: int, user: User = Depends(current_user),
                         session: AsyncSession = Depends(get_session)):
    b = (await session.execute(select(Booking).join(Profile, Profile.id == Booking.profile_id).where(
        Booking.id == booking_id, Profile.user_id == user.id))).scalar_one_or_none()
    if b is None or b.status == "cancelled":
        raise api_error(404, "booking_not_found", "Запись не найдена")
    # та же блокировка слота, что при записи: две отмены подряд не продвинут одного и того же человека из листа ожидания
    await session.execute(select(ScheduleSlot.id).where(ScheduleSlot.id == b.slot_id).with_for_update(of=ScheduleSlot))
    await session.refresh(b)
    if b.status == "cancelled":
        raise api_error(404, "booking_not_found", "Запись не найдена")
    hours = float(await app_settings.get(session, "booking_cancel_hours"))
    occ, _ = await occurrence(session, b.slot, b.date)
    if b.status == "booked" and (slot_start(occ, b.date) - local_now()).total_seconds() < hours * 3600:
        raise api_error(409, "too_late_to_cancel", f"Отмена возможна не позднее чем за {hours:g} ч до начала")
    was_booked = b.status == "booked"
    b.status = "cancelled"
    await session.flush()
    if was_booked:
        await promote_waitlist(session, b.slot, b.date)
    await session.commit()
    return {"ok": True}


async def promote_waitlist(session: AsyncSession, slot: ScheduleSlot, d: date) -> None:
    """Освободилось место → первому в листе ожидания + пуш."""
    cap = slot.capacity or slot.section.capacity
    while await _capacity_used(session, slot.id, d) < cap:
        nxt = (await session.execute(select(Booking).where(
            Booking.slot_id == slot.id, Booking.date == d, Booking.status == "waitlist")
            .order_by(Booking.id).limit(1).with_for_update(skip_locked=True, of=Booking))).scalars().first()
        if nxt is None:
            return
        nxt.status = "booked"
        await session.flush()
        prof = await session.get(Profile, nxt.profile_id)
        await notify(session, prof.user_id, "waitlist", "Освободилось место!",
                     f"{slot.section.name}, {d:%d.%m} в {slot.start_time:%H:%M} — вы записаны",
                     profile_id=prof.id, data={"slot_id": slot.id, "date": d.isoformat()},
                     dedupe=f"waitlist:{nxt.id}")
