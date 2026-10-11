"""Конфиг зала и приложения (CMS), новости, тренажёры, уведомления, устройства, рефералы, пробное занятие, вес."""
import datetime as dt
from datetime import date

from fastapi import APIRouter, Depends, Request, Response
from pydantic import BaseModel, Field
from sqlalchemy import func, select, update
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.db import get_session
from app.deps import api_error, current_user, own_profile
from app.models import (DeviceToken, Equipment, News, Notification, Referral, Section, User, WeightLog)
from app.services import app_config, app_settings, referrals, trials
from app.timeutil import local_today, now_utc

router = APIRouter(tags=["content"])


# ---------- конфиг (без авторизации: нужен до входа — название, цвета, лого) ----------
@router.get("/config")
async def public_config(session: AsyncSession = Depends(get_session)):
    """Старый формат (до s9) — для уже установленных сборок. Новые читают `/app/config`."""
    return app_config.legacy_config(await app_config.build(session))


async def app_config_endpoint(request: Request, response: Response, session: AsyncSession = Depends(get_session)):
    """Бренд + фото-слоты + тексты + версия. ETag = версия: если не менялось — 304 без тела."""
    doc = await app_config.build(session)
    etag = f'"{doc["version"]}"'
    # приложение каждый раз переспрашивает сервер, но качает тело только после правок в админке
    headers = {"ETag": etag, "Cache-Control": "no-cache"}
    if etag in [t.strip() for t in request.headers.get("if-none-match", "").split(",")]:
        return Response(status_code=304, headers=headers)
    response.headers.update(headers)
    return doc


router.add_api_route("/app/config", app_config_endpoint, methods=["GET"])


# ---------- новости и баннеры ----------
def published_news():
    now = now_utc()
    return select(News).where(
        News.active.is_(True), (News.starts_at.is_(None)) | (News.starts_at <= now),
        (News.ends_at.is_(None)) | (News.ends_at >= now)).order_by(
        (News.kind == "banner").desc(), News.sort, News.id.desc())


def news_dict(n: News) -> dict:
    return {"id": n.id, "kind": n.kind, "title": n.title, "title_kk": n.title_kk, "body": n.body, "body_kk": n.body_kk,
            "image_url": n.image_url, "link_url": n.link_url, "button_label": n.button_label,
            "button_label_kk": n.button_label_kk,
            "starts_at": n.starts_at.isoformat() if n.starts_at else None,
            "created_at": n.created_at.isoformat() if n.created_at else None}


