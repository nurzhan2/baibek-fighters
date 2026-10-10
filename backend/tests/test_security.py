"""Безопасность (этап s4): повтор QR, чужие профили/дети, лимиты OTP и входа в админку, права ролей."""
import time
from datetime import timedelta

import pytest
from sqlalchemy import func, select

from app.config import Settings, settings
from app.models import Attendance, OtpCode
from app.routers.auth import _hash
from app.security import make_qr_token
from app.services import ratelimit
from app.services.attendance import check_in
from app.services.memberships import create_membership
from app.timeutil import now_utc
from tests.helpers import image_bytes, login, make_plan, make_section, make_staff, make_user
from tests.test_admin import admin_login


@pytest.fixture(autouse=True)
def _reset_limits():
    ratelimit.reset()
    yield
    ratelimit.reset()


async def test_qr_replay_cannot_enter_second_section(db):
    """Пересланный скриншот QR: после успешной отметки тот же токен не пускает на другую секцию."""
    box = await make_section(db, "Бокс")
    mma = await make_section(db, "ММА")
    plan = await make_plan(db, [box, mma])
    _, profile = await make_user(db)
    await create_membership(db, profile, plan)
    await db.commit()
    token, _ = make_qr_token(profile.id)
    res = await check_in(db, token=token, section_id=box.id)
    assert res["ok"], res
    replay = await check_in(db, token=token, section_id=mma.id)
    await db.commit()
    assert replay["code"] == "qr_used" and not replay["ok"]
    assert (await db.execute(select(func.count()).select_from(Attendance))).scalar_one() == 1
    # новый токен (приложение обновляет его каждые 30 с) работает
    fresh, _ = make_qr_token(profile.id, now=time.time() + 1)
    assert (await check_in(db, token=fresh, section_id=mma.id))["ok"]


async def test_choose_section_does_not_burn_token(db):
    box = await make_section(db, "Бокс")
    mma = await make_section(db, "ММА")
    plan = await make_plan(db, [box, mma])
    _, profile = await make_user(db)
    await create_membership(db, profile, plan)
    await db.commit()
    token, _ = make_qr_token(profile.id)
    assert (await check_in(db, token=token))["code"] == "choose_section"
    res = await check_in(db, token=token, section_id=box.id)
    assert res["ok"], res


async def test_cannot_touch_foreign_profiles_and_children(client, db):
    """Клиент B не видит и не меняет ребёнка клиента A: везде 404."""
    box = await make_section(db)
    plan = await make_plan(db, [box])
    await db.commit()
    ha = await login(client, "+77001110001")
    hb = await login(client, "+77001110002")
    kid = (await client.post("/api/v1/profiles", json={"name": "Ребёнок", "birth_date": "2016-05-01"}, headers=ha)).json()
    kid_id = kid["id"]
    pay = await client.post("/api/v1/payments", json={"plan_id": plan.id, "profile_id": kid_id}, headers=ha)
    assert pay.status_code in (200, 201), pay.text

    for method, url, body in [
        ("get", f"/api/v1/me/qr?profile_id={kid_id}", None),
        ("get", f"/api/v1/memberships?profile_id={kid_id}", None),
        ("get", f"/api/v1/streak?profile_id={kid_id}", None),
        ("get", f"/api/v1/attendances?profile_id={kid_id}", None),
        ("get", f"/api/v1/progress/weight?profile_id={kid_id}", None),
        ("patch", f"/api/v1/profiles/{kid_id}", {"name": "Взлом"}),
        ("delete", f"/api/v1/profiles/{kid_id}", None),
        ("post", "/api/v1/payments", {"plan_id": plan.id, "profile_id": kid_id}),
        ("post", "/api/v1/progress/weight", {"weight_kg": 50, "profile_id": kid_id}),
    ]:
        kw = {"json": body} if body is not None else {}
        r = await getattr(client, method)(url, headers=hb, **kw)
        assert r.status_code == 404, (method, url, r.status_code, r.text)
    kids = (await client.get("/api/v1/profiles", headers=ha)).json()
    assert any(k["id"] == kid_id and k["name"] == "Ребёнок" for k in kids)


