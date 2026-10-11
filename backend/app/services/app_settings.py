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
    "email": "",  # для политики конфиденциальности и обращений по персональным данным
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
    "terms_text": "",
    "terms_text_kk": "",
    # минимальные версии приложений (s15): ниже — экран «Обновите приложение»; пусто = без ограничений
    "min_app_version": "",
    "min_staff_version": "",
    "update_url_android": "",
    "update_url_ios": "",
    # сайт зала (s16): ссылки на сторы (пусто — «скоро»; если пусто, берём ссылки обновления выше), описание
    # для поисковиков и героя, фото сайта (слот → /uploads/...)
    "site_app_store_url": "",
    "site_google_play_url": "",
    "site_description": "",
    "site_description_kk": "",
    "site_photos": {},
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
    # s18: подарочные абонементы — сколько дней получатель может активировать код; оценка тренировки — через
    # сколько минут после отметки показывать карточку «Как прошла тренировка?»
    "gift_activation_days": 90,
    "rating_delay_minutes": 60,
    # рефералы
    "referral_friend_discount_percent": 10,
    "referral_referrer_bonus_visits": 2,
    # Telegram-бот (s17): время ежедневного отчёта (Asia/Almaty) и дата последней отправки (служебное)
    "tg_report_time": "22:00",
    "tg_report_last": "",
    # ИИ (этап s3)
    "ai_enabled": False,
    "ai_daily_limit": 20,
    # платный ИИ (s12)
    "ai_free_food_photos": 3,  # пробные анализы фото еды без подписки (на аккаунт, один раз)
    "ai_plans_per_week": 3,  # планов тренировок и планов питания в неделю на аккаунт (каждого вида)
    "ai_usd_kzt": 500,  # курс для расчёта расхода ИИ в тенге
    "ai_store_fee_percent": 15,  # комиссия сторов с подписки — для «чистого» дохода в аналитике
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
