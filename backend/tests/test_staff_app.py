"""Приложение Baibek Staff (s10): вход, права ролей, двойной скан, продажа, клиенты, группа на занятие, журнал."""
from sqlalchemy import func, select

from app.models import AuditLog, Membership, Notification, Payment, SectionTrainer, Trainer
from app.security import make_qr_token
from app.services.memberships import create_membership
from app.timeutil import local_today
from tests.helpers import login, make_plan, make_section, make_slot, make_staff, make_user

API = "/api/v1/staff"


async def _staff_login(client, ident: str, password: str = "pass1234") -> dict:
    r = await client.post(f"{API}/auth/login", json={"login": ident, "password": password})
    assert r.status_code == 200, r.text
    return {"Authorization": "Bearer " + r.json()["access_token"]}


async def _gym(db):
    """Две секции, тренер ведёт только бокс; у клиента абонемент на бокс."""
    box = await make_section(db, "Бокс")
    mma = await make_section(db, "ММА")
    coach = Trainer(name="Тренер Бокса")
    db.add(coach)
    await db.flush()
    db.add(SectionTrainer(section_id=box.id, trainer_id=coach.id))
    plan = await make_plan(db, [box], price=20000, visits=12)
    user, profile = await make_user(db, name="Демо-клиент 1")
    m = await create_membership(db, profile, plan)
    admin = await make_staff(db, "admin")
    admin.phone = "+77010000001"
    trainer = await make_staff(db, "trainer", trainer=coach)
    await db.commit()
    return box, mma, coach, plan, user, profile, m, admin, trainer


# ---------- вход ----------
async def test_login_by_phone_or_login_and_tokens_are_separate(client, db):
    await _gym(db)
    h = await _staff_login(client, "8 701 000 00 01")  # телефон в любом формате
    me = (await client.get(f"{API}/me", headers=h)).json()
    assert me["role"] == "admin" and "sell" in me["permissions"]
    assert (await client.post(f"{API}/auth/login", json={"login": "admin", "password": "bad"})).status_code == 401
    # клиентский токен не открывает staff-API, а staff-токен — клиентский
    ch = await login(client, "+77005550000")
    assert (await client.get(f"{API}/me", headers=ch)).status_code == 401
    assert (await client.get("/api/v1/me", headers=h)).status_code == 401


async def test_logout_and_deactivation_revoke_tokens(client, db):
    *_, admin, trainer = await _gym(db)
    h = await _staff_login(client, "admin")
    r = await client.post(f"{API}/auth/login", json={"login": "trainer", "password": "pass1234"})
    th = {"Authorization": "Bearer " + r.json()["access_token"]}
    refresh = r.json()["refresh_token"]
    assert (await client.post(f"{API}/auth/logout", headers=h)).status_code == 200
    assert (await client.get(f"{API}/me", headers=h)).status_code == 401
    trainer.active = False
    db.add(trainer)
    await db.commit()
    assert (await client.get(f"{API}/me", headers=th)).status_code == 401
    assert (await client.post(f"{API}/auth/refresh", json={"refresh_token": refresh})).status_code == 401


# ---------- права ----------
async def test_trainer_sees_no_money_and_cannot_sell(client, db):
    box, mma, coach, plan, user, profile, m, admin, trainer = await _gym(db)
    th = await _staff_login(client, "trainer")
    assert (await client.get(f"{API}/plans", headers=th)).status_code == 403
    sale = {"profile_id": profile.id, "plan_id": plan.id, "method": "cash", "request_id": "req-00000001"}
    assert (await client.post(f"{API}/sales", headers=th, json=sale)).status_code == 403
    assert (await client.post(f"{API}/clients", headers=th, json={"phone": "+77001234567", "name": "X"})).status_code == 403
    today = (await client.get(f"{API}/today", headers=th)).json()
    assert today["cash"] is None and today["sales"] is None
    card = (await client.get(f"{API}/clients/{profile.id}", headers=th)).json()
    assert card["payments"] is None and card["memberships"][0]["visits_left"] == 12
    assert "money" not in (await client.get(f"{API}/me", headers=th)).json()["permissions"]


