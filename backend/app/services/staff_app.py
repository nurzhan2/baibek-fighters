"""Приложение Baibek Staff (s10): права ролей, область видимости тренера, идемпотентность повторов
при плохом интернете, сводки «Сегодня» и «Группа на занятие»."""
import time
from datetime import date, datetime

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Attendance, Booking, Membership, Payment, Profile, Section, Staff
from app.services.memberships import effective_status
from app.services.schedule import slot_end, slot_start, slots_for_range
from app.timeutil import to_local

ROLE_TITLES = {"owner": "Владелец", "admin": "Администратор", "trainer": "Тренер"}

# Права приложения. Деньги (касса, суммы, продажа) тренеру не показываются — требование заказчика.
PERMISSIONS = {
    "owner": ["scan", "checkin", "sell", "money", "clients_create", "clients_all", "classes_all"],
    "admin": ["scan", "checkin", "sell", "money", "clients_create", "clients_all", "classes_all"],
    "trainer": ["scan", "checkin"],
}

# Способы оплаты на ресепшене (онлайн-оплаты в приложении клиента идут отдельно — mock/kaspi/freedompay).
SALE_METHODS = ("cash", "kaspi_transfer", "kaspi_qr")
CASH_GROUPS = {"cash": "cash", "kaspi_transfer": "kaspi_transfer", "kaspi_qr": "kaspi_qr", "transfer": "kaspi_transfer",
               "kaspi_manual": "kaspi_transfer"}


def can(staff: Staff, perm: str) -> bool:
    return perm in PERMISSIONS.get(staff.role, [])


def staff_dict(s: Staff) -> dict:
    return {"id": s.id, "name": s.name, "login": s.login, "phone": s.phone, "role": s.role,
            "role_title": ROLE_TITLES.get(s.role, s.role), "trainer_id": s.trainer_id,
            "permissions": PERMISSIONS.get(s.role, [])}


async def trainer_sections(session: AsyncSession, staff: Staff) -> list[int] | None:
    """None — без ограничений; тренер — секции, к которым привязана его карточка тренера."""
    if staff.role != "trainer":
        return None
    if not staff.trainer_id:
        return []
    rows = (await session.execute(select(Section).where(Section.active.is_(True)))).scalars().all()
    return [s.id for s in rows if any(t.id == staff.trainer_id for t in s.trainers)]


# ---------- идемпотентность ----------
# Сотрудник на плохом интернете жмёт «Повторить»: если первый запрос дошёл, а ответ потерялся, повтор
# с тем же request_id получает тот же ответ, а не «уже отмечен» / вторую продажу. Отметки — в памяти
# процесса (10 минут, сервер один), продажи — ещё и в БД (Payment.external_id), см. роутер.
_replay: dict[str, tuple[float, dict]] = {}
REPLAY_TTL = 600


def replay_get(staff_id: int, request_id: str | None) -> dict | None:
    if not request_id:
        return None
    now = time.monotonic()
    for k in [k for k, (exp, _) in _replay.items() if exp < now]:
        del _replay[k]
    hit = _replay.get(f"{staff_id}:{request_id}")
    return hit[1] if hit else None


def replay_put(staff_id: int, request_id: str | None, result: dict) -> None:
    if request_id:
        _replay[f"{staff_id}:{request_id}"] = (time.monotonic() + REPLAY_TTL, result)


def profile_brief(p: Profile, phone: str | None = None) -> dict:
    return {"id": p.id, "name": p.name, "avatar_url": p.avatar_url, "is_child": p.is_child, "phone": phone,
            "birth_date": p.birth_date.isoformat() if p.birth_date else None}


def main_membership(mems: list[Membership], today: date) -> Membership | None:
    """Действующий с ближайшим окончанием, иначе последний."""
    live = [m for m in mems if effective_status(m, today) == "active"]
    if live:
        return min(live, key=lambda m: (m.ends_on or date.max, m.id))
    return mems[0] if mems else None


def method_group(method: str) -> str:
    return CASH_GROUPS.get(method, "online")


