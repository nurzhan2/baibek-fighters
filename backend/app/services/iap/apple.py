"""App Store: проверка подписанных данных (JWS StoreKit 2 / App Store Server Notifications v2) и, если заданы ключи,
запрос статуса через App Store Server API. Доверяем только тому, что подписано Apple: цепочка сертификатов из заголовка
`x5c` должна дойти до корневого сертификата Apple (`APPLE_ROOT_CA_FILES`), подпись — ES256."""
import base64
import logging
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path

import httpx
import jwt
from cryptography import x509
from cryptography.hazmat.primitives import serialization

from app.config import settings
from app.services.iap.types import PRODUCTS, IapError, StoreState

log = logging.getLogger("iap")

# для тестов: подмена транспорта httpx
_transport: httpx.AsyncBaseTransport | None = None


def _roots() -> list[x509.Certificate]:
    out = []
    for name in [x.strip() for x in settings.apple_root_ca_files.split(",") if x.strip()]:
        data = Path(name).read_bytes()
        out.append(x509.load_pem_x509_certificate(data) if b"BEGIN CERTIFICATE" in data
                   else x509.load_der_x509_certificate(data))
    return out


def is_configured() -> bool:
    return bool(settings.apple_root_ca_files.strip())


def _check_chain(chain: list[x509.Certificate], roots: list[x509.Certificate]) -> None:
    """chain[0] — лист, дальше промежуточные; каждый выпущен следующим, последний — одним из корней."""
    now = datetime.now(timezone.utc)
    for c in chain:
        if not (c.not_valid_before_utc <= now <= c.not_valid_after_utc):
            raise IapError("iap_invalid", "Сертификат подписи Apple просрочен")
    for child, parent in zip(chain, chain[1:]):
        try:
            child.verify_directly_issued_by(parent)
        except Exception as e:
            raise IapError("iap_invalid", "Цепочка сертификатов подписи не сходится") from e
    last = chain[-1]
    for root in roots:
        try:
            if last == root or last.verify_directly_issued_by(root) is None:
                return
        except Exception:
            continue
    raise IapError("iap_invalid", "Подпись не от Apple (корневой сертификат не совпал)")


def verify_jws(token: str) -> dict:
    """Проверяет подпись JWS Apple и возвращает payload. Любая проблема → IapError(iap_invalid)."""
    if not is_configured():
        raise IapError("iap_not_configured", "Проверка App Store не настроена на сервере", 503)
    try:
        header = jwt.get_unverified_header(token)
        if header.get("alg") != "ES256":
            raise IapError("iap_invalid", "Неверный алгоритм подписи")
        chain = [x509.load_der_x509_certificate(base64.b64decode(c)) for c in header.get("x5c") or []]
        if len(chain) < 2:
            raise IapError("iap_invalid", "Нет цепочки сертификатов")
        _check_chain(chain, _roots())
        return jwt.decode(token, key=chain[0].public_key(), algorithms=["ES256"],
                          options={"verify_exp": False, "verify_aud": False, "verify_iat": False,
                                   "verify_nbf": False})
    except IapError:
        raise
    except Exception as e:
        raise IapError("iap_invalid", "Подпись App Store не прошла проверку") from e


def _ms(v) -> datetime | None:
    return datetime.fromtimestamp(int(v) / 1000, tz=timezone.utc) if v else None


def state_from_transaction(tx: dict, renewal: dict | None = None, *, forced: str | None = None) -> StoreState:
    """JWSTransactionDecodedPayload (+ JWSRenewalInfoDecodedPayload) → StoreState."""
    if tx.get("bundleId") != settings.apple_bundle_id:
        raise IapError("iap_invalid", "Покупка из другого приложения")
    product = tx.get("productId") or ""
    if product not in PRODUCTS:
        raise IapError("iap_invalid", "Это не подписка ИИ")
    expires = _ms(tx.get("expiresDate"))
    now = datetime.now(timezone.utc)
    auto = bool(renewal and renewal.get("autoRenewStatus") == 1)
    if tx.get("revocationDate"):
        status = "refunded"
    elif expires and expires > now:
        status = "active" if (auto or renewal is None) else "canceled"
    elif renewal and renewal.get("gracePeriodExpiresDate") and _ms(renewal["gracePeriodExpiresDate"]) > now:
        status, expires = "grace", _ms(renewal["gracePeriodExpiresDate"])
    else:
        status = "expired"
    if forced == "grace":
        # льготный период: Apple ещё пробует списать — доступ до gracePeriodExpiresDate (или до 16 дней после срока)
        expires = _ms((renewal or {}).get("gracePeriodExpiresDate")) or (expires + timedelta(days=16) if expires else None)
    if forced:
        status = forced
    return StoreState(platform="apple", store_ref=str(tx.get("originalTransactionId") or tx.get("transactionId")),
                      product_id=product, status=status, expires_at=expires, auto_renew=auto and status == "active",
                      tx_id=str(tx.get("transactionId") or ""), purchased_at=_ms(tx.get("purchaseDate")))


