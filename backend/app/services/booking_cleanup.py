"""Отмена будущих записей, когда занятие исчезло из расписания или профиль удалён."""
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Booking, Profile
from app.services.notifications import notify
from app.timeutil import local_today


async def cancel_future_bookings(session: AsyncSession, *, slot_ids: list[int] | None = None,
                                 profile_ids: list[int] | None = None, title: str | None = None,
                                 body: str | None = None) -> int:
    """Отменяет записи (и лист ожидания) на сегодня и позже.

    slot_ids — занятие перенесено/удалено: записанных предупреждаем уведомлением, иначе они придут впустую
    и будут занимать места в сетке. profile_ids — профиль удалён: места возвращаем листу ожидания.
    """
    q = select(Booking).where(Booking.status != "cancelled", Booking.date >= local_today())
    if slot_ids is not None:
        q = q.where(Booking.slot_id.in_(slot_ids or [0]))
    if profile_ids is not None:
        q = q.where(Booking.profile_id.in_(profile_ids or [0]))
    rows = (await session.execute(q)).scalars().all()
    freed: set[tuple[int, object]] = set()
    for b in rows:
        if b.status == "booked":
            freed.add((b.slot_id, b.date))
        b.status = "cancelled"
        if title:
            prof = await session.get(Profile, b.profile_id)
            if prof is not None:
                await notify(session, prof.user_id, "schedule", title, body or "", profile_id=prof.id,
                             dedupe=f"bk-cancel:{b.id}")
    await session.flush()
    if profile_ids is not None and slot_ids is None:
        from app.routers.bookings import promote_waitlist  # поздний импорт: избегаем цикла
        from app.models import ScheduleSlot
        for slot_id, d in freed:
            slot = await session.get(ScheduleSlot, slot_id)
            if slot is not None:
                await promote_waitlist(session, slot, d)  # type: ignore[arg-type]
    return len(rows)
