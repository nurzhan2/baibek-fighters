"""Регрессии этапа s8 (аудит): каждый тест закрывает найденный баг, см. docs/BUGS.md."""
from datetime import timedelta

import httpx
import pytest
from sqlalchemy import select

from app.models import Booking, Notification, Plan, Referral, ScheduleSlot, Section
from app.timeutil import local_today
from tests.helpers import login, make_plan, make_section, make_slot, make_staff, make_user
from tests.test_admin import admin_login


# ---------- админка: невалидные формы не дают 500 ----------
@pytest.mark.parametrize("path,data", [
    ("/admin/sections/save", {"name": "T", "capacity": "99999999999999"}),
    ("/admin/sections/save", {"name": "T", "id": "999999"}),
    ("/admin/sections/save", {"name": "   "}),
    ("/admin/sections/save", {"name": "T", "capacity": "-5"}),
    ("/admin/plans/save", {"name": "P", "section_ids": "1", "price": "1000", "visits": "abc"}),
    ("/admin/plans/save", {"name": "P", "section_ids": "1", "price": "99999999999999999999"}),
    ("/admin/plans/save", {"name": "P", "section_ids": "1", "price": "1000", "id": "999999"}),
    ("/admin/plans/save", {"name": "P", "section_ids": "999999", "price": "1000"}),
    ("/admin/plans/save", {"name": "P", "section_ids": "1", "price": "1000", "duration_days": "-30"}),
    ("/admin/trainers/save", {"name": "T", "id": "999999"}),
    ("/admin/news/save", {"title": "t", "id": "999999"}),
    ("/admin/news/save", {"title": "t", "link_url": "javascript:alert(1)"}),
    ("/admin/schedule/slot/save", {"section_id": "999999", "weekday": "1", "start_time": "12:00", "end_time": "13:00"}),
    ("/admin/schedule/slot/save", {"section_id": "1", "weekday": "1", "start_time": "xx", "end_time": "13:00"}),
    ("/admin/clients/1/grant", {"visits": "999999999999"}),
    ("/admin/memberships/1/freeze", {"days": "5", "start_date": "9999-12-31"}),
])
async def test_admin_bad_form_is_not_500(client, db, path, data):
    await make_staff(db, "owner", login="owner")
    box = await make_section(db, "Бокс")
    await make_plan(db, [box])
    await make_user(db)
    await db.commit()
    csrf = await admin_login(client, "owner")
    r = await client.post(path, data={**data, "csrf": csrf}, headers={"referer": "http://test/admin/plans"})
    assert r.status_code < 500, r.text[:300]
    assert r.status_code in (303, 200)


async def test_admin_negative_values_rejected(client, db):
    await make_staff(db, "owner", login="owner")
    box = await make_section(db, "Бокс")
    await db.commit()
    csrf = await admin_login(client, "owner")
    await client.post("/admin/sections/save", data={"name": "Минус", "capacity": "-5", "csrf": csrf})
    await client.post("/admin/plans/save", data={"name": "Мин", "section_ids": box.id, "price": "1000",
                                                  "visits": "-3", "csrf": csrf})
    assert (await db.execute(select(Section).where(Section.name == "Минус"))).first() is None
    assert (await db.execute(select(Plan).where(Plan.name == "Мин"))).first() is None


# ---------- рассылка: «секция» без секции не уходит всем ----------
async def test_broadcast_section_without_section_goes_nowhere(client, db):
    await make_staff(db, "admin")
    await make_user(db, "+77000000031")
    await db.commit()
    csrf = await admin_login(client)
    await client.post("/admin/broadcast/send", data={"audience": "section", "title": "Всем?", "body": "x", "csrf": csrf})
    assert (await db.execute(select(Notification))).first() is None
    await client.post("/admin/broadcast/send", data={"audience": "bogus", "title": "Всем?", "body": "x", "csrf": csrf})
    assert (await db.execute(select(Notification))).first() is None


async def test_broadcast_phone_8_format(client, db):
    await make_staff(db, "admin")
    await make_user(db, "+77000000032")
    await db.commit()
    csrf = await admin_login(client)
    await client.post("/admin/broadcast/send", data={"audience": "selected", "phones": "8 700 000 00 32",
                                                      "title": "Привет", "body": "x", "csrf": csrf})
    assert len((await db.execute(select(Notification))).scalars().all()) == 1


# ---------- настройки: диапазоны ----------
async def test_settings_are_clamped(client, db):
    await make_staff(db, "owner", login="owner")
    await db.commit()
    csrf = await admin_login(client, "owner")
    await client.post("/admin/settings/save", data={"referral_friend_discount_percent": "500", "weekly_streak_norm": "-3",
                                                     "csrf": csrf})
    from app.services import app_settings
    from tests.conftest import Session
    async with Session() as s:
        cfg = await app_settings.get_all(s)
    assert cfg["referral_friend_discount_percent"] == 100 and cfg["weekly_streak_norm"] == 1