def check_signed_transaction(jws: str) -> StoreState:
    return state_from_transaction(verify_jws(jws))


# ---------- App Store Server API (необязательно) ----------
def _api_configured() -> bool:
    return bool(settings.apple_issuer_id and settings.apple_key_id and settings.apple_private_key_file)


def api_token() -> str:
    """JWT для App Store Server API (ES256, живёт 5 минут)."""
    key = serialization.load_pem_private_key(Path(settings.apple_private_key_file).read_bytes(), password=None)
    now = int(time.time())
    return jwt.encode({"iss": settings.apple_issuer_id, "iat": now, "exp": now + 300, "aud": "appstoreconnect-v1",
                       "bid": settings.apple_bundle_id}, key, algorithm="ES256",
                      headers={"kid": settings.apple_key_id, "typ": "JWT"})


async def fetch_status(original_tx_id: str) -> StoreState | None:
    """Свежий статус подписки из Server API (`/inApps/v1/subscriptions/{id}`). Нет ключей/сбой → None
    (тогда остаёмся при данных из подписанной транзакции — она уже проверена)."""
    if not _api_configured():
        return None
    host = "api.storekit-sandbox.itunes.apple.com" if settings.apple_environment == "sandbox" else "api.storekit.itunes.apple.com"
    try:
        async with httpx.AsyncClient(timeout=20, transport=_transport) as c:
            r = await c.get(f"https://{host}/inApps/v1/subscriptions/{original_tx_id}",
                            headers={"Authorization": f"Bearer {api_token()}"})
        if r.status_code != 200:
            log.warning("App Store Server API %s", r.status_code)
            return None
        for group in r.json().get("data") or []:
            for last in group.get("lastTransactions") or []:
                if str(last.get("originalTransactionId")) == str(original_tx_id):
                    tx = verify_jws(last["signedTransactionInfo"])
                    renewal = verify_jws(last["signedRenewalInfo"]) if last.get("signedRenewalInfo") else None
                    return state_from_transaction(tx, renewal)
    except (httpx.HTTPError, IapError, ValueError, OSError) as e:
        log.warning("App Store fetch_status failed: %s", type(e).__name__)
    return None


# ---------- серверные уведомления v2 ----------
def parse_notification(signed_payload: str) -> tuple[str, str, str, StoreState | None]:
    """→ (notificationUUID, notificationType, subtype, StoreState | None)."""
    p = verify_jws(signed_payload)
    data = p.get("data") or {}
    if data.get("bundleId") and data["bundleId"] != settings.apple_bundle_id:
        raise IapError("iap_invalid", "Уведомление для другого приложения")
    ntype, sub = p.get("notificationType") or "", p.get("subtype") or ""
    state = None
    if data.get("signedTransactionInfo"):
        tx = verify_jws(data["signedTransactionInfo"])
        renewal = verify_jws(data["signedRenewalInfo"]) if data.get("signedRenewalInfo") else None
        forced = None
        if ntype in ("REFUND", "REVOKE"):
            forced = "refunded"
        elif ntype in ("EXPIRED", "GRACE_PERIOD_EXPIRED"):
            forced = "expired"
        elif ntype == "DID_FAIL_TO_RENEW" and sub == "GRACE_PERIOD":
            forced = "grace"
        state = state_from_transaction(tx, renewal, forced=forced)
    return str(p.get("notificationUUID") or ""), ntype, sub, state