async def test_foreign_membership_not_accessible(client, db):
    box = await make_section(db)
    plan = await make_plan(db, [box])
    _, profile = await make_user(db, "+77001110001")
    m = await create_membership(db, profile, plan)
    await db.commit()
    hb = await login(client, "+77001110002")
    r = await client.get(f"/api/v1/memberships/{m.id}", headers=hb)
    assert r.status_code == 404, r.text


async def test_endpoints_need_auth(client):
    for url in ("/api/v1/home", "/api/v1/me/qr", "/api/v1/notifications", "/api/v1/ai/status"):
        assert (await client.get(url)).status_code == 401, url
    assert (await client.get("/api/v1/home", headers={"Authorization": "Bearer abc.def.ghi"})).status_code == 401


async def test_refresh_token_not_accepted_as_access(client):
    await client.post("/api/v1/auth/otp/request", json={"phone": "+77001110003"})
    ver = await client.post("/api/v1/auth/otp/verify", json={"phone": "+77001110003", "code": "0000"})
    refresh = ver.json()["refresh_token"]
    assert (await client.get("/api/v1/home", headers={"Authorization": f"Bearer {refresh}"})).status_code == 401


async def test_otp_once_per_minute_in_prod_mode(client, monkeypatch):
    monkeypatch.setattr(settings, "otp_rate_limit", True)
    phone = "+77001110009"
    assert (await client.post("/api/v1/auth/otp/request", json={"phone": phone})).status_code == 200
    r = await client.post("/api/v1/auth/otp/request", json={"phone": phone})
    assert r.status_code == 429 and r.json()["error"]["code"] == "otp_too_often"


async def test_otp_bruteforce_lock_survives_new_codes(client, db, monkeypatch):
    """10 неверных попыток за час по всем кодам номера блокируют вход, даже если верный код уже запрошен."""
    monkeypatch.setattr(settings, "otp_rate_limit", True)
    phone = "+77001110008"
    for _ in range(2):
        db.add(OtpCode(phone=phone, code_hash=_hash(phone, "1111"), attempts=5,
                       expires_at=now_utc() + timedelta(minutes=5)))
    db.add(OtpCode(phone=phone, code_hash=_hash(phone, "0000"), attempts=0,
                   expires_at=now_utc() + timedelta(minutes=5)))
    await db.commit()
    r = await client.post("/api/v1/auth/otp/verify", json={"phone": phone, "code": "0000"})
    assert r.status_code == 429


async def test_otp_ip_limit(client, monkeypatch):
    monkeypatch.setattr(settings, "otp_rate_limit", True)
    codes = [(await client.post("/api/v1/auth/otp/request", json={"phone": f"+7700222{i:04d}"})).status_code
             for i in range(22)]
    assert codes[:20] == [200] * 20 and codes[20] == 429


async def test_admin_login_bruteforce_lockout(client, db):
    await make_staff(db, "admin")
    await db.commit()
    for _ in range(8):
        r = await client.post("/admin/login", data={"login": "admin", "password": "bad"})
        assert "Неверный логин" in r.text
    r = await client.post("/admin/login", data={"login": "admin", "password": "pass1234"})
    assert "Слишком много попыток" in r.text
    assert (await client.get("/admin/clients", follow_redirects=False)).status_code == 303


async def test_admin_role_cannot_use_owner_endpoints(client, db):
    await make_staff(db, "admin")
    await db.commit()
    csrf = await admin_login(client)
    for url in ("/admin/staff/save", "/admin/plans/save", "/admin/settings/save"):
        r = await client.post(url, data={"csrf": csrf, "login": "x", "name": "x", "role": "owner",
                                         "password": "123456", "price": 1, "section_ids": 1})
        assert r.status_code == 403, url
    for url in ("/admin/staff", "/admin/payments", "/admin/audit", "/admin/settings"):
        assert (await client.get(url, follow_redirects=False)).status_code == 403, url


