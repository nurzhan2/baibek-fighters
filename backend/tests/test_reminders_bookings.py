from datetime import datetime, timedelta

from sqlalchemy import select

from app.models import AppSetting, Attendance, Booking, Notification
from app.services.memberships import create_membership
from app.services.reminders import run_reminders
from app.timeutil import TZ, local_now, local_today
from tests.helpers import login, make_plan, make_section, make_slot, make_user


async def _kinds(db):
    return sorted(n.kind for n in (await db.execute(select(Notification))).scalars())


async def test_low_visits_ending_expired_reminders_and_dedupe(db):
    box = await make_section(db)
    plan = await make_plan(db, [box])
    _, p1 = await make_user(db, "+77000000001")
    _, p2 = await make_user(db, "+77000000002")
    _, p3 = await make_user(db, "+77000000003")
    low = await create_membership(db, p1, plan)
    low.visits_left = 2
    ending = await create_membership(db, p2, plan)
    ending.ends_on = local_today() + timedelta(days=3)
    old = await create_membership(db, p3, plan)
    old.ends_on = local_today() - timedelta(days=1)
    await db.commit()

    counts = await run_reminders(db)
    await db.commit()
    assert counts["low_visits"] == 1 and counts["ending"] == 1 and counts["expired"] == 1
    assert await _kinds(db) == ["ending", "expired", "low_visits"]
    # повторный запуск не плодит дубли
    again = await run_reminders(db)
    await db.commit()
    assert sum(again.values()) == 0 and len(await _kinds(db)) == 3
    await db.refresh(old)
    assert old.status == "expired"


async def test_thresholds_come_from_settings(db):
    box = await make_section(db)
    plan = await make_plan(db, [box])
    _, p = await make_user(db)
    m = await create_membership(db, p, plan)
    m.visits_left = 4
    db.add(AppSetting(key="remind_low_visits", value=5))
    await db.commit()
    assert (await run_reminders(db))["low_visits"] == 1


async def test_inactive_reminder(db):
    box = await make_section(db)
    plan = await make_plan(db, [box])
    _, p = await make_user(db)
    await create_membership(db, p, plan)
    db.add(Attendance(profile_id=p.id, section_id=box.id, date=local_today() - timedelta(days=9)))
    await db.commit()
    assert (await run_reminders(db))["inactive"] == 1
    assert "inactive" in await _kinds(db)


async def test_class_reminder_two_hours_before(db):
    box = await make_section(db, requires_booking=True)
    plan = await make_plan(db, [box])
    _, p = await make_user(db)
    await create_membership(db, p, plan)
    today = local_today()
    slot = await make_slot(db, box, today.weekday(), "18:00", "19:00")
    db.add(Booking(slot_id=slot.id, profile_id=p.id, date=today, status="booked"))
    await db.commit()
    at = datetime.combine(today, datetime.min.time(), tzinfo=TZ).replace(hour=16, minute=30)
    assert (await run_reminders(db, now=at))["class"] == 1
    early = at.replace(hour=10)
    await db.rollback()
    assert (await run_reminders(db, now=early))["class"] == 0


async def test_push_is_skipped_without_fcm_key(db):
    from app.services.notifications import notify, push_configured
    _, p = await make_user(db)
    assert not push_configured()
    n = await notify(db, p.user_id, "news", "Привет", "тест")
    assert n is not None and n.push_sent is False


# ---------- записи и лист ожидания ----------
async def _booking_world(client, db, capacity=1):
    box = await make_section(db, requires_booking=True, capacity=capacity)
    plan = await make_plan(db, [box])
    when = local_today() + timedelta(days=2)
    slot = await make_slot(db, box, when.weekday(), "12:00", "13:00")
    await db.commit()
    heads = []
    for i in range(3):
        h = await login(client, f"+7700000010{i}")
        await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)
        heads.append(h)
    return slot, when, heads


async def test_booking_waitlist_and_promotion(client, db):
    slot, when, (h1, h2, h3) = await _booking_world(client, db)
    body = {"slot_id": slot.id, "date": when.isoformat()}
    b1 = (await client.post("/api/v1/bookings", json=body, headers=h1)).json()
    b2 = (await client.post("/api/v1/bookings", json=body, headers=h2)).json()
    assert b1["status"] == "booked" and b2["status"] == "waitlist" and b2["waitlist_position"] == 1
    dup = await client.post("/api/v1/bookings", json=body, headers=h1)
    assert dup.status_code == 409
    sched = (await client.get(f"/api/v1/schedule?from={when}&to={when}", headers=h1)).json()["items"]
    item = next(i for i in sched if i["slot_id"] == slot.id)
    assert item["booked"] == 1 and item["capacity"] == 1 and item["my_booking"]["status"] == "booked"

    assert (await client.delete(f"/api/v1/bookings/{b1['id']}", headers=h1)).status_code == 200
    mine = (await client.get("/api/v1/bookings", headers=h2)).json()["items"]
    assert mine[0]["status"] == "booked"  # лист ожидания сдвинулся
    notes = (await client.get("/api/v1/notifications", headers=h2)).json()
    assert any(n["kind"] == "waitlist" for n in notes["items"]) and notes["unread"] >= 1


async def test_late_cancel_blocked(client, db):
    slot, when, (h1, *_) = await _booking_world(client, db, capacity=5)
    db.add(AppSetting(key="booking_cancel_hours", value=24 * 10))
    await db.commit()
    b = (await client.post("/api/v1/bookings", json={"slot_id": slot.id, "date": when.isoformat()}, headers=h1)).json()
    r = await client.delete(f"/api/v1/bookings/{b['id']}", headers=h1)
    assert r.status_code == 409 and r.json()["error"]["code"] == "too_late_to_cancel"


async def test_booking_requires_membership_and_flag(client, db):
    box = await make_section(db, requires_booking=True)
    free = await make_section(db, "Свободная", requires_booking=False)
    when = local_today() + timedelta(days=2)
    s1 = await make_slot(db, box, when.weekday(), "12:00", "13:00")
    s2 = await make_slot(db, free, when.weekday(), "14:00", "15:00")
    await db.commit()
    h = await login(client)
    r = await client.post("/api/v1/bookings", json={"slot_id": s1.id, "date": when.isoformat()}, headers=h)
    assert r.status_code == 403 and r.json()["error"]["code"] == "no_membership"
    r = await client.post("/api/v1/bookings", json={"slot_id": s2.id, "date": when.isoformat()}, headers=h)
    assert r.status_code == 400 and r.json()["error"]["code"] == "booking_not_required"


async def test_notifications_read_and_device(client, db):
    _, p = await make_user(db, "+77001112233")
    from app.services.notifications import notify
    await notify(db, p.user_id, "news", "A", "b")
    await db.commit()
    h = await login(client)
    feed = (await client.get("/api/v1/notifications", headers=h)).json()
    assert feed["unread"] == 1
    nid = feed["items"][0]["id"]
    assert (await client.post(f"/api/v1/notifications/{nid}/read", headers=h)).json()["read"] is True
    r = await client.post("/api/v1/devices", json={"token": "x" * 40, "platform": "android"}, headers=h)
    assert r.status_code == 201
    r = await client.post("/api/v1/devices", json={"token": "x" * 40, "platform": "android"}, headers=h)
    assert r.status_code == 201  # повтор безопасен
