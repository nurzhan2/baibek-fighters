"""Подписка ИИ через In-App Purchase: проверка покупок (ответы сторов замоканы), серверные уведомления, платежи."""
import base64
import json
from datetime import datetime, timedelta, timezone

import httpx
import jwt
import pytest
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.x509.oid import NameOID
from sqlalchemy import select

from app.config import settings
from app.models import AiIapEvent, AiSubscription, Payment
from app.services.iap import apple, google, subscription
from tests.helpers import login, make_user

PHONE = "+77001112233"
NOW = datetime.now(timezone.utc)


def iso(dt):
    return dt.strftime("%Y-%m-%dT%H:%M:%S.%fZ")


# ---------- Google Play ----------
class FakePlay:
    """Подменяет Google Play Developer API: хранит «покупки» по токену, считает подтверждения."""

    def __init__(self):
        self.purchases: dict[str, dict] = {}
        self.acks: list[str] = []
        self.status_override: int | None = None

    def put(self, token, *, state="SUBSCRIPTION_STATE_ACTIVE", product="ai_monthly", days=30, order="GPA.1",
            ack=True, auto=True):
        self.purchases[token] = {
            "startTime": iso(NOW), "subscriptionState": state, "latestOrderId": order,
            "acknowledgementState": "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED" if ack else "ACKNOWLEDGEMENT_STATE_PENDING",
            "lineItems": [{"productId": product, "expiryTime": iso(NOW + timedelta(days=days)),
                           "autoRenewingPlan": {"autoRenewEnabled": auto}}]}

    def handler(self, request: httpx.Request) -> httpx.Response:
        if self.status_override:
            return httpx.Response(self.status_override, json={})
        path = request.url.path
        if path.endswith(":acknowledge"):
            self.acks.append(path.split("/tokens/")[1].split(":")[0])
            return httpx.Response(200, json={})
        token = path.rsplit("/", 1)[1]
        if token not in self.purchases:
            return httpx.Response(404, json={"error": {"code": 404}})
        return httpx.Response(200, json=self.purchases[token])


@pytest.fixture
def play(monkeypatch):
    f = FakePlay()
    monkeypatch.setattr(google, "_transport", httpx.MockTransport(f.handler))

    async def token():
        return "oauth"
    monkeypatch.setattr(google, "_access_token", token)
    monkeypatch.setattr(settings, "iap_webhook_token", "sekret")
    return f


async def verify_google(client, h, token="T1", product="ai_monthly"):
    return await client.post("/api/v1/ai/subscription/verify", headers=h,
                             json={"platform": "google", "product_id": product, "purchase_token": token})


async def test_google_verify_activates_acknowledges_and_records_payment(client, db, play):
    u, _ = await make_user(db, PHONE)
    h = await login(client, PHONE)
    play.put("T1", ack=False)
    r = await verify_google(client, h)
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["access"] is True and body["subscription"]["status"] == "active"
    assert body["subscription"]["product_id"] == "ai_monthly" and body["subscription"]["auto_renew"] is True
    assert play.acks == ["T1"]  # без подтверждения Google вернёт деньги через 3 суток
    pay = (await db.execute(select(Payment))).scalars().one()
    assert pay.method == "google_iap" and pay.amount == 2490 and pay.status == "paid" and pay.user_id == u.id
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["access"] and st["subscription"]["active"] and st["subscription"]["platform"] == "google"
    # платёж подписки не светится в истории оплат абонементов
    assert (await client.get("/api/v1/payments", headers=h)).json()["items"] == []
    # повторная проверка того же токена не дублирует платёж
    assert (await verify_google(client, h)).status_code == 200
    assert len((await db.execute(select(Payment))).scalars().all()) == 1


