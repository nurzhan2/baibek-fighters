"""Серверные уведомления сторов о подписке ИИ.
Подписки не доверяют содержимому уведомлений: Google — только purchase token, состояние перечитываем из Play API;
Apple — подпись JWS проверяется цепочкой до корня Apple."""
import base64
import hmac
import json
import logging

from fastapi import APIRouter, Depends, Query, Request
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.db import get_session
from app.deps import api_error
from app.services.iap import subscription
from app.services.iap.types import IapError

log = logging.getLogger("iap")
router = APIRouter(tags=["webhooks"])


def _fail(e: IapError):
    return api_error(e.status, e.code, e.message)


@router.post("/webhooks/google-play")
async def google_play(request: Request, token: str = Query(""), session: AsyncSession = Depends(get_session)):
    """Pub/Sub push (RTDN). Секрет в URL: `?token=IAP_WEBHOOK_TOKEN` — чужие запросы отбрасываем."""
    if not settings.iap_webhook_token or not hmac.compare_digest(token.encode(), settings.iap_webhook_token.encode()):
        raise api_error(401, "unauthorized", "Неверный токен")
    try:
        envelope = await request.json()
        message = envelope["message"]
        payload = json.loads(base64.b64decode(message["data"]))
    except (ValueError, KeyError, TypeError) as e:
        raise api_error(400, "bad_request", "Некорректное уведомление") from e
    if not isinstance(payload, dict) or payload.get("packageName", settings.google_play_package) != settings.google_play_package:
        return {"ok": True, "result": "ignored"}
    try:
        result = await subscription.handle_google(session, str(message.get("messageId") or ""), payload)
    except IapError as e:
        # 5xx заставляет Pub/Sub повторить доставку (стор временно недоступен); остальное — не повторяем
        if e.status >= 500:
            raise _fail(e)
        log.warning("google webhook rejected: %s", e.code)
        return {"ok": True, "result": e.code}
    return {"ok": True, "result": result}


@router.post("/webhooks/app-store")
async def app_store(request: Request, session: AsyncSession = Depends(get_session)):
    """App Store Server Notifications v2: `{"signedPayload": "<JWS>"}`. Подпись проверяет сам обработчик."""
    try:
        signed = (await request.json())["signedPayload"]
    except (ValueError, KeyError, TypeError) as e:
        raise api_error(400, "bad_request", "Некорректное уведомление") from e
    try:
        result = await subscription.handle_apple(session, signed)
    except IapError as e:
        if e.status >= 500:
            raise _fail(e)
        raise api_error(401 if e.code == "iap_invalid" else e.status, e.code, e.message)
    return {"ok": True, "result": result}

# публичные условия (/legal/*, /privacy, /terms, /offer) — на сайте, см. app/site/routes.py (s16)
