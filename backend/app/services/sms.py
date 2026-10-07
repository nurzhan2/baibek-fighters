"""Провайдер SMS. console — dev: код пишется в лог; mobizon — боевой (Mobizon.kz)."""
import logging

import httpx

from app.config import settings

log = logging.getLogger("sms")


async def send_sms(phone: str, text: str) -> None:
    if settings.sms_provider == "mobizon":
        # https://mobizon.kz/api — метод message/sendsmsmessage
        async with httpx.AsyncClient(timeout=10) as client:
            resp = await client.post(
                "https://api.mobizon.kz/service/message/sendsmsmessage",
                params={"output": "json", "api": "v1", "apiKey": settings.mobizon_api_key},
                data={"recipient": phone.lstrip("+"), "text": text, "from": settings.mobizon_sender},
            )
            resp.raise_for_status()
        return
    log.warning("SMS на %s: %s", phone, text)