async def test_google_yearly_price_and_unknown_product(client, db, play):
    await make_user(db, PHONE)
    h = await login(client, PHONE)
    play.put("Y1", product="ai_yearly", days=365, order="GPA.Y")
    r = await verify_google(client, h, "Y1", "ai_yearly")
    assert r.status_code == 200 and r.json()["subscription"]["product_id"] == "ai_yearly"
    assert (await db.execute(select(Payment.amount))).scalar_one() == 19900
    play.put("X1", product="something_else")
    r = await verify_google(client, h, "X1")
    assert r.status_code == 400 and r.json()["error"]["code"] == "iap_invalid"


async def test_google_errors(client, db, play, monkeypatch):
    await make_user(db, PHONE)
    h = await login(client, PHONE)
    r = await verify_google(client, h, "NOPE")  # Google: такой покупки нет
    assert r.status_code == 400 and r.json()["error"]["code"] == "iap_invalid"
    play.status_override = 503
    r = await verify_google(client, h, "T1")
    assert r.status_code == 502 and r.json()["error"]["code"] == "iap_store_error"
    play.status_override = None
    play.put("EXP", state="SUBSCRIPTION_STATE_EXPIRED", days=-3)
    r = await verify_google(client, h, "EXP")
    assert r.status_code == 400  # просроченная подписка доступа не даёт
    assert (await client.get("/api/v1/ai/status", headers=h)).json()["access"] is False
    r = await client.post("/api/v1/ai/subscription/verify", headers=h, json={"platform": "google", "product_id": "ai_monthly"})
    assert r.status_code == 400  # нет токена


async def test_google_not_configured(client, db, monkeypatch):
    await make_user(db, PHONE)
    h = await login(client, PHONE)
    monkeypatch.setattr(settings, "google_play_service_account_file", "")
    r = await verify_google(client, h)
    assert r.status_code == 503 and r.json()["error"]["code"] == "iap_not_configured"


async def test_purchase_cannot_be_taken_by_another_account(client, db, play):
    await make_user(db, PHONE)
    await make_user(db, "+77001112244", "Другой")
    play.put("T1")
    assert (await verify_google(client, await login(client, PHONE))).status_code == 200
    r = await verify_google(client, await login(client, "+77001112244"))
    assert r.status_code == 409 and r.json()["error"]["code"] == "iap_taken"


def rtdn(ntype, token="T1", message_id="m1"):
    data = {"version": "1.0", "packageName": settings.google_play_package, "eventTimeMillis": "1",
            "subscriptionNotification": {"version": "1.0", "notificationType": ntype, "purchaseToken": token,
                                         "subscriptionId": "ai_monthly"}}
    return {"message": {"data": base64.b64encode(json.dumps(data).encode()).decode(), "messageId": message_id},
            "subscription": "projects/x/subscriptions/y"}


