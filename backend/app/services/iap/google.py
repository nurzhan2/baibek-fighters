"""Google Play Developer API: проверка подписки по purchase token (subscriptionsv2) и подтверждение покупки.
Ключ сервисного аккаунта — в `GOOGLE_PLAY_SERVICE_ACCOUNT_FILE` (что получить — docs/OWNER_TODO.md)."""
import asyncio
import logging
import time
from datetime import datetime, timezone

import httpx

from app.config import settings
from app.services.iap.types import PRODUCTS, IapError, StoreState

log = logging.getLogger("iap")

API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"

# для тестов: подмена транспорта httpx и получения OAuth-токена
_transport: httpx.AsyncBaseTransport | None = None
_token_cache: tuple[str, float] | None = None


def is_configured() -> bool:
    return bool(settings.google_play_service_account_file.strip())


def _fetch_token_sync() -> tuple[str, float]:
    from google.auth.transport.requests import Request
    from google.oauth2 import service_account

    creds = service_account.Credentials.from_service_account_file(
        settings.google_play_service_account_file, scopes=[SCOPE])
    creds.refresh(Request())
    # expiry у google-auth — naive UTC
    return creds.token, creds.expiry.replace(tzinfo=timezone.utc).timestamp()


async def _access_token() -> str:
    global _token_cache
    if not is_configured():
        raise IapError("iap_not_configured", "Проверка Google Play не настроена на сервере", 503)
    if _token_cache and _token_cache[1] - 60 > time.time():
        return _token_cache[0]
    try:
        _token_cache = await asyncio.to_thread(_fetch_token_sync)
    except Exception as e:  # битый файл ключа, нет сети, отозванный ключ
        log.warning("Google OAuth failed: %s", type(e).__name__)
        raise IapError("iap_store_error", "Не удалось авторизоваться в Google Play", 502) from e
    return _token_cache[0]


def _dt(v: str | None) -> datetime | None:
    if not v:
        return None
    return datetime.fromisoformat(v.replace("Z", "+00:00"))


async def fetch_subscription(token: str) -> dict:
    """Сырой ответ `purchases.subscriptionsv2.get`. 400/404 от Google = такой покупки нет."""
    access = await _access_token()
    url = f"{API}/{settings.google_play_package}/purchases/subscriptionsv2/tokens/{token}"
    try:
        async with httpx.AsyncClient(timeout=20, transport=_transport) as c:
            r = await c.get(url, headers={"Authorization": f"Bearer {access}"})
    except httpx.HTTPError as e:
        raise IapError("iap_store_error", "Google Play недоступен, попробуйте позже", 502) from e
    if r.status_code in (400, 404, 410):
        raise IapError("iap_invalid", "Google Play не знает такой покупки")
    if r.status_code >= 400:
        log.warning("Google Play API %s", r.status_code)
        raise IapError("iap_store_error", "Google Play вернул ошибку, попробуйте позже", 502)
    return r.json()


async def acknowledge(product_id: str, token: str) -> None:
    """Без подтверждения в течение 3 суток Google возвращает деньги покупателю."""
    access = await _access_token()
    url = f"{API}/{settings.google_play_package}/purchases/subscriptions/{product_id}/tokens/{token}:acknowledge"
    try:
        async with httpx.AsyncClient(timeout=20, transport=_transport) as c:
            r = await c.post(url, json={}, headers={"Authorization": f"Bearer {access}"})
    except httpx.HTTPError as e:
        raise IapError("iap_store_error", "Google Play недоступен, попробуйте позже", 502) from e
    if r.status_code >= 400 and r.status_code != 409:  # 409 — уже подтверждена
        log.warning("Google acknowledge %s", r.status_code)
        raise IapError("iap_store_error", "Не удалось подтвердить покупку в Google Play", 502)


STATE_MAP = {
    "SUBSCRIPTION_STATE_ACTIVE": "active",
    "SUBSCRIPTION_STATE_CANCELED": "canceled",  # отключено автопродление, но оплаченный срок ещё идёт
    "SUBSCRIPTION_STATE_IN_GRACE_PERIOD": "grace",  # платёж не прошёл, Google ещё пробует — доступ сохраняем
    "SUBSCRIPTION_STATE_ON_HOLD": "expired",
    "SUBSCRIPTION_STATE_PAUSED": "expired",
    "SUBSCRIPTION_STATE_EXPIRED": "expired",
    "SUBSCRIPTION_STATE_PENDING": "pending",
}


def parse(token: str, resp: dict, *, revoked: bool = False) -> StoreState:
    """Ответ subscriptionsv2 → StoreState. Срок и статус всегда из ответа Google, не от приложения."""
    items = resp.get("lineItems") or []
    if not items:
        raise IapError("iap_invalid", "В покупке нет позиций")
    item = max(items, key=lambda i: i.get("expiryTime") or "")
    product = item.get("productId") or ""
    if product not in PRODUCTS:
        raise IapError("iap_invalid", "Это не подписка ИИ")
    status = STATE_MAP.get(resp.get("subscriptionState", ""), "expired")
    expires = _dt(item.get("expiryTime"))
    if status in ("active", "canceled", "grace") and expires and expires <= datetime.now(timezone.utc):
        status = "expired"
    if revoked:
        status = "refunded"
    plan = item.get("autoRenewingPlan") or {}
    return StoreState(
        platform="google", store_ref=token, product_id=product, status=status, expires_at=expires,
        auto_renew=bool(plan.get("autoRenewEnabled", False)) and status in ("active", "grace"),
        tx_id=item.get("latestSuccessfulOrderId") or resp.get("latestOrderId"),
        purchased_at=_dt(resp.get("startTime")),
        needs_ack=resp.get("acknowledgementState") == "ACKNOWLEDGEMENT_STATE_PENDING")


async def check(token: str, *, revoked: bool = False) -> StoreState:
    """Полная проверка: запрос к Google → разбор → подтверждение покупки (если ещё не подтверждена)."""
    state = parse(token, await fetch_subscription(token), revoked=revoked)
    if state.needs_ack and state.status in ("active", "grace", "canceled"):
        await acknowledge(state.product_id, token)
        state.needs_ack = False
    return state