async def test_trainer_only_own_groups(client, db):
    box, mma, coach, plan, user, profile, m, admin, trainer = await _gym(db)
    other_plan = await make_plan(db, [mma])
    _, stranger = await make_user(db, phone="+77002223344", name="Чужой")
    await create_membership(db, stranger, other_plan)
    mine = await make_slot(db, box, local_today().weekday(), "00:00", "23:59", trainer=coach)
    theirs = await make_slot(db, mma, local_today().weekday(), "00:00", "23:59")
    await db.commit()
    th = await _staff_login(client, "trainer")
    # чужой клиент: ни карточки, ни в поиске, ни отметки
    assert (await client.get(f"{API}/clients/{stranger.id}", headers=th)).status_code == 403
    found = (await client.get(f"{API}/clients", params={"q": "Чуж"}, headers=th)).json()["items"]
    assert found == []
    token, _ = make_qr_token(stranger.id)
    res = (await client.post(f"{API}/scan", headers=th, json={"token": token})).json()
    assert not res["ok"] and res["code"] == "other_section"
    assert (await db.execute(select(Membership.visits_left).where(Membership.profile_id == stranger.id))).scalar_one() == 12
    # группы: только свои занятия
    classes = (await client.get(f"{API}/classes", headers=th)).json()["items"]
    assert [c["slot_id"] for c in classes] == [mine.id]
    assert (await client.get(f"{API}/classes/{theirs.id}", headers=th)).status_code == 403
    # администратор видит всё
    ah = await _staff_login(client, "admin")
    assert len((await client.get(f"{API}/classes", headers=ah)).json()["items"]) == 2


# ---------- сканер ----------
async def test_double_scan_deducts_once_and_replay_returns_same_result(client, db):
    box, mma, coach, plan, user, profile, m, admin, trainer = await _gym(db)
    h = await _staff_login(client, "admin")
    token, _ = make_qr_token(profile.id)
    first = (await client.post(f"{API}/scan", headers=h, json={"token": token, "request_id": "scan-1"})).json()
    assert first["ok"] and first["membership"]["visits_left"] == 11 and first["streak"]["current"] == 1
    assert first["profile"]["name"] == "Демо-клиент 1" and first["section"]["name"] == "Бокс"
    # ответ потерялся — повтор с тем же request_id получает тот же зелёный экран
    again = (await client.post(f"{API}/scan", headers=h, json={"token": token, "request_id": "scan-1"})).json()
    assert again["ok"] and again["replayed"] and again["attendance_id"] == first["attendance_id"]
    # второй скан того же QR (новый request_id) — красный экран, но с фото/именем и остатком
    second = (await client.post(f"{API}/scan", headers=h, json={"token": token, "request_id": "scan-2"})).json()
    assert not second["ok"] and second["code"] in ("already_checked_in", "qr_used")
    assert second["profile"]["id"] == profile.id and second["membership"]["visits_left"] == 11 and "streak" in second
    await db.refresh(m)
    assert m.visits_left == 11
    acts = (await db.execute(select(AuditLog.action).where(AuditLog.source == "staff_app"))).scalars().all()
    assert "checkin" in acts and "checkin_denied" in acts


async def test_scan_rejections_have_reason(client, db):
    box, mma, coach, plan, user, profile, m, admin, trainer = await _gym(db)
    h = await _staff_login(client, "admin")
    assert (await client.post(f"{API}/scan", headers=h, json={"token": "garbage"})).json()["code"] == "qr_invalid"
    m.visits_left = 0
    db.add(m)
    await db.commit()
    token, _ = make_qr_token(profile.id)
    res = (await client.post(f"{API}/scan", headers=h, json={"token": token})).json()
    assert res["code"] == "no_visits" and res["profile"]["id"] == profile.id


async def test_manual_checkin_logs_who(client, db):
    box, mma, coach, plan, user, profile, m, admin, trainer = await _gym(db)
    h = await _staff_login(client, "admin")
    res = (await client.post(f"{API}/checkin", headers=h, json={"profile_id": profile.id})).json()
    assert res["ok"]
    today = (await client.get(f"{API}/today", headers=h)).json()
    assert today["checkins"][0]["method"] == "manual" and today["checkins"][0]["by"] == admin.name
    row = (await db.execute(select(AuditLog).where(AuditLog.action == "checkin_manual"))).scalar_one()
    assert row.staff_id == admin.id and row.source == "staff_app"