async def test_rtdn_auth_and_lifecycle(client, db, play):
    u, _ = await make_user(db, PHONE)
    h = await login(client, PHONE)
    play.put("T1", order="GPA.1")
    await verify_google(client, h)
    url = "/webhooks/google-play"
    assert (await client.post(url, json=rtdn(2))).status_code == 401  # без токена
    assert (await client.post(url + "?token=wrong", json=rtdn(2))).status_code == 401

    # продление: новый срок и новый платёж по новому order id
    play.put("T1", order="GPA.1..0", days=60)
    r = await client.post(url + "?token=sekret", json=rtdn(2, message_id="m-renew"))
    assert r.status_code == 200 and r.json()["result"] == "active"
    assert len((await db.execute(select(Payment))).scalars().all()) == 2
    # то же сообщение повторно (Pub/Sub at-least-once) — игнор
    r = await client.post(url + "?token=sekret", json=rtdn(2, message_id="m-renew"))
    assert r.json()["result"] == "duplicate" and len((await db.execute(select(Payment))).scalars().all()) == 2

    # отмена: автопродление выключено, но доступ до конца оплаченного срока
    play.put("T1", state="SUBSCRIPTION_STATE_CANCELED", order="GPA.1..0", days=60, auto=False)
    await client.post(url + "?token=sekret", json=rtdn(3, message_id="m-cancel"))
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["subscription"]["status"] == "canceled" and st["access"] is True and st["subscription"]["auto_renew"] is False

    # льготный период
    play.put("T1", state="SUBSCRIPTION_STATE_IN_GRACE_PERIOD", order="GPA.1..0", days=3)
    await client.post(url + "?token=sekret", json=rtdn(6, message_id="m-grace"))
    assert (await client.get("/api/v1/ai/status", headers=h)).json()["subscription"]["status"] == "grace"

    # истекла (hold)
    play.put("T1", state="SUBSCRIPTION_STATE_ON_HOLD", order="GPA.1..0", days=-1)
    await client.post(url + "?token=sekret", json=rtdn(5, message_id="m-hold"))
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["subscription"]["status"] == "expired" and st["access"] is False

    # возврат (revoked): платёж помечается refunded
    play.put("T1", state="SUBSCRIPTION_STATE_EXPIRED", order="GPA.1..0", days=-1)
    await client.post(url + "?token=sekret", json=rtdn(12, message_id="m-revoke"))
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["subscription"]["status"] == "refunded" and st["access"] is False
    methods = {p.external_id: p.status for p in (await db.execute(select(Payment))).scalars()}
    assert methods["google:GPA.1..0"] == "refunded" and methods["google:GPA.1"] == "paid"
    assert len((await db.execute(select(AiIapEvent))).scalars().all()) == 5


async def test_rtdn_unknown_token_test_and_store_error(client, db, play):
    url = "/webhooks/google-play?token=sekret"
    play.put("ZZ")
    r = await client.post(url, json=rtdn(2, token="ZZ", message_id="u1"))
    assert r.status_code == 200 and r.json()["result"] == "unknown"  # покупку ещё не привязали — подтянет verify
    test_note = {"message": {"data": base64.b64encode(json.dumps(
        {"packageName": settings.google_play_package, "testNotification": {"version": "1.0"}}).encode()).decode(),
        "messageId": "t1"}}
    assert (await client.post(url, json=test_note)).json()["result"] == "ignored"
    assert (await client.post(url, json={"oops": 1})).status_code == 400
    # сбой Google при перечитывании — 5xx, чтобы Pub/Sub повторил доставку
    await make_user(db, PHONE)
    h = await login(client, PHONE)
    await verify_google(client, h, "ZZ")
    play.status_override = 500
    assert (await client.post(url, json=rtdn(2, token="ZZ", message_id="u2"))).status_code == 502


# ---------- App Store ----------
def _name(cn):
    return x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, cn)])


def _cert(subject_key, subject, issuer_key, issuer, ca=False, days=365):
    now = datetime.now(timezone.utc)
    b = (x509.CertificateBuilder().subject_name(_name(subject)).issuer_name(_name(issuer))
         .public_key(subject_key.public_key()).serial_number(x509.random_serial_number())
         .not_valid_before(now - timedelta(days=1)).not_valid_after(now + timedelta(days=days))
         .add_extension(x509.BasicConstraints(ca=ca, path_length=None), critical=True))
    return b.sign(issuer_key, hashes.SHA256())


class Pki:
    """Игрушечная PKI вместо Apple: корень → промежуточный → лист подписи."""

    def __init__(self, tmp_path):
        self.root_key, self.mid_key, self.leaf_key = (ec.generate_private_key(ec.SECP256R1()) for _ in range(3))
        self.root = _cert(self.root_key, "Test Apple Root", self.root_key, "Test Apple Root", ca=True)
        self.mid = _cert(self.mid_key, "Test Intermediate", self.root_key, "Test Apple Root", ca=True)
        self.leaf = _cert(self.leaf_key, "Test Leaf", self.mid_key, "Test Intermediate")
        tmp_path.mkdir(exist_ok=True)
        self.root_file = tmp_path / "root.pem"
        self.root_file.write_bytes(self.root.public_bytes(serialization.Encoding.PEM))

    def sign(self, payload, chain=None, key=None):
        certs = chain or [self.leaf, self.mid, self.root]
        x5c = [base64.b64encode(c.public_bytes(serialization.Encoding.DER)).decode() for c in certs]
        return jwt.encode(payload, key or self.leaf_key, algorithm="ES256", headers={"x5c": x5c})


