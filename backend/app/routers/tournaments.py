"""Соревнования (s18): ближайшие турниры, «я участвую» (заявка тренеру), доска результатов зала, медали профиля."""
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db import get_session
from app.deps import api_error, current_user, own_profile
from app.models import Profile, Tournament, TournamentEntry, TournamentResult, User
from app.services import tournaments as svc
from app.timeutil import local_today

router = APIRouter(tags=["tournaments"])


async def _entries(session: AsyncSession, profile_ids: list[int], t_ids: list[int]) -> dict[int, list[dict]]:
    """Мои заявки (по всем профилям аккаунта: родитель видит и детей) по турнирам."""
    rows = (await session.execute(select(TournamentEntry).where(
        TournamentEntry.tournament_id.in_(t_ids or [0]), TournamentEntry.profile_id.in_(profile_ids or [0]))
        .order_by(TournamentEntry.id))).scalars().all()
    out: dict[int, list[dict]] = {}
    for e in rows:
        out.setdefault(e.tournament_id, []).append({"profile_id": e.profile_id, "status": e.status,
                                                    "weight_class": e.weight_class})
    return out


async def _my_profiles(session: AsyncSession, user: User) -> list[int]:
    return [p for (p,) in (await session.execute(select(Profile.id).where(
        Profile.user_id == user.id, Profile.deleted_at.is_(None)))).all()]


async def _item(session: AsyncSession, t: Tournament, mine: list[dict], going: int) -> dict:
    return {**svc.tournament_dict(t), "can_apply": svc.can_apply(t), "going_count": going, "my_entries": mine}


@router.get("/tournaments")
async def list_tournaments(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    """upcoming — от сегодняшнего дня (идущие тоже), past — прошедшие за год (для доски и истории)."""
    today = local_today()
    rows = (await session.execute(select(Tournament).where(Tournament.active.is_(True)).order_by(Tournament.date))).scalars().all()
    upcoming = [t for t in rows if (t.date_end or t.date) >= today]
    past = [t for t in reversed(rows) if (t.date_end or t.date) < today and (today - t.date).days <= 366]
    ids = [t.id for t in rows]
    pids = await _my_profiles(session, user)
    mine = await _entries(session, pids, ids)
    counts = await svc.going_counts(session, ids)
    return {"upcoming": [await _item(session, t, mine.get(t.id, []), counts.get(t.id, 0)) for t in upcoming],
            "past": [await _item(session, t, mine.get(t.id, []), counts.get(t.id, 0)) for t in past[:20]]}


async def _tournament(session: AsyncSession, tid: int) -> Tournament:
    t = await session.get(Tournament, tid)
    if t is None or not t.active:
        raise api_error(404, "tournament_not_found", "Турнир не найден")
    return t


@router.get("/tournaments/{tid}")
async def tournament_detail(tid: int, user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    t = await _tournament(session, tid)
    pids = await _my_profiles(session, user)
    mine = (await _entries(session, pids, [t.id])).get(t.id, [])
    going = await svc.going_names(session, t.id)
    results = (await session.execute(select(TournamentResult).where(TournamentResult.tournament_id == t.id)
                                     .order_by(TournamentResult.place == 0, TournamentResult.place, TournamentResult.id))).scalars().all()
    hidden = await svc.hidden_profiles(session) - set(pids)
    return {**await _item(session, t, mine, len(going)), "going": going,
            "results": [svc.result_dict(r, mine=r.profile_id in pids) for r in results if r.profile_id not in hidden]}


class ApplyBody(BaseModel):
    profile_id: int | None = None
    weight_class: str = Field("", max_length=40)
    note: str = Field("", max_length=300)


@router.post("/tournaments/{tid}/apply", status_code=201)
async def apply(tid: int, body: ApplyBody, user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    t = await _tournament(session, tid)
    if not svc.can_apply(t):
        raise api_error(409, "apply_closed", "Заявки на этот турнир уже не принимаются")
    p = await own_profile(session, user, body.profile_id)
    e = await svc.apply(session, t, p, body.weight_class, body.note)
    await session.commit()
    return {"profile_id": p.id, "status": e.status, "weight_class": e.weight_class}


@router.delete("/tournaments/{tid}/apply")
async def withdraw(tid: int, profile_id: int | None = None, user: User = Depends(current_user),
                   session: AsyncSession = Depends(get_session)):
    """Отозвать заявку можно, пока тренер её не подтвердил; дальше — через тренера."""
    t = await _tournament(session, tid)
    p = await own_profile(session, user, profile_id)
    e = (await session.execute(select(TournamentEntry).where(
        TournamentEntry.tournament_id == t.id, TournamentEntry.profile_id == p.id))).scalar_one_or_none()
    if e is None:
        raise api_error(404, "entry_not_found", "Заявки нет")
    if e.status != "applied":
        raise api_error(409, "entry_confirmed", "Тренер уже подтвердил участие — отказаться можно через тренера")
    await session.delete(e)
    await session.commit()
    return {"ok": True}


@router.get("/results")
async def results_board(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    """Доска результатов бойцов зала (только реальные результаты из админки)."""
    return await svc.board(session, set(await _my_profiles(session, user)))


@router.get("/medals")
async def my_medals(profile_id: int | None = None, user: User = Depends(current_user),
                    session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, profile_id)
    rows = (await session.execute(select(TournamentResult).join(Tournament, Tournament.id == TournamentResult.tournament_id)
                                  .where(TournamentResult.profile_id == p.id).order_by(Tournament.date.desc()))).scalars().all()
    return {**await svc.medals_of(session, p.id), "items": [svc.result_dict(r, mine=True) for r in rows]}