def cash_summary(payments: list[Payment]) -> dict:
    by = {"cash": 0, "kaspi_transfer": 0, "kaspi_qr": 0, "online": 0}
    for p in payments:
        by[method_group(p.method)] += p.amount
    return {"total": sum(by.values()), "count": len(payments), "by_method": by}


def class_state(slot, d: date, now: datetime) -> str:
    start, end = slot_start(slot, d), slot_end(slot, d)
    if now < start:
        return "upcoming"
    if now <= end:
        return "live"
    return "past"


async def staff_classes(session: AsyncSession, staff: Staff, d: date, now: datetime) -> list[dict]:
    """Занятия дня: тренер видит только те, что ведёт сам (с учётом замены тренера на дату)."""
    items = []
    for slot, day, cancelled in await slots_for_range(session, d, d):
        if staff.role == "trainer" and (not staff.trainer_id or slot.trainer_id != staff.trainer_id):
            continue
        sec = slot.section
        items.append({
            "slot_id": slot.id, "date": day.isoformat(),
            "start_time": slot.start_time.strftime("%H:%M"), "end_time": slot.end_time.strftime("%H:%M"),
            "section": {"id": sec.id, "name": sec.name, "color": sec.color, "is_kids": sec.is_kids},
            "trainer": slot.trainer.name if slot.trainer else None, "room": slot.room_name,
            "cancelled": cancelled, "state": "cancelled" if cancelled else class_state(slot, day, now),
            "requires_booking": sec.requires_booking,
        })
    return items


def focus_slot(items: list[dict]) -> int | None:
    """Текущее занятие, иначе ближайшее будущее, иначе последнее прошедшее."""
    live = [i for i in items if i["state"] == "live"]
    if live:
        return live[0]["slot_id"]
    up = [i for i in items if i["state"] == "upcoming"]
    if up:
        return up[0]["slot_id"]
    past = [i for i in items if i["state"] == "past"]
    return past[-1]["slot_id"] if past else None


async def roster(session: AsyncSession, slot, d: date) -> list[dict]:
    """Кто записан (бронь) или может прийти (действующий абонемент на секцию), кто уже пришёл."""
    section_id = slot.section_id
    booked = {b.profile_id: b.status for b in (await session.execute(select(Booking).where(
        Booking.slot_id == slot.id, Booking.date == d, Booking.status.in_(("booked", "waitlist"))))).scalars()}
    came = {a.profile_id: a for a in (await session.execute(select(Attendance).where(
        Attendance.section_id == section_id, Attendance.date == d))).scalars()}
    mems = (await session.execute(select(Membership).where(
        Membership.section_ids.any(section_id), Membership.status != "closed"))).scalars().all()
    by_profile: dict[int, list[Membership]] = {}
    for m in mems:
        by_profile.setdefault(m.profile_id, []).append(m)
    for v in by_profile.values():
        v.sort(key=lambda m: m.id, reverse=True)
    live_holders = {pid for pid, ms in by_profile.items() if any(effective_status(m, d) == "active" for m in ms)}
    ids = set(booked) | set(came) | live_holders
    profiles = {p.id: p for p in (await session.execute(select(Profile).where(
        Profile.id.in_(ids or {0}), Profile.deleted_at.is_(None)))).scalars()}
    out = []
    for pid, p in profiles.items():
        m = main_membership(by_profile.get(pid, []), d)
        a = came.get(pid)
        out.append({
            "profile": profile_brief(p), "booked": booked.get(pid) == "booked", "waitlist": booked.get(pid) == "waitlist",
            "came": a is not None, "attendance_id": a.id if a else None,
            "checked_at": to_local(a.checked_at).strftime("%H:%M") if a else None,
            "membership": None if m is None else {
                "name": m.name, "status": effective_status(m, d), "visits_left": m.visits_left,
                "ends_on": m.ends_on.isoformat() if m.ends_on else None},
        })
    # пришедшие внизу, остальные — по имени: тренер отмечает сверху вниз
    out.sort(key=lambda r: (r["came"], (r["profile"]["name"] or "яяя").lower()))
    return out