@router.get("/news")
async def list_news(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    rows = (await session.execute(published_news())).scalars().all()
    return {"items": [news_dict(n) for n in rows]}


# ---------- тренажёры и инвентарь (для ИИ-планов и экрана зала) ----------
@router.get("/equipment")
async def list_equipment(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    rows = (await session.execute(select(Equipment).where(Equipment.active.is_(True))
            .order_by(Equipment.sort, Equipment.id))).scalars().all()
    return {"items": [{"id": e.id, "name": e.name, "name_kk": e.name_kk, "photo_url": e.photo_url,
                       "quantity": e.quantity, "muscle_group": e.muscle_group} for e in rows]}


# ---------- уведомления ----------
def notif_dict(n: Notification) -> dict:
    return {"id": n.id, "kind": n.kind, "title": n.title, "body": n.body, "data": n.data or {},
            "profile_id": n.profile_id, "read": n.read_at is not None, "created_at": n.created_at.isoformat()}


@router.get("/notifications")
async def list_notifications(limit: int = 50, offset: int = 0, user: User = Depends(current_user),
                             session: AsyncSession = Depends(get_session)):
    rows = (await session.execute(select(Notification).where(Notification.user_id == user.id)
            .order_by(Notification.id.desc()).limit(min(limit, 200)).offset(offset))).scalars().all()
    unread = (await session.execute(select(func.count()).select_from(Notification).where(
        Notification.user_id == user.id, Notification.read_at.is_(None)))).scalar_one()
    return {"unread": unread, "items": [notif_dict(n) for n in rows]}


@router.post("/notifications/read-all")
async def read_all(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    await session.execute(update(Notification).where(
        Notification.user_id == user.id, Notification.read_at.is_(None)).values(read_at=now_utc()))
    await session.commit()
    return {"ok": True}


@router.post("/notifications/{notification_id}/read")
async def read_one(notification_id: int, user: User = Depends(current_user),
                   session: AsyncSession = Depends(get_session)):
    n = await session.get(Notification, notification_id)
    if n is None or n.user_id != user.id:
        raise api_error(404, "notification_not_found", "Уведомление не найдено")
    n.read_at = n.read_at or now_utc()
    await session.commit()
    return notif_dict(n)


class DeviceBody(BaseModel):
    token: str = Field(min_length=10, max_length=400)
    platform: str = Field("android", pattern="^(android|ios|web)$")


@router.post("/devices", status_code=201)
async def register_device(body: DeviceBody, user: User = Depends(current_user),
                          session: AsyncSession = Depends(get_session)):
    """FCM-токен: если он уже был у другого аккаунта на этом телефоне — переезжает к текущему."""
    stmt = pg_insert(DeviceToken).values(user_id=user.id, token=body.token, platform=body.platform)
    await session.execute(stmt.on_conflict_do_update(
        index_elements=[DeviceToken.token], set_={"user_id": user.id, "platform": body.platform}))
    await session.commit()
    return {"ok": True}


@router.delete("/devices/{token}")
async def unregister_device(token: str, user: User = Depends(current_user),
                            session: AsyncSession = Depends(get_session)):
    row = (await session.execute(select(DeviceToken).where(
        DeviceToken.token == token, DeviceToken.user_id == user.id))).scalar_one_or_none()
    if row:
        await session.delete(row)
        await session.commit()
    return {"ok": True}


# ---------- рефералы ----------
@router.get("/referral")
async def my_referral(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    cfg = await app_settings.get_all(session)
    rows = (await session.execute(select(Referral).where(Referral.referrer_user_id == user.id))).scalars().all()
    mine = (await session.execute(select(Referral).where(Referral.referred_user_id == user.id))).scalar_one_or_none()
    return {
        "code": user.referral_code, "invited": len(rows),
        "rewarded": sum(1 for r in rows if r.status == "rewarded"),
        "bonus_visits_earned": sum(r.bonus_visits for r in rows if r.status == "rewarded"),
        "friend_discount_percent": cfg["referral_friend_discount_percent"],
        "referrer_bonus_visits": cfg["referral_referrer_bonus_visits"],
        "applied_code": mine is not None, "pending_bonus_visits": user.bonus_visits,
    }


class ReferralApply(BaseModel):
    code: str


@router.post("/referral/apply")
async def apply_referral(body: ReferralApply, user: User = Depends(current_user),
                         session: AsyncSession = Depends(get_session)):
    ref = await referrals.apply_code(session, user, body.code)
    if ref is None:
        raise api_error(400, "referral_invalid", "Код не найден или уже использован")
    await session.commit()
    return {"ok": True, "discount_percent": user.discount_percent}


# ---------- пробное занятие ----------
class TrialBody(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    phone: str | None = None
    section_id: int | None = None
    comment: str = Field("", max_length=300)


@router.post("/trial-requests", status_code=201)
async def trial_request(body: TrialBody, user: User = Depends(current_user),
                        session: AsyncSession = Depends(get_session)):
    if body.section_id and await session.get(Section, body.section_id) is None:
        raise api_error(404, "section_not_found", "Секция не найдена")
    t = await trials.create(session, name=body.name, phone=body.phone or user.phone, section_id=body.section_id,
                            comment=body.comment, source="app", user_id=user.id, lang=user.lang)
    return {"id": t.id, "status": t.status}


# ---------- прогресс: вес и замеры ----------
class WeightBody(BaseModel):
    weight_kg: float = Field(ge=15, le=300)
    date: dt.date | None = None
    measurements: dict[str, float] | None = None  # chest, waist, hips, biceps …
    note: str = Field("", max_length=200)
    profile_id: int | None = None


class TargetBody(BaseModel):
    target_weight_kg: float | None = Field(None, ge=15, le=300)
    target_date: date | None = None
    weight_class: str | None = Field(None, max_length=32)
    profile_id: int | None = None


def weight_dict(w: WeightLog) -> dict:
    return {"id": w.id, "date": w.date.isoformat(), "weight_kg": w.weight_kg,
            "measurements": w.measurements or {}, "note": w.note}


@router.get("/progress/weight")
async def weight_history(profile_id: int | None = None, user: User = Depends(current_user),
                         session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, profile_id)
    rows = (await session.execute(select(WeightLog).where(WeightLog.profile_id == p.id)
            .order_by(WeightLog.date, WeightLog.id))).scalars().all()
    return {"items": [weight_dict(w) for w in rows], "target_weight_kg": p.target_weight_kg,
            "target_date": p.target_date.isoformat() if p.target_date else None,
            "weight_class": p.weight_class}


@router.post("/progress/weight", status_code=201)
async def add_weight(body: WeightBody, user: User = Depends(current_user),
                     session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, body.profile_id)
    w = WeightLog(profile_id=p.id, date=body.date or local_today(), weight_kg=body.weight_kg,
                  measurements=body.measurements, note=body.note)
    session.add(w)
    p.weight_kg = body.weight_kg  # текущий вес в профиле всегда актуальный
    await session.commit()
    return weight_dict(w)


@router.delete("/progress/weight/{log_id}")
async def delete_weight(log_id: int, user: User = Depends(current_user),
                        session: AsyncSession = Depends(get_session)):
    w = await session.get(WeightLog, log_id)
    if w is None:
        raise api_error(404, "not_found", "Запись не найдена")
    await own_profile(session, user, w.profile_id)  # проверка владельца
    await session.delete(w)
    await session.commit()
    return {"ok": True}


@router.put("/progress/target")
async def set_target(body: TargetBody, user: User = Depends(current_user),
                     session: AsyncSession = Depends(get_session)):
    """Целевой вес и дата турнира. Мягкая подводка: больше ~1 кг в неделю не рекомендуем."""
    p = await own_profile(session, user, body.profile_id)
    p.target_weight_kg, p.target_date, p.weight_class = body.target_weight_kg, body.target_date, body.weight_class
    warning = None
    if p.target_weight_kg and p.target_date and p.weight_kg:
        weeks = max((p.target_date - local_today()).days / 7, 0.1)
        per_week = (p.weight_kg - p.target_weight_kg) / weeks
        if per_week > 1.0:
            warning = ("Слишком быстрый темп: безопасно терять до ~1 кг в неделю. "
                       "Обсудите план с тренером и сдвиньте дату или цель.")
    await session.commit()
    return {"target_weight_kg": p.target_weight_kg, "target_date": p.target_date.isoformat() if p.target_date else None,
            "weight_class": p.weight_class, "warning": warning}
