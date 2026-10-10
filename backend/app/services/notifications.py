"""Лента уведомлений + FCM-пуши. Без ключа сервисного аккаунта пуши не уходят,
уведомление остаётся только в ленте приложения."""
import json
import logging
import time
from pathlib import Path

import httpx
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.models import DeviceToken, Notification, User

log = logging.getLogger("push")

_creds = None
_project_id: str | None = None


def push_configured() -> bool:
    return bool(settings.fcm_service_account_file) and Path(settings.fcm_service_account_file).exists()


def _access_token() -> tuple[str, str]:
    """OAuth-токен для FCM HTTP v1 из сервисного аккаунта (google-auth кеширует токен)."""
    global _creds, _project_id
    from google.auth.transport.requests import Request
    from google.oauth2 import service_account
    if _creds is None:
        _creds = service_account.Credentials.from_service_account_file(
            settings.fcm_service_account_file,
            scopes=["https://www.googleapis.com/auth/firebase.messaging"])
        _project_id = json.loads(Path(settings.fcm_service_account_file).read_text())["project_id"]
    if not _creds.valid or (_creds.expiry and _creds.expiry.timestamp() - time.time() < 60):
        _creds.refresh(Request())
    return _creds.token, _project_id or ""


async def send_push(session: AsyncSession, user_id: int, title: str, body: str, data: dict | None = None) -> bool:
    if not push_configured():
        return False
    tokens = (await session.execute(select(DeviceToken).where(DeviceToken.user_id == user_id))).scalars().all()
    if not tokens:
        return False
    try:
        access, project = _access_token()
    except Exception:  # битый ключ не должен ронять бизнес-логику
        log.exception("FCM: не удалось получить токен")
        return False
    sent = False
    async with httpx.AsyncClient(timeout=10) as client:
        for t in tokens:
            payload = {"message": {
                "token": t.token, "notification": {"title": title, "body": body},
                "data": {k: str(v) for k, v in (data or {}).items()},
            }}
            try:
                resp = await client.post(
                    f"https://fcm.googleapis.com/v1/projects/{project}/messages:send",
                    headers={"Authorization": f"Bearer {access}"}, json=payload)
            except httpx.HTTPError:
                # таймаут/обрыв FCM: пуш потерян, но отметка посещения и ночной пересчёт должны дойти до commit
                log.warning("FCM: сеть недоступна, пуш пропущен")
                continue
            if resp.status_code == 200:
                sent = True
            elif resp.status_code in (400, 404) and "UNREGISTERED" in resp.text:
                await session.delete(t)  # токен устарел
            else:
                log.warning("FCM %s: %s", resp.status_code, resp.text[:200])
    return sent


async def notify(
    session: AsyncSession, user_id: int, kind: str, title: str, body: str = "", *,
    profile_id: int | None = None, data: dict | None = None, dedupe: str | None = None,
) -> Notification | None:
    """Создаёт запись в ленте и пытается отправить пуш. dedupe — ключ против дублей."""
    if dedupe is not None:
        exists = (await session.execute(select(Notification.id).where(
            Notification.user_id == user_id, Notification.dedupe_key == dedupe))).first()
        if exists:
            return None
    user = await session.get(User, user_id)
    if user is None or user.deleted_at is not None:
        return None
    n = Notification(user_id=user_id, profile_id=profile_id, kind=kind, title=title, body=body,
                     data=data, dedupe_key=dedupe)
    session.add(n)
    await session.flush()
    if user.push_enabled:
        n.push_sent = await send_push(session, user_id, title, body, {"kind": kind, **(data or {})})
    return n
