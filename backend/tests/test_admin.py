import re
from datetime import timedelta

from sqlalchemy import select

from app.models import (Attendance, AuditLog, Membership, MembershipFreeze, Notification, Payment, ScheduleSlot,
                        SlotCancellation, Trainer, SectionTrainer)
from app.security import make_qr_token
from app.services.memberships import create_membership
from app.timeutil import local_today
from tests.helpers import login, make_plan, make_section, make_slot, make_staff, make_user


async def admin_login(client, login_="admin", password="pass1234") -> str:
    r = await client.post("/admin/login", data={"login": login_, "password": password}, follow_redirects=True)
    assert r.status_code == 200
    m = re.search(r'name="csrf" value="([^"]+)"', r.text)
    assert m, "после входа должна открыться панель"
    return m.group(1)


def hdr(csrf):
    return {"x-csrf-token": csrf, "x-requested-with": "fetch"}


async def test_login_required_and_wrong_password(client, db):
    await make_staff(db, "admin")
    await db.commit()
    r = await client.get("/admin/clients", follow_redirects=False)
    assert r.status_code == 303 and r.headers["location"] == "/admin/login"
    r = await client.post("/admin/login", data={"login": "admin", "password": "wrong"})
    assert "Неверный логин" in r.text
    r = await client.get("/admin/clients", follow_redirects=False)
    assert r.status_code == 303


async def test_csrf_enforced_on_post(client, db):
    await make_staff(db, "admin")
    await db.commit()
    await admin_login(client)
    r = await client.post("/admin/scanner/scan", json={"token": "x"}, headers={"x-requested-with": "fetch"})
    assert r.status_code == 403 and r.json()["error"]["code"] == "csrf"
    r = await client.post("/admin/sections/save", data={"name": "Тест"})
    assert r.status_code == 403


async def test_role_permissions(client, db):
    await make_staff(db, "owner")
    await make_staff(db, "admin")
    t = Trainer(name="Тренер Т")
    db.add(t)
    await db.flush()
    await make_staff(db, "trainer", trainer=t)
    await db.commit()

    allowed = {
        "owner": {"/admin/", "/admin/plans", "/admin/settings", "/admin/staff", "/admin/payments", "/admin/audit",
                  "/admin/scanner", "/admin/clients", "/admin/schedule", "/admin/sections", "/admin/news"},
        "admin": {"/admin/", "/admin/scanner", "/admin/clients", "/admin/schedule", "/admin/sections",
                  "/admin/news", "/admin/requests"},
        "trainer": {"/admin/", "/admin/clients", "/admin/schedule", "/admin/journal"},
    }
    forbidden = {
        "admin": {"/admin/plans", "/admin/settings", "/admin/staff", "/admin/payments", "/admin/audit"},
        "trainer": {"/admin/scanner", "/admin/plans", "/admin/settings", "/admin/staff", "/admin/payments",
                    "/admin/audit", "/admin/news", "/admin/sections", "/admin/broadcast", "/admin/requests"},
    }
    for role in ("owner", "admin", "trainer"):
        await client.post("/admin/logout", data={})  # сессия очищается даже без csrf? — нет, сбросим куки
        client.cookies.clear()
        await admin_login(client, role)
        for path in allowed[role]:
            assert (await client.get(path)).status_code == 200, (role, path)
        for path in forbidden.get(role, ()):
            assert (await client.get(path)).status_code == 403, (role, path)


