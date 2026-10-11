"""Посещения, стрик, ачивки, лидерборд, оценка тренировки."""
from datetime import date

from fastapi import APIRouter, Depends, Query
from pydantic import BaseModel, Field
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.db import get_session
from app.deps import api_error, current_user, own_profile
from app.models import (Achievement, Attendance, ClassRating, Profile, Section, StreakState, User,
                        UserAchievement)
from app.services import achievements, app_settings, ratings
from app.services.streaks import recalculate, streak_dict
from app.timeutil import local_today, now_utc, to_local

router = APIRouter(tags=["activity"])


@router.get("/attendances")
async def my_attendances(profile_id: int | None = None, limit: int = Query(50, ge=1, le=200), offset: int = Query(0, ge=0, le=100_000),
                         user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, profile_id)
    rows = (await session.execute(select(Attendance, ClassRating.stars).outerjoin(
        ClassRating, ClassRating.attendance_id == Attendance.id).where(Attendance.profile_id == p.id)
        .order_by(Attendance.checked_at.desc()).limit(limit).offset(offset))).all()
    total = (await session.execute(select(func.count()).select_from(Attendance).where(
        Attendance.profile_id == p.id))).scalar_one()
    return {"total": total, "items": [
        {"id": a.id, "date": a.date.isoformat(), "checked_at": to_local(a.checked_at).isoformat(),
         "section": {"id": a.section.id, "name": a.section.name, "color": a.section.color},
         "method": a.method, "rating": stars} for a, stars in rows]}


class RatingBody(BaseModel):
    stars: int = Field(ge=1, le=5)
    comment: str = Field("", max_length=500)


async def _own_attendance(session: AsyncSession, user: User, attendance_id: int) -> Attendance:
    a = (await session.execute(select(Attendance).join(Profile, Profile.id == Attendance.profile_id).where(
        Attendance.id == attendance_id, Profile.user_id == user.id))).scalar_one_or_none()
    if a is None:
        raise api_error(404, "attendance_not_found", "Посещение не найдено")
    return a


@router.post("/attendances/{attendance_id}/rating", status_code=201)
async def rate(attendance_id: int, body: RatingBody, user: User = Depends(current_user),
               session: AsyncSession = Depends(get_session)):
    a = await _own_attendance(session, user, attendance_id)
    if (await session.execute(select(ClassRating.id).where(ClassRating.attendance_id == a.id))).first():
        raise api_error(409, "already_rated", "Тренировка уже оценена")
    trainer = await ratings.trainer_for(session, a)  # с учётом замены тренера на дату (s18)
    session.add(ClassRating(attendance_id=a.id, profile_id=a.profile_id, section_id=a.section_id,
                            trainer_id=trainer.id if trainer else None, stars=body.stars, comment=body.comment.strip()))
    try:
        await session.commit()
    except IntegrityError:  # двойной тап: вторая оценка упёрлась в уникальный attendance_id
        await session.rollback()
        raise api_error(409, "already_rated", "Тренировка уже оценена")
    return {"ok": True}


@router.post("/attendances/{attendance_id}/rating/dismiss")
async def dismiss_rating(attendance_id: int, user: User = Depends(current_user),
                         session: AsyncSession = Depends(get_session)):
    """Клиент закрыл карточку «Как прошла тренировка?» — больше о этом занятии не спрашиваем (s18)."""
    a = await _own_attendance(session, user, attendance_id)
    if a.rating_dismissed_at is None:
        a.rating_dismissed_at = now_utc()
        await session.commit()
    return {"ok": True}


@router.get("/streak")
async def my_streak(profile_id: int | None = None, user: User = Depends(current_user),
                    session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, profile_id)
    cfg = await app_settings.get_all(session)
    state = await recalculate(session, p.id, local_today())
    await session.commit()
    return {**streak_dict(state),
            "weekly_norm": int(cfg["weekly_streak_norm"])}


@router.get("/achievements")
async def my_achievements(profile_id: int | None = None, user: User = Depends(current_user),
                          session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, profile_id)
    await achievements.ensure_catalog(session)
    await session.commit()
    allach = (await session.execute(select(Achievement).order_by(Achievement.sort))).scalars().all()
    earned = {ua.achievement_id: ua.earned_at for ua in (await session.execute(
        select(UserAchievement).where(UserAchievement.profile_id == p.id))).scalars()}
    return {"items": [
        {"code": a.code, "title": a.title, "title_kk": a.title_kk, "description": a.description,
         "description_kk": a.description_kk, "icon": a.icon, "earned": a.id in earned,
         "earned_at": earned[a.id].isoformat() if a.id in earned else None} for a in allach]}


@router.get("/leaderboard")
async def leaderboard(section_id: int | None = None, month: str | None = Query(None, pattern=r"^\d{4}-\d{2}$"),
                      profile_id: int | None = None, user: User = Depends(current_user),
                      session: AsyncSession = Depends(get_session)):
    """Посещаемость за месяц (по секции или по всем). Скрывшие себя клиенты не показываются,
    но видят своё место."""
    today = local_today()
    y, m = (int(month[:4]), int(month[5:])) if month else (today.year, today.month)
    if not (2000 <= y <= 2100 and 1 <= m <= 12):
        raise api_error(422, "bad_month", "Неверный месяц")
    start = date(y, m, 1)
    end = date(y + (m == 12), m % 12 + 1, 1)
    q = select(Attendance.profile_id, func.count().label("n")).where(
        Attendance.date >= start, Attendance.date < end).group_by(Attendance.profile_id)
    if section_id:
        q = q.where(Attendance.section_id == section_id)
    counts = (await session.execute(q)).all()
    profs = {p.id: p for p in (await session.execute(select(Profile).where(
        Profile.id.in_([c[0] for c in counts] or [0]), Profile.deleted_at.is_(None)))).scalars()}
    users = {u.id: u for u in (await session.execute(select(User).where(
        User.id.in_({p.user_id for p in profs.values()} or {0})))).scalars()}
    me = await own_profile(session, user, profile_id)
    ranked = sorted(((profs[pid], n) for pid, n in counts if pid in profs), key=lambda x: (-x[1], x[0].id))
    items, my_rank, my_n = [], None, 0
    for rank, (p, n) in enumerate(ranked, 1):
        if p.id == me.id:
            my_rank, my_n = rank, n
        if users[p.user_id].hide_from_leaderboard and p.id != me.id:
            continue
        if len(items) < 20:
            parts = (p.name or "Боец").split()
            short = parts[0] + (f" {parts[1][0]}." if len(parts) > 1 else "")
            items.append({"rank": rank, "profile_id": p.id, "name": short, "avatar_url": p.avatar_url,
                          "visits": n, "me": p.id == me.id})
    return {"month": f"{y:04d}-{m:02d}", "section_id": section_id, "items": items,
            "me": {"rank": my_rank, "visits": my_n, "hidden": users[me.user_id].hide_from_leaderboard
                   if me.user_id in users else user.hide_from_leaderboard}}
