"""Тонкая обёртка над OpenAI-совместимым /chat/completions (OpenAI, Gemini через его OpenAI-совместимый endpoint,
OpenRouter…). Весь остальной код ходит к ИИ только через `complete()` — в тестах подменяется одной функцией, без сети."""
import asyncio
import contextvars
import json
import logging
import re
from dataclasses import dataclass

import httpx

from app.config import settings

log = logging.getLogger("ai")


class AiProviderError(Exception):
    """Любой сбой провайдера: сеть, 4xx/5xx, мусор вместо JSON."""


@dataclass
class Usage:
    model: str
    prompt_tokens: int
    completion_tokens: int


# usage последнего вызова в текущей задаче: complete() возвращает только текст (так её подменяют в тестах),
# а роутер забирает токены отсюда для журнала расходов
LAST_USAGE: contextvars.ContextVar[Usage | None] = contextvars.ContextVar("ai_last_usage", default=None)

# для тестов: подмена транспорта httpx (MockTransport), чтобы проверять ретраи без сети
_transport: httpx.AsyncBaseTransport | None = None


def is_configured() -> bool:
    return bool(settings.ai_api_key.strip())


def model_for(tier: str) -> str:
    """food — дешёвая vision-модель, plan — умнее (планы тренировок), chat — обычная."""
    return {"food": settings.ai_vision_model, "plan": settings.ai_plan_model}.get(tier, settings.ai_model)


def _retryable(status: int) -> bool:
    return status in (408, 409, 425, 429) or status >= 500


async def complete(messages: list[dict], *, vision: bool = False, json_mode: bool = False,
                   max_tokens: int = 1800, temperature: float = 0.4, tier: str | None = None) -> str:
    """Возвращает текст ответа модели. `messages` — формат OpenAI (content может быть списком с image_url).
    Таймаут и повторы (сеть, 429, 5xx) — по настройкам; 4xx кроме перечисленных не повторяем."""
    model = model_for(tier or ("food" if vision else "chat"))
    body: dict = {"model": model, "messages": messages, "max_tokens": max_tokens, "temperature": temperature}
    if json_mode:
        body["response_format"] = {"type": "json_object"}
    url = settings.ai_base_url.rstrip("/") + "/chat/completions"
    headers = {"Authorization": f"Bearer {settings.ai_api_key}"}
    attempts = max(settings.ai_retries, 0) + 1
    last: Exception | None = None
    for attempt in range(attempts):
        try:
            async with httpx.AsyncClient(timeout=settings.ai_timeout_sec, transport=_transport) as c:
                r = await c.post(url, json=body, headers=headers)
            if _retryable(r.status_code) and attempt + 1 < attempts:
                last = httpx.HTTPStatusError("retry", request=r.request, response=r)
            else:
                r.raise_for_status()
                data = r.json()
                u = data.get("usage") or {}
                LAST_USAGE.set(Usage(model, int(u.get("prompt_tokens") or 0), int(u.get("completion_tokens") or 0))
                               if u else None)
                return data["choices"][0]["message"]["content"] or ""
        except (httpx.TransportError, httpx.TimeoutException) as e:
            last = e
            if attempt + 1 >= attempts:
                break
        except (httpx.HTTPError, KeyError, IndexError, ValueError, AttributeError) as e:
            # тело ответа в лог не пишем целиком: там может быть эхо запроса с данными клиента
            log.warning("AI provider error: %s", type(e).__name__)
            raise AiProviderError(str(e)[:200]) from e
        await asyncio.sleep(settings.ai_retry_backoff_sec * (2 ** attempt))
    log.warning("AI provider error after %s attempts: %s", attempts, type(last).__name__)
    raise AiProviderError(str(last)[:200])


def take_usage() -> Usage | None:
    u = LAST_USAGE.get()
    LAST_USAGE.set(None)
    return u


def parse_json(text: str) -> dict:
    """Модели иногда оборачивают JSON в ```json … ``` или добавляют пояснение — вынимаем первый объект."""
    text = text.strip()
    text = re.sub(r"^```(?:json)?\s*|\s*```$", "", text)
    try:
        data = json.loads(text)
    except ValueError:
        start, end = text.find("{"), text.rfind("}")
        if start < 0 or end <= start:
            raise AiProviderError("Модель вернула не JSON")
        try:
            data = json.loads(text[start:end + 1])
        except ValueError as e:
            raise AiProviderError("Модель вернула не JSON") from e
    if not isinstance(data, dict):
        raise AiProviderError("Модель вернула не объект")
    return data