@pytest.fixture
def pki(tmp_path, monkeypatch):
    p = Pki(tmp_path)
    monkeypatch.setattr(settings, "apple_root_ca_files", str(p.root_file))
    return p


def ms(dt):
    return int(dt.timestamp() * 1000)


def tx(pki, *, product="ai_monthly", days=30, original="1000", txid="2000", bundle=None, revoked=False):
    p = {"bundleId": bundle or settings.apple_bundle_id, "productId": product, "originalTransactionId": original,
         "transactionId": txid, "purchaseDate": ms(NOW), "expiresDate": ms(NOW + timedelta(days=days)),
         "type": "Auto-Renewable Subscription", "environment": "Sandbox"}
    if revoked:
        p["revocationDate"] = ms(NOW)
    return pki.sign(p)


async def test_apple_verify_signed_transaction(client, db, pki):
    u, _ = await make_user(db, PHONE)
    h = await login(client, PHONE)
    r = await client.post("/api/v1/ai/subscription/verify", headers=h,
                          json={"platform": "apple", "product_id": "ai_monthly", "signed_transaction": tx(pki)})
    assert r.status_code == 200, r.text
    assert r.json()["access"] and r.json()["subscription"]["platform"] == "apple"
    pay = (await db.execute(select(Payment))).scalars().one()
    assert pay.method == "apple_iap" and pay.amount == 2490 and pay.external_id == "apple:2000"


async def test_apple_rejects_forged_or_foreign(client, db, pki, tmp_path):
    await make_user(db, PHONE)
    h = await login(client, PHONE)

    async def go(jws):
        return await client.post("/api/v1/ai/subscription/verify", headers=h,
                                 json={"platform": "apple", "signed_transaction": jws})
    # подпись не нашим корнем
    other = Pki(tmp_path / "other")  # свой корень в другом файле, не подменяющий доверенный
    r = await go(tx(other))
    assert r.status_code == 400 and r.json()["error"]["code"] == "iap_invalid"
    # подписано чужим ключом при правильной цепочке в заголовке
    r = await go(pki.sign({"bundleId": settings.apple_bundle_id, "productId": "ai_monthly",
                           "originalTransactionId": "1", "transactionId": "1",
                           "expiresDate": ms(NOW + timedelta(days=30))}, key=ec.generate_private_key(ec.SECP256R1())))
    assert r.status_code == 400
    # чужое приложение
    assert (await go(tx(pki, bundle="com.evil.app"))).status_code == 400
    # не подписка ИИ
    assert (await go(tx(pki, product="coins"))).status_code == 400
    # мусор и подмена payload
    assert (await go("a.b.c")).status_code == 400
    head, body, sig = tx(pki).split(".")
    forged = json.loads(base64.urlsafe_b64decode(body + "=="))
    forged["expiresDate"] = ms(NOW + timedelta(days=9999))
    body2 = base64.urlsafe_b64encode(json.dumps(forged).encode()).decode().rstrip("=")
    assert (await go(f"{head}.{body2}.{sig}")).status_code == 400
    assert (await client.get("/api/v1/ai/status", headers=h)).json()["access"] is False


async def test_apple_not_configured(client, db, monkeypatch):
    await make_user(db, PHONE)
    h = await login(client, PHONE)
    monkeypatch.setattr(settings, "apple_root_ca_files", "")
    r = await client.post("/api/v1/ai/subscription/verify", headers=h,
                          json={"platform": "apple", "signed_transaction": "a.b.c"})
    assert r.status_code == 503 and r.json()["error"]["code"] == "iap_not_configured"


