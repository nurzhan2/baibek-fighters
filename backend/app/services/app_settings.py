"""Настройки зала (таблица settings, key/value JSON) с значениями по умолчанию из ТЗ."""
from typing import Any

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import AppSetting

DEFAULTS: dict[str, Any] = {
    # брендинг и контакты
    "gym_name": "BAIBEK FIGHTERS",
    "logo_url": "",
    "color_primary": "#E10600",
    "color_accent": "#F5B301",
    "color_bg": "#0B0B0D",
    "contact_phone": "",
    "contact_address": "",
    "contact_instagram": "",
    "about_text": "",
    # напоминания (ТЗ 4.5)
    "remind_low_visits": 2,
    "remind_days_before_end": 3,
    "remind_before_class_hours": 2,
    "remind_inactive_days": 7,
    # стрик (ТЗ 4.6)
    "streak_freezes_per_month": 2,
    "weekly_streak_norm": 2,
    # записи
    "booking_cancel_hours": 2,
    "booking_days_ahead": 14,
    # абонементы
    "carry_over_visits": False,
    # рефералы
    "referral_friend_discount_percent": 10,
    "referral_referrer_bonus_visits": 2,
    # пояса: суммарное число тренировок для каждого уровня
    "belts": [
        {"code": "white", "name": "Белый", "name_kk": "Ақ", "visits": 0},
        {"code": "yellow", "name": "Жёлтый", "name_kk": "Сары", "visits": 10},
        {"code": "orange", "name": "Оранжевый", "name_kk": "Қызғылт сары", "visits": 30},
        {"code": "green", "name": "Зелёный", "name_kk": "Жасыл", "visits": 60},
        {"code": "blue", "name": "Синий", "name_kk": "Көк", "visits": 100},
        {"code": "brown", "name": "Коричневый", "name_kk": "Қоңыр", "visits": 175},
        {"code": "black", "name": "Чёрный", "name_kk": "Қара", "visits": 300},
    ],
    # ИИ (этап s3)
    "ai_enabled": False,
    "ai_daily_limit": 20,
}

# какие ключи видны мобильному приложению без авторизации
PUBLIC_KEYS = [
    "gym_name", "logo_url", "color_primary", "color_accent", "color_bg", "contact_phone",
    "contact_address", "contact_instagram", "about_text", "booking_cancel_hours", "ai_enabled",
    "weekly_streak_norm", "streak_freezes_per_month", "belts",
]


async def get_all(session: AsyncSession) -> dict[str, Any]:
    rows = (await session.execute(select(AppSetting))).scalars().all()
    result = dict(DEFAULTS)
    result.update({r.key: r.value for r in rows})
    return result


async def get(session: AsyncSession, key: str) -> Any:
    row = await session.get(AppSetting, key)
    return row.value if row is not None else DEFAULTS.get(key)


async def set_value(session: AsyncSession, key: str, value: Any) -> None:
    row = await session.get(AppSetting, key)
    if row is None:
        session.add(AppSetting(key=key, value=value))
    else:
        row.value = value
