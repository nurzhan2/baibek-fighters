"""s15: готовность к продакшену — 2FA, лимиты, заголовки, вебхуки, согласия, выгрузка данных, юр. страницы, версия приложения."""
import hashlib
import hmac
import json
import logging
import re
import time

import pytest
from sqlalchemy import select

from app.config import Settings, settings
from app.models import Membership, Payment, Plan, Profile, Staff, User
from app.observability import MaskPhonesFilter, mask_phones
from app.services import app_settings, legal, ratelimit, totp
from tests.helpers import login, make_plan, make_section, make_staff, make_user
from tests.test_admin import admin_login


@pytest.fixture(autouse=True)
def _reset_limits():
    ratelimit.reset()
    yield
    ratelimit.reset()


# ---------- TOTP ----------
def test_totp_rfc6238_vector():
    # RFC 6238, SHA-1, секрет "12345678901234567890", T=59 → 94287082 (8 цифр) → последние 6: 287082
    import base64
    secret = base64.b32encode(b"12345678901234567890").decode()
    assert totp._code(secret, 59 // 30) == "287082"
    assert totp.verify(secret, "287082", now=59) == 1
    assert totp.verify(secret, "287082", last_step=1, now=59) is None  # одноразовый
    assert totp.verify(secret, "000000", now=59) is None
    assert totp.verify(secret, "abc", now=59) is None


def _code_now(secret: str) -> str:
    return totp._code(secret, int(time.time() // 30))


async def test_admin_2fa_setup_and_login(client, db, monkeypatch):
    await make_staff(db, "admin")
    await db.commit()
    csrf = await admin_login(client)
    page = (await client.get("/admin/security")).text
    secret = re.search(r"<code>([A-Z2-7]+)</code>", page).group(1)
    assert "<svg" in page
    r = await client.post("/admin/security/enable", data={"csrf": csrf, "code": "000000"}, follow_redirects=True)
    assert "Код не подошёл" in r.text
    r = await client.post("/admin/security/enable", data={"csrf": csrf, "code": _code_now(secret)}, follow_redirects=True)
    assert "включена" in r.text
    await client.post("/admin/logout", data={"csrf": csrf})
    # пароль верен, но без кода в панель не попасть
    r = await client.post("/admin/login", data={"login": "admin", "password": "pass1234"}, follow_redirects=False)
    assert r.headers["location"] == "/admin/login/2fa"
    r = await client.post("/admin/login/2fa", data={"code": "123456"})
    assert "Неверный код" in r.text
    # повторное использование уже принятого кода запрещено, новый шаг ещё не наступил → берём код следующего окна
    assert (await client.get("/admin/clients", follow_redirects=False)).status_code == 303  # сессии входа ещё нет
    await client.post("/admin/login", data={"login": "admin", "password": "pass1234"})
    code = totp._code(secret, int(time.time() // 30) + 1)
    r = await client.post("/admin/login/2fa", data={"code": code}, follow_redirects=False)
    assert r.status_code == 303 and r.headers["location"] == "/admin/"
    assert (await client.get("/admin/clients", follow_redirects=False)).status_code == 200


async def test_admin_2fa_bruteforce_lockout(client, db):
    admin = await make_staff(db, "admin")
    admin.totp_secret, admin.totp_enabled = totp.new_secret(), True
    await db.commit()
    await client.post("/admin/login", data={"login": "admin", "password": "pass1234"})
    for _ in range(8):
        r = await client.post("/admin/login/2fa", data={"code": "111111"})
        assert "Неверный код" in r.text
    r = await client.post("/admin/login/2fa", data={"code": _code_now(admin.totp_secret)})
    assert "Слишком много попыток" in r.text


async def test_2fa_enforced_for_owner_and_admin_in_prod(client, db, monkeypatch):
    await make_staff(db, "owner")
    await make_staff(db, "trainer")
    await db.commit()
    monkeypatch.setattr(settings, "admin_2fa", True)
    await admin_login(client, "owner")
    r = await client.get("/admin/clients", follow_redirects=False)
    assert r.status_code == 303 and r.headers["location"] == "/admin/security"
    assert (await client.get("/admin/security")).status_code == 200  # сама страница настройки доступна
    # тренера принудительная 2FA не касается
    await client.post("/admin/logout", data={"csrf": "x"})
    c2_csrf = await admin_login(client, "trainer")
    assert c2_csrf and (await client.get("/admin/", follow_redirects=False)).status_code == 200


async def test_disable_2fa_needs_password_and_code(client, db):
    admin = await make_staff(db, "admin")
    admin.totp_secret, admin.totp_enabled = totp.new_secret(), True
    await db.commit()
    await client.post("/admin/login", data={"login": "admin", "password": "pass1234"})
    csrf_page = await client.post("/admin/login/2fa", data={"code": totp._code(admin.totp_secret, int(time.time() // 30))},
                                  follow_redirects=True)
    csrf = re.search(r'name="csrf" value="([^"]+)"', csrf_page.text).group(1)
    r = await client.post("/admin/security/disable", data={"csrf": csrf, "code": "000000", "password": "pass1234"},
                          follow_redirects=True)
    assert "Неверный пароль или код" in r.text
    await db.refresh(admin)
    assert admin.totp_enabled


async def test_owner_resets_staff_2fa(client, db):
    await make_staff(db, "owner")
    admin = await make_staff(db, "admin")
    admin.totp_secret, admin.totp_enabled = totp.new_secret(), True
    await db.commit()
    csrf = await admin_login(client, "owner")
    await client.post(f"/admin/staff/{admin.id}/reset-2fa", data={"csrf": csrf})
    await db.refresh(admin)
    assert not admin.totp_enabled and admin.totp_secret is None


# ---------- лимиты ----------
async def test_staff_scan_rate_limit(client, db, monkeypatch):
    monkeypatch.setattr(settings, "rate_limit", True)
    await make_staff(db, "admin")
    await db.commit()
    r = await client.post("/api/v1/staff/auth/login", json={"login": "admin", "password": "pass1234"})
    h = {"Authorization": "Bearer " + r.json()["access_token"]}
    codes = [(await client.post("/api/v1/staff/scan", json={"token": "bad"}, headers=h)).status_code for _ in range(95)]
    assert 429 in codes and codes[0] != 429


async def test_ai_rate_limit(client, db, monkeypatch):
    monkeypatch.setattr(settings, "rate_limit", True)
    h = await login(client)
    codes = [(await client.get("/api/v1/ai/status", headers=h)).status_code for _ in range(45)]
    assert codes[0] != 429 and codes[-1] == 429


async def test_rate_limit_off_in_dev(client, db):
    h = await login(client)
    codes = {(await client.get("/api/v1/ai/status", headers=h)).status_code for _ in range(45)}
    assert 429 not in codes


# ---------- заголовки, CORS, health ----------
async def test_security_headers(client, db):
    r = await client.get("/admin/login")
    assert "frame-ancestors 'none'" in r.headers["content-security-policy"]
    assert r.headers["x-frame-options"] == "DENY" and r.headers["cache-control"] == "no-store"
    assert "camera=(self)" in r.headers["permissions-policy"]
    assert "strict-transport-security" not in r.headers  # dev
    r = await client.get("/health")
    assert r.headers["x-content-type-options"] == "nosniff"


async def test_hsts_in_prod(client, monkeypatch):
    monkeypatch.setattr(settings, "app_env", "prod")
    r = await client.get("/health")
    assert "max-age" in r.headers["strict-transport-security"]


def test_cors_wildcard_ignored_in_prod():
    assert Settings(app_env="prod", cors_origins="*").cors_origin_list == []
    assert Settings(app_env="prod", cors_origins="https://a.kz, https://b.kz").cors_origin_list == ["https://a.kz", "https://b.kz"]
    assert Settings(app_env="dev", cors_origins="*").cors_origin_list == ["*"]


async def test_health_ready(client):
    r = await client.get("/health/ready")
    assert r.status_code == 200 and r.json()["db"] is True
    assert (await client.get("/health")).json() == {"ok": True}


def test_scanner_has_no_cdn_dependency():
    from pathlib import Path
    html = (Path(__file__).parents[1] / "app/admin/templates/scanner.html").read_text(encoding="utf-8")
    assert "unpkg.com" not in html and "/admin/static/vendor/html5-qrcode.min.js" in html


# ---------- маскирование телефонов ----------
def test_mask_phones():
    assert mask_phones("SMS на +77011234567: код 1234") == "SMS на +7701***4567: код 1234"
    assert mask_phones("тел 8 701 123 45 67 ок") == "тел 8701***4567 ок"
    assert mask_phones("id=12345678") == "id=12345678"


def test_log_filter_masks_args():
    rec = logging.LogRecord("sms", logging.WARNING, "f", 1, "SMS на %s", ("+77011234567",), None)
    assert MaskPhonesFilter().filter(rec)
    assert "+7701***4567" in rec.getMessage() and "1234567" not in rec.getMessage()


# ---------- вебхуки оплаты ----------
def _sig(secret: str, raw: bytes) -> dict:
    return {"x-signature": hmac.new(secret.encode(), raw, hashlib.sha256).hexdigest(),
            "content-type": "application/json"}


async def _pending_payment(db, method="kaspi", ext="K-1"):
    sec = await make_section(db)
    plan = await make_plan(db, [sec], price=20000)
    _, profile = await make_user(db)
    pay = Payment(user_id=profile.user_id, profile_id=profile.id, plan_id=plan.id, amount=20000, method=method,
                  status="pending", external_id=ext, section_ids=[sec.id])
    db.add(pay)
    await db.commit()
    return pay, profile


async def test_webhook_disabled_without_secret(client):
    r = await client.post("/api/v1/payments/webhook/kaspi", content=b"{}")
    assert r.status_code == 503
    assert (await client.post("/api/v1/payments/webhook/unknown", content=b"{}")).status_code == 404


async def test_webhook_signature_and_idempotency(client, db, monkeypatch):
    monkeypatch.setattr(settings, "kaspi_webhook_secret", "s3cret-kaspi-key")
    pay, profile = await _pending_payment(db)
    raw = json.dumps({"external_id": "K-1", "status": "paid", "amount": 20000}).encode()
    bad = await client.post("/api/v1/payments/webhook/kaspi", content=raw,
                            headers={"x-signature": "0" * 64, "content-type": "application/json"})
    assert bad.status_code == 401
    assert (await client.post("/api/v1/payments/webhook/kaspi", content=raw)).status_code == 401  # без подписи
    ok = await client.post("/api/v1/payments/webhook/kaspi", content=raw, headers=_sig("s3cret-kaspi-key", raw))
    assert ok.status_code == 200 and ok.json()["result"] == "paid"
    again = await client.post("/api/v1/payments/webhook/kaspi", content=raw, headers=_sig("s3cret-kaspi-key", raw))
    assert again.json()["result"] == "already_paid"
    mems = (await db.execute(select(Membership).where(Membership.profile_id == profile.id))).scalars().all()
    assert len(mems) == 1
    await db.refresh(pay)
    assert pay.status == "paid" and pay.membership_id == mems[0].id


async def test_webhook_amount_mismatch_and_failed(client, db, monkeypatch):
    monkeypatch.setattr(settings, "kaspi_webhook_secret", "s3cret-kaspi-key")
    pay, profile = await _pending_payment(db)
    raw = json.dumps({"external_id": "K-1", "status": "paid", "amount": 1}).encode()
    r = await client.post("/api/v1/payments/webhook/kaspi", content=raw, headers=_sig("s3cret-kaspi-key", raw))
    assert r.status_code == 400
    raw = json.dumps({"external_id": "K-1", "status": "failed"}).encode()
    r = await client.post("/api/v1/payments/webhook/kaspi", content=raw, headers=_sig("s3cret-kaspi-key", raw))
    assert r.json()["result"] == "failed"
    await db.refresh(pay)
    assert pay.status == "failed"
    # чужой провайдер: платёж kaspi не закрывается вебхуком freedompay
    monkeypatch.setattr(settings, "freedompay_webhook_secret", "s3cret-fp-key")
    raw = json.dumps({"external_id": "K-1", "status": "paid"}).encode()
    r = await client.post("/api/v1/payments/webhook/freedompay", content=raw, headers=_sig("s3cret-fp-key", raw))
    assert r.status_code == 404


# ---------- согласия ----------
async def test_consent_required_for_new_user_in_prod(client, db, monkeypatch):
    monkeypatch.setattr(settings, "require_consent", True)
    phone = "+77001230000"
    await client.post("/api/v1/auth/otp/request", json={"phone": phone})
    r = await client.post("/api/v1/auth/otp/verify", json={"phone": phone, "code": "0000"})
    assert r.status_code == 422 and r.json()["error"]["code"] == "consent_required"
    # код не сгорел — после галочки тот же код подходит
    r = await client.post("/api/v1/auth/otp/verify", json={"phone": phone, "code": "0000", "consent": True,
                                                           "consent_version": legal.LEGAL_VERSION})
    assert r.status_code == 200 and r.json()["user"]["consent_ok"] is True
    u = (await db.execute(select(User).where(User.phone == phone))).scalar_one()
    assert u.consent_at is not None and u.consent_version == legal.LEGAL_VERSION


async def test_old_user_reconsents_after_version_bump(client, db):
    h = await login(client)
    me = (await client.get("/api/v1/me", headers=h)).json()
    assert me["user"]["consent_ok"] is False  # вход без галочки (dev) — согласия нет
    assert me["user"]["legal_version"] == legal.LEGAL_VERSION
    assert (await client.post("/api/v1/me/consent", json={"version": "1999-01-01"}, headers=h)).status_code == 409
    assert (await client.post("/api/v1/me/consent", json={"version": legal.LEGAL_VERSION}, headers=h)).status_code == 200
    assert (await client.get("/api/v1/me", headers=h)).json()["user"]["consent_ok"] is True


async def test_parent_consent_for_child(client, db, monkeypatch):
    h = await login(client)
    body = {"name": "Малыш", "birth_date": "2016-05-01"}
    assert (await client.post("/api/v1/profiles", json=body, headers=h)).status_code == 201  # dev: не требуется
    monkeypatch.setattr(settings, "require_consent", True)
    r = await client.post("/api/v1/profiles", json=body, headers=h)
    assert r.status_code == 422 and r.json()["error"]["code"] == "parent_consent_required"
    r = await client.post("/api/v1/profiles", json={**body, "parent_consent": True}, headers=h)
    assert r.status_code == 201
    child = (await db.execute(select(Profile).where(Profile.id == r.json()["id"]))).scalar_one()
    assert child.parent_consent_at is not None


# ---------- выгрузка данных ----------
async def test_export_my_data(client, db):
    h = await login(client, "+77001119999")
    await client.post("/api/v1/profiles", json={"name": "Ребёнок", "birth_date": "2016-05-01"}, headers=h)
    r = await client.get("/api/v1/me/export", headers=h)
    assert r.status_code == 200 and "attachment" in r.headers["content-disposition"]
    data = r.json()
    assert data["account"]["phone"] == "+77001119999" and len(data["profiles"]) == 2
    for key in ("memberships", "payments", "attendances", "weight_logs", "food_entries"):
        assert key in data
    assert "token_version" not in data["account"]
    # чужие данные не попадают
    h2 = await login(client, "+77001118888")
    other = (await client.get("/api/v1/me/export", headers=h2)).json()
    assert other["account"]["phone"] == "+77001118888" and len(other["profiles"]) == 1
    assert (await client.get("/api/v1/me/export")).status_code == 401


# ---------- юридические страницы ----------
async def test_legal_pages_ru_kk_with_requisites(client, db):
    await app_settings.set_value(db, "legal_name", "Байбек Файтерс")
    await app_settings.set_value(db, "bin", "123456789012")
    await app_settings.set_value(db, "phones", ["+77001112233", "+77004445566"])
    await db.commit()
    for slug in ("privacy", "terms", "offer", "consent", "parent-consent"):
        for lang in ("ru", "kk"):
            r = await client.get(f"/legal/{slug}?lang={lang}")
            assert r.status_code == 200, (slug, lang)
            assert "{{" not in r.text, (slug, lang)
            assert "123456789012" in r.text and "Байбек Файтерс" in r.text
            assert f'lang="{lang}"' in r.text
    assert "[не указано]" in (await client.get("/legal/privacy")).text  # e-mail не заполнен — видно владельцу
    assert "+77001112233, +77004445566" in (await client.get("/legal/privacy")).text
    assert (await client.get("/legal/nope")).status_code == 404
    assert (await client.get("/privacy", follow_redirects=False)).headers["location"] == "/legal/privacy"
    assert "Подписка ИИ-помощника" in (await client.get("/legal/offer")).text


async def test_legal_page_override_from_admin_escapes_html(client, db):
    await app_settings.set_value(db, "terms_text", "# Мои правила\n- пункт <script>alert(1)</script>")
    await db.commit()
    html = (await client.get("/legal/terms")).text
    assert "<h2>Мои правила</h2>" in html and "<script>alert" not in html


def test_legal_templates_complete():
    for slug in legal.DOCS:
        for lang in ("ru", "kk"):
            text = legal.template_text(slug, lang)
            assert len(text) > 800
            assert "{{legal_version}}" in text
            assert not re.search(r"\{\{(?!(gym_name|legal_form|legal_name|bin|legal_address|address|phones|email|bank_name|iban|bik|site_url|legal_version|legal_date)\}\})", text)


# ---------- версия приложения ----------
async def test_app_config_min_version(client, db):
    doc = (await client.get("/api/app/config")).json()
    assert doc["app"]["min_version"] == "" and doc["app"]["legal_version"] == legal.LEGAL_VERSION
    etag1 = doc["version"]
    owner_csrf = None
    await make_staff(db, "owner")
    await db.commit()
    owner_csrf = await admin_login(client, "owner")
    await client.post("/admin/settings/save", data={"csrf": owner_csrf, "min_app_version": "1.4.0",
                                                    "update_url_android": "https://play.google.com/store/apps/details?id=kz.baibekfighters.app"})
    doc = (await client.get("/api/app/config")).json()
    assert doc["app"]["min_version"] == "1.4.0" and doc["version"] != etag1
    assert doc["app"]["update_url"]["android"].startswith("https://play.google.com")


# ---------- демо-аккаунт для ревью ----------
async def test_review_account_login(client, db, monkeypatch):
    monkeypatch.setattr(settings, "review_phone", "+77000000000")
    monkeypatch.setattr(settings, "review_code", "654321")
    monkeypatch.setattr(settings, "otp_dev_code", "0000")
    sent = []
    import app.routers.auth as auth_mod

    async def fake_sms(phone, text):
        sent.append(phone)
    monkeypatch.setattr(auth_mod, "send_sms", fake_sms)
    await client.post("/api/v1/auth/otp/request", json={"phone": "+77000000000"})
    assert sent == []  # SMS не уходит
    assert (await client.post("/api/v1/auth/otp/verify", json={"phone": "+77000000000", "code": "0000"})).status_code == 400
    await client.post("/api/v1/auth/otp/request", json={"phone": "+77000000000"})
    assert (await client.post("/api/v1/auth/otp/verify", json={"phone": "+77000000000", "code": "654321"})).status_code == 200
    # обычный номер при включённом ревью-коде по-прежнему получает SMS
    await client.post("/api/v1/auth/otp/request", json={"phone": "+77001234000"})
    assert sent == ["+77001234000"]


async def test_review_account_off_without_config(client, db):
    await client.post("/api/v1/auth/otp/request", json={"phone": "+77000000000"})
    assert (await client.post("/api/v1/auth/otp/verify", json={"phone": "+77000000000", "code": "0000"})).status_code == 200


async def test_bootstrap_review_account(db, monkeypatch):
    from app import bootstrap
    from tests.conftest import Session
    monkeypatch.setattr(settings, "review_phone", "+77000000001")
    monkeypatch.setattr(settings, "review_code", "123456")
    monkeypatch.setattr(bootstrap, "SessionLocal", Session)
    sec = await make_section(db)
    await make_plan(db, [sec])
    await db.commit()
    await bootstrap.review_account()
    await bootstrap.review_account()  # идемпотентно
    u = (await db.execute(select(User).where(User.phone == "+77000000001"))).scalar_one()
    mems = (await db.execute(select(Membership).join(Profile, Profile.id == Membership.profile_id)
                             .where(Profile.user_id == u.id))).scalars().all()
    assert len(mems) == 1 and mems[0].visits_left == 9 and u.consent_version == legal.LEGAL_VERSION