async def test_owner_cannot_demote_self(client, db):
    owner = await make_staff(db, "owner")
    await db.commit()
    csrf = await admin_login(client, "owner")
    await client.post("/admin/staff/save", data={"csrf": csrf, "id": owner.id, "login": "owner", "name": "O",
                                                 "role": "admin", "active": "on"})
    await db.refresh(owner)
    assert owner.role == "owner"


async def test_upload_rejects_fake_image(client):
    h = await login(client)
    fake = {"file": ("a.png", b"<html><script>alert(1)</script></html>", "image/png")}
    assert (await client.post("/api/v1/me/avatar", files=fake, headers=h)).status_code == 415
    # правильная сигнатура, но внутри мусор — Pillow не откроет
    sig_only = {"file": ("a.png", b"\x89PNG\r\n\x1a\n" + b"0" * 20, "image/png")}
    assert (await client.post("/api/v1/me/avatar", files=sig_only, headers=h)).status_code == 415
    real = {"file": ("a.png", image_bytes(), "image/png")}
    r = await client.post("/api/v1/me/avatar", files=real, headers=h)
    assert r.status_code == 200 and r.json()["avatar_url"].endswith(".webp")


def test_prod_flags_default_secrets():
    s = Settings(app_env="prod", jwt_secret="change-me-jwt", qr_secret="x" * 40, admin_session_secret="y" * 40)
    assert s.insecure_defaults() == ["JWT_SECRET"] and s.otp_limits_on
    ok = Settings(app_env="prod", jwt_secret="a" * 40, qr_secret="b" * 40, admin_session_secret="c" * 40)
    assert ok.insecure_defaults() == []
    assert not Settings(app_env="dev").otp_limits_on


async def test_client_cannot_pick_mock_provider_in_prod(client, db, monkeypatch):
    """В проде провайдера выбирает сервер: provider=mock от клиента не даёт бесплатный абонемент."""
    box = await make_section(db)
    plan = await make_plan(db, [box])
    await db.commit()
    h = await login(client)
    monkeypatch.setattr(settings, "app_env", "prod")
    monkeypatch.setattr(settings, "payment_provider", "kaspi")
    r = await client.post("/api/v1/payments", json={"plan_id": plan.id, "provider": "mock"}, headers=h)
    assert r.status_code == 501, r.text
    assert (await client.get("/api/v1/memberships", headers=h)).json()["items"] == []


async def test_delete_account_erases_personal_data(client, db):
    from app.models import Notification, Profile, User, WeightLog
    h = await login(client, "+77001110055")
    await client.post("/api/v1/me/onboarding", json={"name": "Асет", "gender": "m", "height_cm": 180,
                                                      "weight_kg": 80, "goal": "learn", "experience": "newbie"}, headers=h)
    await client.post("/api/v1/progress/weight", json={"weight_kg": 80}, headers=h)
    uid = (await db.execute(select(User.id).where(User.phone == "+77001110055"))).scalar_one()
    db.add(Notification(user_id=uid, kind="news", title="t", body="b"))
    await db.commit()
    assert (await client.delete("/api/v1/me", headers=h)).status_code == 200
    db.expire_all()
    p = (await db.execute(select(Profile).where(Profile.user_id == uid))).scalars().one()
    assert (p.name, p.gender, p.height_cm, p.weight_kg, p.goal, p.experience) == ("Удалён", None, None, None, None, None)
    for model in (WeightLog, Notification):
        assert (await db.execute(select(func.count()).select_from(model))).scalar_one() == 0
    assert (await client.get("/api/v1/home", headers=h)).status_code == 401
