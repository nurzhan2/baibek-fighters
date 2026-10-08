"""Тонкая обёртка над OpenAI-совместимым /chat/completions. Весь остальной код ходит к ИИ только через
`complete()` — в тестах подменяется одной функцией, без сети."""
import json
import logging
import re

import httpx

from app.config import settings

log = logging.getLogger("ai")


class AiProviderError(Exception):
    """Любой сбой провайдера: сеть, 4xx/5xx, мусор вместо JSON."""


def is_configured() -> bool:
    return bool(settings.ai_api_key.strip())


async def complete(messages: list[dict], *, vision: bool = False, json_mode: bool = False,
                   max_tokens: int = 1800, temperature: float = 0.4) -> str:
    """Возвращает текст ответа модели. `messages` — формат OpenAI (content может быть списком с image_url)."""
    body: dict = {"model": settings.ai_vision_model if vision else settings.ai_model, "messages": messages,
                  "max_tokens": max_tokens, "temperature": temperature}
    if json_mode:
        body["response_format"] = {"type": "json_object"}
    url = settings.ai_base_url.rstrip("/") + "/chat/completions"
    try:
        async with httpx.AsyncClient(timeout=settings.ai_timeout_sec) as c:
            r = await c.post(url, json=body, headers={"Authorization": f"Bearer {settings.ai_api_key}"})
        r.raise_for_status()
        return r.json()["choices"][0]["message"]["content"] or ""
    except (httpx.HTTPError, KeyError, IndexError, ValueError) as e:
        # тело ответа в лог не пишем целиком: там может быть эхо запроса с данными клиента
        log.warning("AI provider error: %s", type(e).__name__)
        raise AiProviderError(str(e)[:200]) from e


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
