from sqlalchemy import select

from app.models import User
from tests.helpers import login, make_plan, make_section


async def test_otp_login_and_me(client):
    r = await client.post("/api/v1/auth/otp/request", json={"phone": "8 (700) 111-22-33"})
    assert r.status_code == 200
    bad = await client.post("/api/v1/auth/otp/verify", json={"phone": "+77001112233", "code": "1234"})
    assert bad.status_code == 400 and bad.json()["error"]["code"] == "otp_invalid"
    ok = await client.post("/api/v1/auth/otp/verify", json={"phone": "+77001112233", "code": "0000"})
    body = ok.json()
    assert ok.status_code == 200 and body["is_new"] and body["user"]["phone"] == "+77001112233"
    h = {"Authorization": "Bearer " + body["access_token"]}
    me = (await client.get("/api/v1/me", headers=h)).json()
    assert len(me["profiles"]) == 1 and not me["profiles"][0]["is_child"]
    r = await client.post("/api/v1/auth/refresh", json={"refresh_token": body["refresh_token"]})
    assert r.status_code == 200 and "access_token" in r.json()
    # access-токен нельзя использовать как refresh
    r = await client.post("/api/v1/auth/refresh", json={"refresh_token": body["access_token"]})
    assert r.status_code == 401


async def test_requires_auth_and_bad_phone(client):
    assert (await client.get("/api/v1/me")).status_code == 401
    r = await client.post("/api/v1/auth/otp/request", json={"phone": "123"})
    assert r.status_code == 422 and r.json()["error"]["code"] == "phone_invalid"


async def test_logout_invalidates_tokens(client):
    h = await login(client)
    assert (await client.post("/api/v1/auth/logout", headers=h)).status_code == 200
    assert (await client.get("/api/v1/me", headers=h)).status_code == 401


async def test_purchase_mock_creates_membership(client, db):
    box = await make_section(db)
    plan = await make_plan(db, [box])
    await db.commit()
    h = await login(client)
    r = await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)
    assert r.status_code == 201, r.text
    body = r.json()
    assert body["payment"]["status"] == "paid" and body["payment"]["amount"] == 20000
    m = body["membership"]
    assert m["visits_left"] == 12 and m["status"] == "active" and m["days_left"] == 30
    items = (await client.get("/api/v1/memberships", headers=h)).json()["items"]
    assert len(items) == 1


async def test_purchase_kaspi_is_stub(client, db):
    box = await make_section(db)
    plan = await make_plan(db, [box])
    await db.commit()
    h = await login(client)
    r = await client.post("/api/v1/payments", json={"plan_id": plan.id, "provider": "kaspi"}, headers=h)
    assert r.status_code == 501 and r.json()["error"]["code"] == "provider_unavailable"
    assert (await client.get("/api/v1/memberships", headers=h)).json()["items"] == []


async def test_cannot_buy_for_foreign_profile(client, db):
    box = await make_section(db)
    plan = await make_plan(db, [box])
    await db.commit()
    h1 = await login(client, "+77001110001")
    h2 = await login(client, "+77001110002")
    pid = (await client.get("/api/v1/me", headers=h1)).json()["profiles"][0]["id"]
    r = await client.post("/api/v1/payments", json={"plan_id": plan.id, "profile_id": pid}, headers=h2)
    assert r.status_code == 404


async def test_referral_discount_and_reward(client, db):
    box = await make_section(db)
    plan = await make_plan(db, [box])
    await db.commit()
    h1 = await login(client, "+77001110001")
    await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h1)
    code = (await client.get("/api/v1/referral", headers=h1)).json()["code"]
    await client.post("/api/v1/auth/otp/request", json={"phone": "+77001110002"})
    r = await client.post("/api/v1/auth/otp/verify",
                          json={"phone": "+77001110002", "code": "0000", "referral_code": code})
    h2 = {"Authorization": "Bearer " + r.json()["access_token"]}
    buy = (await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h2)).json()
    assert buy["payment"]["amount"] == 18000  # скидка 10%
    ms = (await client.get("/api/v1/memberships", headers=h1)).json()["items"]
    assert ms[0]["visits_left"] == 14  # +2 пригласившему
    ach = (await client.get("/api/v1/achievements", headers=h1)).json()["items"]
    assert any(a["code"] == "brought_friend" and a["earned"] for a in ach)


async def test_freezes_removed_from_api(client, db):
    """s9: заморозок нет ни в тарифах, ни в абонементах, ни в стрике/конфиге; эндпоинтов тоже нет."""
    box = await make_section(db)
    plan = await make_plan(db, [box])
    await db.commit()
    h = await login(client)
    p = (await client.get("/api/v1/plans", headers=h)).json()["items"][0]
    assert not any("freeze" in k for k in p)
    m = (await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)).json()["membership"]
    assert not any("freeze" in k or "frozen" in k for k in m)
    r = await client.post(f"/api/v1/memberships/{m['id']}/freeze-requests", json={"days": 7}, headers=h)
    assert r.status_code in (404, 405)
    streak = (await client.get("/api/v1/streak", headers=h)).json()
    assert not any("freeze" in k for k in streak)
    cfg = (await client.get("/api/v1/config")).json()
    assert "streak_freezes_per_month" not in cfg


async def test_delete_account(client, db):
    h = await login(client)
    assert (await client.delete("/api/v1/me", headers=h)).status_code == 200
    assert (await client.get("/api/v1/me", headers=h)).status_code == 401
    user = (await db.execute(select(User))).scalar_one()
    assert user.deleted_at is not None and user.phone.startswith("deleted")