async def test_trainer_cannot_write_and_sees_only_own_clients(client, db):
    box = await make_section(db, "Бокс")
    mma = await make_section(db, "ММА")
    t = Trainer(name="Боксёр")
    db.add(t)
    await db.flush()
    db.add(SectionTrainer(section_id=box.id, trainer_id=t.id))
    await make_staff(db, "trainer", trainer=t)
    plan_box = await make_plan(db, [box])
    plan_mma = await make_plan(db, [mma])
    _, p_box = await make_user(db, "+77000000011", "Боксёр Клиент")
    _, p_mma = await make_user(db, "+77000000012", "Ммашник Клиент")
    await create_membership(db, p_box, plan_box)
    await create_membership(db, p_mma, plan_mma)
    await db.commit()

    csrf = await admin_login(client, "trainer")
    page = (await client.get("/admin/clients")).text
    assert "Боксёр Клиент" in page and "Ммашник Клиент" not in page
    assert (await client.get(f"/admin/clients/{p_box.id}")).status_code == 200
    assert (await client.get(f"/admin/clients/{p_mma.id}")).status_code == 403
    # тренер не может продавать абонементы и редактировать расписание
    r = await client.post(f"/admin/clients/{p_box.id}/sell", data={"plan_id": plan_box.id, "csrf": csrf})
    assert r.status_code == 403
    r = await client.post("/admin/schedule/slot/save", data={
        "section_id": box.id, "weekday": 1, "start_time": "10:00", "end_time": "11:00", "csrf": csrf})
    assert r.status_code == 403
    # но может оставить заметку
    r = await client.post(f"/admin/clients/{p_box.id}/note", data={"text": "Травма колена", "csrf": csrf},
                          follow_redirects=True)
    assert "Травма колена" in r.text


async def test_scanner_end_to_end_with_api_token(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await make_staff(db, "admin")
    await db.commit()
    h = await login(client)  # клиент приложения
    await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)
    qr = (await client.get("/api/v1/me/qr", headers=h)).json()

    # у клиента-API нет cookie админки → отдельная сессия: используем тот же httpx-клиент после входа
    csrf = await admin_login(client)
    r = await client.post("/admin/scanner/scan", json={"token": qr["token"]}, headers=hdr(csrf))
    body = r.json()
    assert body["ok"] and body["membership"]["visits_left"] == 11
    again = (await client.post("/admin/scanner/scan", json={"token": qr["token"]}, headers=hdr(csrf))).json()
    assert again["code"] == "already_checked_in"
    bad = (await client.post("/admin/scanner/scan", json={"token": qr["token"][:-3] + "abc"}, headers=hdr(csrf))).json()
    assert bad["code"] == "qr_invalid"
    feed = (await client.get("/admin/scanner/today", headers=hdr(csrf))).json()["items"]
    assert len(feed) == 1 and feed[0]["section"] == "Бокс"
    found = (await client.get("/admin/scanner/search?q=7001112233", headers=hdr(csrf))).json()["items"]
    assert len(found) == 1


