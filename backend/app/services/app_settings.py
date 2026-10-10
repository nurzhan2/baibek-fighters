"""Настройки зала (таблица settings, key/value JSON) с значениями по умолчанию из ТЗ."""
from typing import Any

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import AppSetting

DEFAULTS: dict[str, Any] = {
    # бренд (s9: всё про зал — только из админки, приложение строит тему от акцента)
    "gym_name": "BAIBEK FIGHTERS",
    "logo_url": "",
    "brand_accent": "#51D33A",
    # контакты и часы работы
    "address": "",
    "address_kk": "",
    "map_url": "",  # ссылка 2GIS / Google Maps
    "geo_lat": "",
    "geo_lng": "",
    "phones": [],
    "whatsapp": "",
    "instagram": "",
    "telegram": "",
    "work_hours": ["", "", "", "", "", "", ""],  # Пн…Вс, «07:00–22:00», пусто = выходной
    "work_hours_note": "",
    # реквизиты (чеки, оферта, политика)
    "legal_form": "ИП",
    "legal_name": "",
    "bin": "",
    "bank_name": "",
    "iban": "",
    "bik": "",
    "legal_address": "",
    # тексты зала (простая разметка: # заголовок, - список, **жирный**)
    "about_text": "",
    "about_text_kk": "",
    "rules_text": "",
    "rules_text_kk": "",
    "offer_text": "",
    "offer_text_kk": "",
    "privacy_text": "",
    "privacy_text_kk": "",
    # CMS приложения
    "photo_slots": {},  # слот → /uploads/...
    "app_strings": {},  # ключ строки → {"ru": …, "kk": …}
    "notif_templates": {},  # kind → {"title": …, "body": …}
    "config_refresh_minutes": 15,
    "ai_price_monthly": 2490,  # только отображение: продаётся через App Store / Google Play
    "ai_price_yearly": 19900,
    # напоминания (ТЗ 4.5)
    "remind_low_visits": 2,
    "remind_days_before_end": 3,
    "remind_before_class_hours": 2,
    "remind_inactive_days": 7,
    # стрик (ТЗ 4.6)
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