# ---------- рефералы ----------
async def test_referral_code_not_after_first_purchase_and_not_mutual(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await db.commit()
    h1 = await login(client, "+77001110001")
    h2 = await login(client, "+77001110002")
    c1 = (await client.get("/api/v1/referral", headers=h1)).json()["code"]
    c2 = (await client.get("/api/v1/referral", headers=h2)).json()["code"]
    # второй применяет код первого — можно
    assert (await client.post("/api/v1/referral/apply", json={"code": c1}, headers=h2)).status_code == 200
    # первый применяет код второго — взаимная накрутка, нельзя
    r = await client.post("/api/v1/referral/apply", json={"code": c2}, headers=h1)
    assert r.status_code == 400
    # после покупки код уже не принимается
    h3 = await login(client, "+77001110003")
    await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h3)
    r = await client.post("/api/v1/referral/apply", json={"code": c1}, headers=h3)
    assert r.status_code == 400
    assert len((await db.execute(select(Referral))).scalars().all()) == 1


async def test_discount_above_100_does_not_make_negative_payment(client, db):
    from app.models import User
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await db.commit()
    h = await login(client)
    u = (await db.execute(select(User))).scalars().first()
    u.discount_percent = 250
    await db.commit()
    r = await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)
    assert r.status_code == 201 and r.json()["payment"]["amount"] == 0


# ---------- записи при переносе/удалении занятия и удалении профиля ----------
async def _booked(client, db):
    box = await make_section(db, "Бокс", requires_booking=True)
    plan = await make_plan(db, [box])
    await make_staff(db, "admin")
    target = local_today() + timedelta(days=1)
    slot = await make_slot(db, box, target.weekday(), "18:00", "19:00")
    await db.commit()
    h = await login(client)
    await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)
    r = await client.post("/api/v1/bookings", json={"slot_id": slot.id, "date": target.isoformat()}, headers=h)
    assert r.status_code in (200, 201), r.text
    return h, slot, target


async def test_slot_delete_cancels_bookings_and_notifies(client, db):
    h, slot, target = await _booked(client, db)
    csrf = await admin_login(client)
    await client.post(f"/admin/schedule/slot/{slot.id}/delete", data={"csrf": csrf})
    b = (await db.execute(select(Booking))).scalars().all()
    assert [x.status for x in b] == ["cancelled"]
    assert (await client.get("/api/v1/bookings", headers=h)).json()["items"] == []
    notes = (await client.get("/api/v1/notifications", headers=h)).json()["items"]
    assert any("убрано" in n["title"] for n in notes)


async def test_slot_move_cancels_old_bookings(client, db):
    h, slot, target = await _booked(client, db)
    csrf = await admin_login(client)
    await client.post("/admin/schedule/slot/save", data={
        "id": slot.id, "section_id": slot.section_id, "weekday": (target.weekday() + 1) % 7,
        "start_time": "19:00", "end_time": "20:00", "csrf": csrf})
    assert [x.status for x in (await db.execute(select(Booking))).scalars().all()] == ["cancelled"]


async def test_delete_account_cancels_bookings(client, db):
    h, slot, target = await _booked(client, db)
    assert (await client.delete("/api/v1/me", headers=h)).status_code == 200
    assert [x.status for x in (await db.execute(select(Booking))).scalars().all()] == ["cancelled"]


# ---------- FCM: сбой сети не ломает отметку ----------
async def test_push_network_failure_is_swallowed(db, monkeypatch):
    from app.models import DeviceToken
    from app.services import notifications

    _, p = await make_user(db, "+77000000041")
    db.add(DeviceToken(user_id=p.user_id, token="tok", platform="android"))
    await db.flush()
    monkeypatch.setattr(notifications, "push_configured", lambda: True)
    monkeypatch.setattr(notifications, "_access_token", lambda: ("a", "proj"))

    class Boom(httpx.AsyncClient):
        async def post(self, *a, **k):
            raise httpx.ConnectTimeout("fcm down")

    monkeypatch.setattr(notifications.httpx, "AsyncClient", Boom)
    n = await notifications.notify(db, p.user_id, "x", "t", "b")
    assert n is not None and n.push_sent is False


# ---------- заморозка ----------
async def test_freeze_start_far_future_rejected(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await db.commit()
    h = await login(client)
    m = (await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)).json()["membership"]
    r = await client.post(f"/api/v1/memberships/{m['id']}/freeze-requests",
                         json={"days": 3, "start_date": "9999-12-30"}, headers=h)
    assert r.status_code in (400, 409, 422), r.text


async def test_trainer_does_not_see_payments_on_client_card(client, db):
    from app.models import Trainer
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    tr = Trainer(name="Т")
    db.add(tr)
    await db.flush()
    await make_staff(db, "trainer", login="coach", trainer=tr)
    _, prof = await make_user(db, "+77000000051")
    from app.services.memberships import record_sale
    await record_sale(db, prof, plan, method="cash")
    sl = await make_slot(db, box, 0, trainer=tr)
    from app.models import SectionTrainer
    db.add(SectionTrainer(section_id=box.id, trainer_id=tr.id))
    await db.commit()
    await admin_login(client, "coach")
    r = await client.get(f"/admin/clients/{prof.id}")
    assert r.status_code == 200 and "Оплаты" not in r.text