async def test_sell_freeze_grant_and_audit(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    staff = await make_staff(db, "admin")
    _, p = await make_user(db)
    await db.commit()
    csrf = await admin_login(client)

    await client.post(f"/admin/clients/{p.id}/sell", data={"plan_id": plan.id, "method": "cash", "csrf": csrf})
    m = (await db.execute(select(Membership))).scalar_one()
    pay = (await db.execute(select(Payment))).scalar_one()
    assert pay.method == "cash" and pay.amount == 20000 and pay.staff_id == staff.id and m.visits_left == 12

    await client.post(f"/admin/clients/{p.id}/grant", data={"membership_id": m.id, "visits": 3, "csrf": csrf})
    await db.refresh(m)
    assert m.visits_left == 15

    ends = m.ends_on
    await client.post(f"/admin/memberships/{m.id}/freeze", data={"days": 7, "csrf": csrf})
    await db.refresh(m)
    assert m.ends_on == ends + timedelta(days=7)  # заморозка сдвигает дату окончания
    r = await client.post(f"/admin/clients/{p.id}/checkin", data={"csrf": csrf}, follow_redirects=True)
    assert "заморожен" in r.text
    await client.post(f"/admin/memberships/{m.id}/unfreeze", data={"csrf": csrf})
    await db.refresh(m)
    assert m.ends_on == ends  # неиспользованные дни возвращены

    actions = {a.action for a in (await db.execute(select(AuditLog))).scalars()}
    assert {"sale", "grant_visits", "freeze", "unfreeze"} <= actions


async def test_freeze_request_approval_notifies_client(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await make_staff(db, "admin")
    await db.commit()
    h = await login(client)
    mem = (await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)).json()["membership"]
    await client.post(f"/api/v1/memberships/{mem['id']}/freeze-requests", json={"days": 5}, headers=h)
    csrf = await admin_login(client)
    fid = (await db.execute(select(MembershipFreeze.id))).scalar_one()
    await client.post(f"/admin/freezes/{fid}/approve", data={"csrf": csrf})
    db.expire_all()
    f = await db.get(MembershipFreeze, fid)
    assert f.status == "approved"
    notes = (await client.get("/api/v1/notifications", headers=h)).json()["items"]
    assert any(n["kind"] == "freeze" for n in notes)


async def test_schedule_cancel_notifies_section_clients(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await make_staff(db, "admin")
    slot = await make_slot(db, box, local_today().weekday())
    await db.commit()
    h = await login(client)
    await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)
    csrf = await admin_login(client)
    await client.post(f"/admin/schedule/slot/{slot.id}/cancel",
                      data={"day": local_today().isoformat(), "reason": "Ремонт", "csrf": csrf})
    assert (await db.execute(select(SlotCancellation))).scalar_one().reason == "Ремонт"
    notes = (await client.get("/api/v1/notifications", headers=h)).json()["items"]
    assert any(n["kind"] == "cancellation" and "Ремонт" in n["body"] for n in notes)
    sched = (await client.get(f"/api/v1/schedule?from={local_today()}&to={local_today()}", headers=h)).json()["items"]
    assert sched[0]["cancelled"] is True


async def test_slot_move_keeps_history_and_notifies(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await make_staff(db, "admin")
    slot = await make_slot(db, box, 0, "18:00", "19:00")
    await db.commit()
    h = await login(client)
    await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)
    csrf = await admin_login(client)
    await client.post("/admin/schedule/slot/save", data={
        "id": slot.id, "section_id": box.id, "weekday": 1, "start_time": "19:00", "end_time": "20:00", "csrf": csrf})
    slots = (await db.execute(select(ScheduleSlot).order_by(ScheduleSlot.id))).scalars().all()
    assert len(slots) == 2 and slots[0].valid_to is not None and slots[1].weekday == 1 and slots[1].valid_to is None
    notes = (await client.get("/api/v1/notifications", headers=h)).json()["items"]
    assert any(n["kind"] == "schedule" for n in notes)


async def test_broadcast_to_section(client, db):
    box = await make_section(db, "Бокс")
    mma = await make_section(db, "ММА")
    pb, pm = await make_plan(db, [box]), await make_plan(db, [mma])
    await make_staff(db, "admin")
    _, a = await make_user(db, "+77000000021")
    _, b = await make_user(db, "+77000000022")
    await create_membership(db, a, pb)
    await create_membership(db, b, pm)
    await db.commit()
    csrf = await admin_login(client)
    await client.post("/admin/broadcast/send", data={"audience": "section", "section_id": box.id,
                                                      "title": "Сбор", "body": "В субботу", "csrf": csrf})
    notes = (await db.execute(select(Notification))).scalars().all()
    assert len(notes) == 1 and notes[0].user_id == a.user_id


async def test_owner_creates_staff_and_dashboard_hides_money_for_admin(client, db):
    await make_staff(db, "owner")
    await make_staff(db, "admin")
    await db.commit()
    csrf = await admin_login(client, "owner")
    await client.post("/admin/staff/save", data={"login": "newbie", "name": "Новый", "role": "admin",
                                                 "password": "secret123", "active": "on", "csrf": csrf})
    client.cookies.clear()
    await admin_login(client, "newbie", "secret123")  # новый сотрудник может войти
    page = (await client.get("/admin/")).text
    assert "Выручка" not in page  # админ не видит финансы
    client.cookies.clear()
    await admin_login(client, "owner")
    assert "Выручка" in (await client.get("/admin/")).text


async def test_manual_attendance_delete_refunds_visit(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await make_staff(db, "admin")
    _, p = await make_user(db)
    m = await create_membership(db, p, plan)
    mid = m.id
    await db.commit()
    csrf = await admin_login(client)
    await client.post("/admin/scanner/manual", json={"profile_id": p.id}, headers=hdr(csrf))
    await db.refresh(m)
    assert m.visits_left == 11
    aid = (await db.execute(select(Attendance.id))).scalar_one()
    await client.post(f"/admin/journal/{aid}/delete", data={"csrf": csrf})
    db.expire_all()
    assert (await db.get(Membership, mid)).visits_left == 12
