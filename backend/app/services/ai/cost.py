"""Стоимость запросов к ИИ: токены → микро-USD. Расход пишется в `ai_cost_log` и идёт в аналитику (расход vs доход)."""
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.models import AiCostLog

# USD за 1 млн токенов (вход, выход). Неизвестная модель — цены из env (AI_PRICE_IN_PER_M / AI_PRICE_OUT_PER_M).
PRICES: dict[str, tuple[float, float]] = {
    "gpt-4o-mini": (0.15, 0.60),
    "gpt-4o": (2.50, 10.00),
    "gpt-4.1-mini": (0.40, 1.60),
    "gpt-4.1": (2.00, 8.00),
    "gemini-2.5-flash-lite": (0.10, 0.40),
    "gemini-2.5-flash": (0.30, 2.50),
    "gemini-2.5-pro": (1.25, 10.00),
}


def price_for(model: str) -> tuple[float, float]:
    m = (model or "").lower()
    if m in PRICES:
        return PRICES[m]
    # «gpt-4o-2024-08-06», «models/gemini-2.5-flash» — берём самое длинное совпадение по началу/вхождению
    best = max((k for k in PRICES if k in m), key=len, default=None)
    return PRICES[best] if best else (settings.ai_price_in_per_m, settings.ai_price_out_per_m)


def cost_micro_usd(model: str, prompt_tokens: int, completion_tokens: int) -> int:
    """Цена за 1 млн токенов в USD == микро-USD за 1 токен, поэтому умножение даёт сразу микро-USD."""
    pin, pout = price_for(model)
    return round(prompt_tokens * pin + completion_tokens * pout)


def estimate_tokens(messages: list[dict], reply: str) -> tuple[int, int]:
    """Запасная оценка, если провайдер не прислал usage: ~3 символа на токен, картинка ~800 токенов."""
    chars = 0
    extra = 0
    for m in messages:
        c = m.get("content")
        if isinstance(c, str):
            chars += len(c)
        elif isinstance(c, list):
            for part in c:
                if part.get("type") == "text":
                    chars += len(part.get("text", ""))
                else:
                    extra += 800
    return chars // 3 + extra, max(len(reply) // 3, 1)


async def log_call(session: AsyncSession, *, user_id: int | None, kind: str, model: str, prompt_tokens: int,
                   completion_tokens: int, ok: bool = True, free: bool = False) -> AiCostLog:
    row = AiCostLog(user_id=user_id, kind=kind, model=model, prompt_tokens=prompt_tokens,
                    completion_tokens=completion_tokens, ok=ok, free=free,
                    cost_micro_usd=cost_micro_usd(model, prompt_tokens, completion_tokens) if ok else 0)
    session.add(row)
    await session.commit()
    return row


def micro_usd_to_kzt(micro: int | float, rate: float) -> int:
    return int(round(micro / 1_000_000 * rate))

