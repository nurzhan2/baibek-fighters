"""Выгрузка всех данных пользователя одним JSON («Профиль → Скачать мои данные»).
Права субъекта ПД: доступ к своим данным. Служебные поля (хеши, токены доступа) не выгружаем."""
from datetime import date, datetime, time
from typing import Any

from sqlalchemy import inspect, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import (AiChatMessage, AiPlan, Attendance, Booking, ClassRating, DeviceToken, FoodEntry, Membership,
                        Notification, Payment, Profile, Referral, StreakState, TrainerNote, TrialRequest, User,
                        UserAchievement, WeightLog)
from app.timeutil import now_utc

SKIP_COLUMNS = {"token_version", "external_id", "code_hash"}
# модель → колонка-владелец; по профилям пользователя / по самому пользователю
BY_PROFILE = (Membership, Payment, Attendance, Booking, StreakState, UserAchievement, WeightLog, ClassRating,
              TrainerNote, FoodEntry, AiPlan, AiChatMessage)
BY_USER = (Notification, TrialRequest)


def _val(v: Any) -> Any:
    if isinstance(v, (datetime, date, time)):
        return v.isoformat()
    return v


def row_dict(obj) -> dict:
    cols = inspect(obj.__class__).columns
    return {c.key: _val(getattr(obj, c.key)) for c in cols if c.key not in SKIP_COLUMNS}


async def export_user(session: AsyncSession, user: User) -> dict:
    profiles = (await session.execute(select(Profile).where(Profile.user_id == user.id).order_by(Profile.id))).scalars().all()
    pids = [p.id for p in profiles]
    out: dict[str, Any] = {
        "exported_at": now_utc().isoformat(),
        "account": row_dict(user),
        "profiles": [row_dict(p) for p in profiles],
    }
    for model in BY_PROFILE:
        rows = (await session.execute(select(model).where(model.profile_id.in_(pids or [0])))).scalars().all()
        out[model.__tablename__] = [row_dict(r) for r in rows]
    for model in BY_USER:
        rows = (await session.execute(select(model).where(model.user_id == user.id))).scalars().all()
        out[model.__tablename__] = [row_dict(r) for r in rows]
    refs = (await session.execute(select(Referral).where(
        (Referral.referrer_user_id == user.id) | (Referral.referred_user_id == user.id)))).scalars().all()
    out["referrals"] = [row_dict(r) for r in refs]
    devices = (await session.execute(select(DeviceToken).where(DeviceToken.user_id == user.id))).scalars().all()
    out["devices"] = [{"platform": getattr(d, "platform", None), "created_at": _val(getattr(d, "created_at", None))}
                      for d in devices]
    return out
