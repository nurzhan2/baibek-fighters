"""Профиль, онбординг, дети, QR, главный экран, удаление аккаунта."""
from datetime import date, datetime, timedelta

from fastapi import APIRouter, Depends, File, UploadFile
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field, field_validator
from sqlalchemy import delete, func, or_, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.db import get_session
from app.deps import api_error, current_user, own_profile
from app.models import (AiChatMessage, AiPlan, Attendance, Booking, ClassRating, DeviceToken, FoodEntry, Gift, News,
                        Notification, Profile, StreakState, TournamentEntry, TournamentResult, TrainerNote, TrialRequest, User,
                        WeightLog)
from app.routers.schedule import booked_counts, slot_item
from app.security import QR_TTL_SECONDS, make_qr_token
from app.services import account_export, achievements, app_settings, birthdays, legal, ratings
from app.services.booking_cleanup import cancel_future_bookings
from app.services.memberships import effective_status, membership_dict, profile_memberships
from app.services.schedule import slot_start, slots_for_range
from app.services.streaks import recalculate, streak_dict
from app.services.uploads import remove_uploaded, save_image
from app.timeutil import local_now, local_today, now_utc, to_local, week_start

router = APIRouter(tags=["me"])


def profile_dict(p: Profile) -> dict:
    return {
        "id": p.id, "is_child": p.is_child, "name": p.name, "avatar_url": p.avatar_url,
        "birth_date": p.birth_date.isoformat() if p.birth_date else None, "gender": p.gender,
        "height_cm": p.height_cm, "weight_kg": p.weight_kg, "experience": p.experience, "goal": p.goal,
        "section_ids": list(p.section_ids or []),
        "target_weight_kg": p.target_weight_kg,
        "target_date": p.target_date.isoformat() if p.target_date else None,
        "weight_class": p.weight_class,
    }


def consent_ok(u: User) -> bool:
    """Согласие дано на актуальную версию документов (старые аккаунты до s15 подтверждают при следующем входе)."""
    return u.consent_version == legal.LEGAL_VERSION


def user_dict(u: User) -> dict:
    return {"id": u.id, "phone": u.phone, "lang": u.lang, "onboarded": u.onboarded,
            "push_enabled": u.push_enabled, "hide_from_leaderboard": u.hide_from_leaderboard,
            "referral_code": u.referral_code, "consent_ok": consent_ok(u), "legal_version": legal.LEGAL_VERSION}


class UserPatch(BaseModel):
    lang: str | None = Field(None, pattern="^(ru|kk)$")
    push_enabled: bool | None = None
    hide_from_leaderboard: bool | None = None


MAX_CHILDREN = 10


def _check_birth(v: date | None) -> date | None:
    """Дата рождения из будущего или из позапрошлого века ломает возраст и поздравления (s19)."""
    if v is not None and not (date(1920, 1, 1) <= v <= local_today()):
        raise ValueError("Проверьте дату рождения")
    return v


class ProfilePatch(BaseModel):
    name: str | None = Field(None, max_length=120)
    birth_date: date | None = None
    gender: str | None = Field(None, pattern="^(m|f)$")
    height_cm: int | None = Field(None, ge=50, le=250)
    weight_kg: float | None = Field(None, ge=15, le=300)
    experience: str | None = Field(None, pattern="^(newbie|1_3|3_plus|pro)$")
    goal: str | None = Field(None, pattern="^(lose_weight|get_fit|learn|compete)$")
    section_ids: list[int] | None = None

    _birth = field_validator("birth_date")(_check_birth)


class OnboardingBody(ProfilePatch):
    pass