# ---------- продажа ----------
async def test_sale_creates_membership_receipt_push_and_is_idempotent(client, db):
    box, mma, coach, plan, user, profile, m, admin, trainer = await _gym(db)
    h = await _staff_login(client, "admin")
    plans = (await client.get(f"{API}/plans", headers=h)).json()["items"]
    assert plans[0]["price"] == 20000 and plans[0]["sections"] == ["Бокс"]
    sale = {"profile_id": profile.id, "plan_id": plan.id, "method": "kaspi_qr", "amount": 18000,
            "comment": "скидка за друга", "request_id": "sale-0000001"}
    r = await client.post(f"{API}/sales", headers=h, json=sale)
    assert r.status_code == 201, r.text
    rec = r.json()
    assert rec["number"].startswith("BF-") and rec["amount"] == 18000 and rec["method"] == "kaspi_qr"
    assert rec["membership"]["visits_left"] == 12 and rec["staff"] == admin.name and rec["comment"] == "скидка за друга"
    # повтор той же продажи (плохой интернет) — тот же чек, без второго платежа
    again = (await client.post(f"{API}/sales", headers=h, json=sale)).json()
    assert again["payment_id"] == rec["payment_id"] and again["replayed"]
    assert (await db.execute(select(func.count()).select_from(Payment))).scalar_one() == 1
    note = (await db.execute(select(Notification).where(Notification.user_id == user.id))).scalars().all()
    assert any(n.kind == "membership" for n in note)
    today = (await client.get(f"{API}/today", headers=h)).json()
    assert today["cash"]["total"] == 18000 and today["cash"]["by_method"]["kaspi_qr"] == 18000
    assert today["sales"][0]["by"] == admin.name
    bad = {**sale, "method": "bitcoin", "request_id": "sale-0000002"}
    assert (await client.post(f"{API}/sales", headers=h, json=bad)).status_code == 422
    assert (await db.execute(select(AuditLog).where(AuditLog.action == "sale"))).scalar_one().source == "staff_app"


async def test_new_client_by_phone_child_and_search(client, db):
    box, mma, coach, plan, user, profile, m, admin, trainer = await _gym(db)
    h = await _staff_login(client, "admin")
    r = await client.post(f"{API}/clients", headers=h, json={"phone": "8 (777) 555-66-77", "name": "Демо-клиент 2"})
    assert r.status_code == 201 and r.json()["created"] and r.json()["phone"] == "+77775556677"
    pid = r.json()["id"]
    # тот же телефон второй раз — существующий клиент, не дубль
    assert (await client.post(f"{API}/clients", headers=h, json={"phone": "+77775556677", "name": "X"})).json()["id"] == pid
    kid = (await client.post(f"{API}/clients/{pid}/children", headers=h, json={"name": "Демо-ребёнок"})).json()
    card = (await client.get(f"{API}/clients/{pid}", headers=h)).json()
    assert card["children"][0]["id"] == kid["id"] and card["payments"] == []
    assert card["children"][0]["membership"] is None
    kcard = (await client.get(f"{API}/clients/{kid['id']}", headers=h)).json()
    assert kcard["parent"]["id"] == pid and kcard["profile"]["phone"] == "+77775556677"
    found = (await client.get(f"{API}/clients", params={"q": "555 66"}, headers=h)).json()["items"]
    assert {i["id"] for i in found} == {pid, kid["id"]}
    assert (await client.post(f"{API}/clients/{pid}/notes", headers=h, json={"text": "Хочет в ММА"})).status_code == 201
    assert (await client.get(f"{API}/clients/{pid}", headers=h)).json()["notes"][0]["by"] == admin.name


# ---------- группа на занятие ----------
async def test_class_roster_and_mark_list(client, db):
    box, mma, coach, plan, user, profile, m, admin, trainer = await _gym(db)
    _, p2 = await make_user(db, phone="+77003334455", name="Демо-клиент 3")
    await create_membership(db, p2, plan)
    slot = await make_slot(db, box, local_today().weekday(), "00:00", "23:59", trainer=coach)
    await db.commit()
    th = await _staff_login(client, "trainer")
    classes = (await client.get(f"{API}/classes", headers=th)).json()
    assert classes["focus_slot_id"] == slot.id and classes["items"][0]["state"] == "live"
    rost = (await client.get(f"{API}/classes/{slot.id}", headers=th)).json()
    assert {i["profile"]["id"] for i in rost["items"]} == {profile.id, p2.id} and rost["came"] == 0
    r = (await client.post(f"{API}/classes/{slot.id}/mark", headers=th,
                           json={"profile_ids": [profile.id, p2.id, profile.id]})).json()
    assert r["marked"] == 2 and all(x["ok"] for x in r["results"])
    rost = (await client.get(f"{API}/classes/{slot.id}", headers=th)).json()
    assert rost["came"] == 2
    # повторная отметка — уже отмечены, без второго списания
    r = (await client.post(f"{API}/classes/{slot.id}/mark", headers=th, json={"profile_ids": [p2.id]})).json()
    assert r["marked"] == 0 and r["results"][0]["code"] == "already_checked_in"