def note(pki, ntype, subtype="", *, uuid="n1", days=30, txid="2000", original="1000", auto=1, revoked=False):
    data = {"bundleId": settings.apple_bundle_id, "environment": "Sandbox",
            "signedTransactionInfo": tx(pki, days=days, txid=txid, original=original, revoked=revoked),
            "signedRenewalInfo": pki.sign({"autoRenewStatus": auto})}
    return {"signedPayload": pki.sign({"notificationType": ntype, "subtype": subtype, "notificationUUID": uuid,
                                       "data": data})}


async def test_app_store_notifications_lifecycle(client, db, pki):
    await make_user(db, PHONE)
    h = await login(client, PHONE)
    await client.post("/api/v1/ai/subscription/verify", headers=h,
                      json={"platform": "apple", "signed_transaction": tx(pki)})
    url = "/webhooks/app-store"
    assert (await client.post(url, json={"signedPayload": "x.y.z"})).status_code == 401
    assert (await client.post(url, json={})).status_code == 400

    r = await client.post(url, json=note(pki, "DID_RENEW", uuid="r1", days=60, txid="2001"))
    assert r.status_code == 200 and r.json()["result"] == "active"
    assert {p.external_id for p in (await db.execute(select(Payment))).scalars()} == {"apple:2000", "apple:2001"}
    assert (await client.post(url, json=note(pki, "DID_RENEW", uuid="r1", days=60, txid="2001"))).json()["result"] == "duplicate"

    await client.post(url, json=note(pki, "DID_CHANGE_RENEWAL_STATUS", "AUTO_RENEW_DISABLED", uuid="c1", days=60,
                                     txid="2001", auto=0))
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["subscription"]["status"] == "canceled" and st["access"]

    await client.post(url, json=note(pki, "DID_FAIL_TO_RENEW", "GRACE_PERIOD", uuid="g1", days=-1, txid="2001"))
    assert (await client.get("/api/v1/ai/status", headers=h)).json()["subscription"]["status"] == "grace"

    await client.post(url, json=note(pki, "EXPIRED", "VOLUNTARY", uuid="e1", days=-1, txid="2001"))
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["subscription"]["status"] == "expired" and not st["access"]

    await client.post(url, json=note(pki, "REFUND", uuid="f1", days=60, txid="2001", revoked=True))
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["subscription"]["status"] == "refunded" and not st["access"]
    statuses = {p.external_id: p.status for p in (await db.execute(select(Payment))).scalars()}
    assert statuses == {"apple:2000": "paid", "apple:2001": "refunded"}
    # уведомление о неизвестной подписке не падает
    r = await client.post(url, json=note(pki, "DID_RENEW", uuid="z1", original="9999", txid="9"))
    assert r.status_code == 200 and r.json()["result"] == "unknown"


def test_app_store_server_api_token(pki, tmp_path, monkeypatch):
    key = ec.generate_private_key(ec.SECP256R1())
    f = tmp_path / "AuthKey.p8"
    f.write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                                    serialization.NoEncryption()))
    monkeypatch.setattr(settings, "apple_issuer_id", "issuer-1")
    monkeypatch.setattr(settings, "apple_key_id", "KEY1")
    monkeypatch.setattr(settings, "apple_private_key_file", str(f))
    tok = apple.api_token()
    assert jwt.get_unverified_header(tok)["kid"] == "KEY1"
    claims = jwt.decode(tok, key.public_key(), algorithms=["ES256"], audience="appstoreconnect-v1")
    assert claims["iss"] == "issuer-1" and claims["bid"] == settings.apple_bundle_id