class ChildBody(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    birth_date: date
    gender: str | None = Field(None, pattern="^(m|f)$")
    section_ids: list[int] = []
    parent_consent: bool = False  # «я родитель/законный представитель и даю согласие» — обязательно в проде

    _birth = field_validator("birth_date")(_check_birth)


def _apply(p: Profile, body: BaseModel) -> None:
    for k, v in body.model_dump(exclude_unset=True).items():
        setattr(p, k, v)


@router.get("/me")
async def get_me(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    profiles = (await session.execute(select(Profile).where(
        Profile.user_id == user.id, Profile.deleted_at.is_(None)).order_by(Profile.id))).scalars().all()
    return {"user": user_dict(user), "profiles": [profile_dict(p) for p in profiles],
            "discount_percent": user.discount_percent}


@router.patch("/me")
async def patch_me(body: UserPatch, user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    for k, v in body.model_dump(exclude_unset=True).items():
        if v is not None:
            setattr(user, k, v)
    await session.commit()
    return user_dict(user)


@router.patch("/me/profile")
async def patch_profile(body: ProfilePatch, profile_id: int | None = None, user: User = Depends(current_user),
                        session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, profile_id)
    _apply(p, body)
    await session.commit()
    return profile_dict(p)


@router.post("/me/onboarding")
async def onboarding(body: OnboardingBody, user: User = Depends(current_user),
                     session: AsyncSession = Depends(get_session)):
    """Все поля необязательны — онбординг можно пропустить (передать пустое тело)."""
    p = await own_profile(session, user, None)
    _apply(p, body)
    user.onboarded = True
    await session.commit()
    return {"user": user_dict(user), "profile": profile_dict(p)}


@router.post("/me/avatar")
async def upload_avatar(profile_id: int | None = None, file: UploadFile = File(...),
                        user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, profile_id)
    p.avatar_url = await save_image(file, "avatars")
    await session.commit()
    return profile_dict(p)


@router.get("/profiles")
async def list_profiles(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    return (await get_me(user, session))["profiles"]


@router.post("/profiles", status_code=201)
async def add_child(body: ChildBody, user: User = Depends(current_user),
                    session: AsyncSession = Depends(get_session)):
    if settings.consent_required and not body.parent_consent:
        raise api_error(422, "parent_consent_required", "Нужно согласие родителя или законного представителя")
    kids = (await session.execute(select(func.count()).select_from(Profile).where(
        Profile.user_id == user.id, Profile.is_child.is_(True), Profile.deleted_at.is_(None)))).scalar_one()
    if kids >= MAX_CHILDREN:
        raise api_error(409, "too_many_children", f"Можно добавить не больше {MAX_CHILDREN} детей")
    p = Profile(user_id=user.id, is_child=True, name=body.name, birth_date=body.birth_date,
                gender=body.gender, section_ids=body.section_ids,
                parent_consent_at=now_utc() if body.parent_consent else None)
    session.add(p)
    await session.commit()
    return profile_dict(p)


@router.patch("/profiles/{profile_id}")
async def patch_child(profile_id: int, body: ProfilePatch, user: User = Depends(current_user),
                      session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, profile_id)
    _apply(p, body)
    await session.commit()
    return profile_dict(p)


@router.delete("/profiles/{profile_id}")
async def delete_child(profile_id: int, user: User = Depends(current_user),
                       session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, profile_id)
    if not p.is_child:
        raise api_error(400, "cannot_delete_self", "Свой профиль удаляется вместе с аккаунтом")
    p.deleted_at = now_utc()
    p.name = "Удалён"
    await cancel_future_bookings(session, profile_ids=[p.id])  # иначе место в группе занято «призраком»
    await session.commit()
    return {"ok": True}


@router.get("/me/qr")
async def my_qr(profile_id: int | None = None, user: User = Depends(current_user),
                session: AsyncSession = Depends(get_session)):
    """Динамический QR: токен живёт 60 с, приложение обновляет его каждые 30 с."""
    p = await own_profile(session, user, profile_id)
    token, exp = make_qr_token(p.id)
    return {"token": token, "profile_id": p.id, "expires_at": datetime.fromtimestamp(exp, tz=now_utc().tzinfo).isoformat(),
            "ttl_seconds": QR_TTL_SECONDS, "refresh_in_seconds": 30}


@router.get("/home")
async def home(profile_id: int | None = None, user: User = Depends(current_user),
               session: AsyncSession = Depends(get_session)):
    """Всё для главного экрана одним запросом."""
    p = await own_profile(session, user, profile_id)
    today, now = local_today(), local_now()
    mems = await _sorted_memberships(session, p.id, today)
    main = mems[0] if mems else None

    state = await session.get(StreakState, p.id)
    if state is None or state.calculated_on != today:
        state = await recalculate(session, p.id, today)
        await session.commit()

    wk = week_start(today)
    days = {d for (d,) in (await session.execute(select(Attendance.date).where(
        Attendance.profile_id == p.id, Attendance.date >= wk, Attendance.date < wk + timedelta(days=7)))).all()}
    week = [{"date": (wk + timedelta(days=i)).isoformat(), "weekday": i,
             "trained": (wk + timedelta(days=i)) in days, "today": (wk + timedelta(days=i)) == today}
            for i in range(7)]

    next_class = await _next_class(session, p, mems, today, now)

    from app.routers.content import news_dict, published_news
    news = (await session.execute(published_news().limit(10))).scalars().all()
    unread = (await session.execute(select(func.count()).select_from(Notification).where(
        Notification.user_id == user.id, Notification.read_at.is_(None)))).scalar_one()
    total = await achievements.total_visits(session, p.id)
    return {
        "profile": profile_dict(p),
        "membership": membership_dict(main, today) if main else None,
        "memberships_count": len(mems),
        "streak": streak_dict(state),
        "week": week, "next_class": next_class,
        "news": [news_dict(n) for n in news],
        "unread_notifications": unread,
        "total_visits": total,
        # s18: праздничная карточка (только поздравление), «Как прошла тренировка?» через ~1 ч после отметки,
        # неактивированные подарки на номер клиента
        "birthday": await birthdays.home_card(session, user, p, today),
        "rate_prompt": await ratings.pending_prompt(session, p.id, now),
        "gifts_received": await _gifts_waiting(session, user, today),
    }


async def _sorted_memberships(session: AsyncSession, profile_id: int, today: date) -> list:
    """«Главный» абонемент первым: активный с ближайшим окончанием → без посещений → истёкший."""
    mems = await profile_memberships(session, profile_id)
    order = {"active": 0, "exhausted": 1, "expired": 2, "closed": 3}
    mems.sort(key=lambda m: (order[effective_status(m, today)], m.ends_on or date.max))
    return mems


async def _next_class(session: AsyncSession, p: Profile, mems: list, today: date, now: datetime) -> dict | None:
    sec_ids = sorted({s for m in mems if effective_status(m, today) == "active" for s in m.section_ids}
                     or set(p.section_ids or []))
    if not sec_ids:
        return None
    for slot, d, cancelled in await slots_for_range(session, today, today + timedelta(days=7), section_ids=sec_ids):
        if not cancelled and slot_start(slot, d) > now:
            counts = await booked_counts(session, [(slot.id, d)])
            item = slot_item(slot, d, False, counts.get((slot.id, d), 0))
            item["minutes_until"] = int((slot_start(slot, d) - now).total_seconds() // 60)
            return item
    return None


async def _gifts_waiting(session: AsyncSession, user: User, today: date) -> int:
    return (await session.execute(select(func.count()).select_from(Gift).where(
        Gift.recipient_phone == user.phone, Gift.status == "active", Gift.expires_on >= today,
        (Gift.buyer_user_id.is_(None)) | (Gift.buyer_user_id != user.id)))).scalar_one()


@router.get("/family")
async def family(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    """Семья (s18): все профили аккаунта на одном экране — абонемент, посещения, ближайшее занятие каждого."""
    today, now = local_today(), local_now()
    profiles = (await session.execute(select(Profile).where(Profile.user_id == user.id, Profile.deleted_at.is_(None))
                                      .order_by(Profile.is_child, Profile.id))).scalars().all()
    month_start = today.replace(day=1)
    items = []
    for p in profiles:
        mems = await _sorted_memberships(session, p.id, today)
        state = await session.get(StreakState, p.id)
        if state is None or state.calculated_on != today:
            state = await recalculate(session, p.id, today)
        last = (await session.execute(select(Attendance).where(Attendance.profile_id == p.id)
                                      .order_by(Attendance.checked_at.desc()).limit(1))).scalars().first()
        month = (await session.execute(select(func.count()).select_from(Attendance).where(
            Attendance.profile_id == p.id, Attendance.date >= month_start))).scalar_one()
        items.append({
            "profile": profile_dict(p),
            "membership": membership_dict(mems[0], today) if mems else None,
            "memberships_count": len(mems),
            "streak": streak_dict(state),
            "next_class": await _next_class(session, p, mems, today, now),
            "visits_month": month,
            "last_visit": None if last is None else {
                "date": last.date.isoformat(), "checked_at": to_local(last.checked_at).isoformat(),
                "section": {"id": last.section.id, "name": last.section.name, "color": last.section.color}},
            "checked_in_today": last is not None and last.date == today,
        })
    await session.commit()  # пересчитанный стрик
    return {"items": items}


class ConsentBody(BaseModel):
    version: str | None = None


@router.post("/me/consent")
async def give_consent(body: ConsentBody, user: User = Depends(current_user),
                       session: AsyncSession = Depends(get_session)):
    """Согласие на обработку ПД и пользовательское соглашение: время и версия документов сохраняются."""
    if body.version and body.version != legal.LEGAL_VERSION:
        raise api_error(409, "legal_version_changed", "Документы обновились, откройте их заново")
    user.consent_at, user.consent_version = now_utc(), legal.LEGAL_VERSION
    await session.commit()
    return {"ok": True, "legal_version": legal.LEGAL_VERSION}


@router.get("/me/export")
async def export_me(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    """Все данные пользователя файлом JSON (право на доступ к своим персональным данным)."""
    data = await account_export.export_user(session, user)
    return JSONResponse(data, headers={"Content-Disposition": 'attachment; filename="my-data.json"',
                                       "Cache-Control": "no-store"})


@router.delete("/me")
async def delete_account(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    """Удаление аккаунта (требование App Store): персональные данные стираются целиком,
    платежи и посещения остаются обезличенными для отчётности зала (см. docs/privacy-policy.md)."""
    profiles = (await session.execute(select(Profile).where(Profile.user_id == user.id))).scalars().all()
    pids = [p.id for p in profiles]
    for p in profiles:
        remove_uploaded(p.avatar_url)
        p.name, p.avatar_url, p.birth_date = "Удалён", None, None
        p.height_cm = p.weight_kg = p.target_weight_kg = None
        p.gender = p.experience = p.goal = p.weight_class = p.target_date = None
        p.section_ids = []
        p.deleted_at = now_utc()
    if pids:  # всё, что клиент вносил сам: замеры, дневник, ИИ-планы и чат, заметки тренера, комментарии
        for model in (WeightLog, FoodEntry, AiPlan, AiChatMessage, TrainerNote):
            await session.execute(delete(model).where(model.profile_id.in_(pids)))
        await session.execute(update(ClassRating).where(ClassRating.profile_id.in_(pids)).values(comment=""))
    if pids:  # s19: имя и фото бойца в результатах турниров, заметки к заявкам
        await session.execute(update(TournamentResult).where(TournamentResult.profile_id.in_(pids)).values(
            fighter_name="Удалён", photo_url=None))
        await session.execute(update(TournamentEntry).where(TournamentEntry.profile_id.in_(pids)).values(note="", weight_class=""))
    # подарки: полученные — без имени и телефона; купленные и ещё не оплаченные — отменяем, оплаченные остаются получателю
    await session.execute(update(Gift).where(or_(Gift.recipient_phone == user.phone, Gift.redeemed_profile_id.in_(pids or [0])),
                                            Gift.status != "active").values(recipient_name="Удалён", recipient_phone=""))
    await session.execute(update(Gift).where(Gift.buyer_user_id == user.id).values(message=""))
    await session.execute(update(Gift).where(Gift.buyer_user_id == user.id, Gift.status == "pending").values(status="cancelled"))
    await session.execute(delete(Notification).where(Notification.user_id == user.id))
    await session.execute(update(TrialRequest).where(TrialRequest.user_id == user.id).values(
        name="Удалён", phone="", comment=""))
    for t in (await session.execute(select(DeviceToken).where(DeviceToken.user_id == user.id))).scalars():
        await session.delete(t)
    await cancel_future_bookings(session, profile_ids=pids)
    user.phone = f"deleted-{user.id}"
    user.referral_code = f"DEL{user.id}"
    user.deleted_at = now_utc()
    user.token_version += 1
    await session.commit()
    return {"ok": True}