async def test_apple_server_api_refreshes_state(client, db, pki, tmp_path, monkeypatch):
    """Если настроен Server API, срок берётся оттуда (свежее подписанной клиентом транзакции)."""
    key = ec.generate_private_key(ec.SECP256R1())
    f = tmp_path / "AuthKey.p8"
    f.write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                                    serialization.NoEncryption()))
    monkeypatch.setattr(settings, "apple_issuer_id", "i")
    monkeypatch.setattr(settings, "apple_key_id", "k")
    monkeypatch.setattr(settings, "apple_private_key_file", str(f))

    def handler(request: httpx.Request) -> httpx.Response:
        assert request.url.path.endswith("/inApps/v1/subscriptions/1000")
        return httpx.Response(200, json={"data": [{"lastTransactions": [{
            "originalTransactionId": "1000", "signedTransactionInfo": tx(pki, days=90, txid="2000"),
            "signedRenewalInfo": pki.sign({"autoRenewStatus": 1})}]}]})
    monkeypatch.setattr(apple, "_transport", httpx.MockTransport(handler))
    await make_user(db, PHONE)
    h = await login(client, PHONE)
    r = await client.post("/api/v1/ai/subscription/verify", headers=h,
                          json={"platform": "apple", "signed_transaction": tx(pki, days=1)})
    exp = datetime.fromisoformat(r.json()["subscription"]["expires_at"])
    assert exp - NOW > timedelta(days=80)


# ---------- восстановление, имитация, срок ----------
async def test_restore(client, db, play):
    await make_user(db, PHONE)
    h = await login(client, PHONE)
    r = await client.post("/api/v1/ai/subscription/restore", headers=h, json={"platform": "google", "purchases": []})
    assert r.status_code == 404 and r.json()["error"]["code"] == "iap_nothing_to_restore"
    play.put("OLD", state="SUBSCRIPTION_STATE_EXPIRED", days=-10, order="GPA.O")
    play.put("NEW", days=20, order="GPA.N")
    r = await client.post("/api/v1/ai/subscription/restore", headers=h, json={"platform": "google", "purchases": [
        {"product_id": "ai_monthly", "purchase_token": "OLD"}, {"product_id": "ai_monthly", "purchase_token": "NEW"}]})
    assert r.status_code == 200 and r.json()["access"] is True
    r = await client.post("/api/v1/ai/subscription/restore", headers=h, json={"platform": "google", "purchases": [
        {"product_id": "ai_monthly", "purchase_token": "OLD"}]})
    assert r.status_code == 404  # просроченная покупка не восстанавливается и не затирает действующую подписку
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["access"] is True


async def test_mock_purchase_only_in_dev(client, db, monkeypatch):
    await make_user(db, PHONE)
    h = await login(client, PHONE)
    body = {"platform": "mock", "product_id": "ai_yearly"}
    monkeypatch.setattr(settings, "iap_allow_mock", False)
    assert (await client.post("/api/v1/ai/subscription/verify", headers=h, json=body)).status_code == 400
    monkeypatch.setattr(settings, "iap_allow_mock", True)
    r = await client.post("/api/v1/ai/subscription/verify", headers=h, json=body)
    assert r.status_code == 200 and r.json()["access"]
    exp = datetime.fromisoformat(r.json()["subscription"]["expires_at"])
    assert timedelta(days=360) < exp - NOW < timedelta(days=370)


async def test_access_depends_on_server_state_and_expiry(db):
    u, _ = await make_user(db, PHONE)
    sub = AiSubscription(user_id=u.id, platform="google", store_ref="t", product_id="ai_monthly", status="active",
                         expires_at=NOW - timedelta(minutes=1))
    assert not subscription.has_access(sub)  # потерялось уведомление об окончании — срок всё равно решает
    assert subscription.effective_status(sub) == "expired"
    sub.expires_at = NOW + timedelta(days=1)
    assert subscription.has_access(sub)
    for st in ("expired", "refunded"):
        sub.status = st
        assert not subscription.has_access(sub)
    assert not subscription.has_access(None)
