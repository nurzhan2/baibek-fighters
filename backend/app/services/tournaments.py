"""Календарь соревнований и доска результатов (s18). Всё — только из админки: турниры, кто едет, результаты.
Медали бойца зала становятся ачивками профиля (золото / серебро / бронза / первый турнир)."""
from datetime import date

from sqlalchemy import func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import (Achievement, Profile, Tournament, TournamentEntry, TournamentResult, User,
                        UserAchievement)
from app.services.achievements import grant_by_code
from app.services.notifications import notify
from app.timeutil import local_today

MEDAL_CODES = {1: "medal_gold", 2: "medal_silver", 3: "medal_bronze"}
PLACE_RU = {1: "1 место", 2: "2 место", 3: "3 место", 0: "участие"}
ENTRY_RU = {"applied": "заявка", "going": "едет", "declined": "не едет"}


def short_name(name: str) -> str:
    """«Ерлан Ахметов» → «Ерлан А.» — как в лидерборде: полное имя другим клиентам не показываем."""
    parts = (name or "").split()
    if not parts:
        return "Боец"
    return parts[0] + (f" {parts[1][0]}." if len(parts) > 1 else "")


def tournament_dict(t: Tournament, lang_any: bool = True) -> dict:
    return {"id": t.id, "name": t.name, "name_kk": t.name_kk, "date": t.date.isoformat(),
            "date_end": t.date_end.isoformat() if t.date_end else None, "city": t.city, "discipline": t.discipline,
            "section_id": t.section_id, "link_url": t.link_url, "description": t.description,
            "description_kk": t.description_kk, "apply_until": t.apply_until.isoformat() if t.apply_until else None}


def can_apply(t: Tournament, today: date | None = None) -> bool:
    today = today or local_today()
    last = t.apply_until or t.date
    return t.active and today <= last and today <= t.date


async def hidden_profiles(session: AsyncSession) -> set[int]:
    """Профили, скрытые из рейтингов (opt-out в профиле): их результаты видит только сам владелец профиля (s19)."""
    rows = (await session.execute(select(Profile.id).join(User, User.id == Profile.user_id).where(
        or_(User.hide_from_leaderboard.is_(True), Profile.deleted_at.is_not(None))))).all()
    return {i for (i,) in rows}


def result_dict(r: TournamentResult, *, mine: bool = False) -> dict:
    t = r.tournament
    return {"id": r.id, "tournament_id": r.tournament_id, "tournament": t.name, "tournament_kk": t.name_kk,
            "date": t.date.isoformat(), "city": t.city, "fighter": short_name(r.fighter_name),
            "profile_id": r.profile_id if mine else None, "place": r.place, "category": r.category, "photo_url": r.photo_url,
            "me": mine}


async def going_counts(session: AsyncSession, ids: list[int]) -> dict[int, int]:
    rows = (await session.execute(select(TournamentEntry.tournament_id, func.count()).where(
        TournamentEntry.tournament_id.in_(ids or [0]), TournamentEntry.status == "going")
        .group_by(TournamentEntry.tournament_id))).all()
    return dict(rows)


async def sync_medals(session: AsyncSession, profile_id: int | None) -> list[Achievement]:
    """Ачивки по результатам: выдаёт недостающие и снимает те, что остались без результата (результат удалили
    или поправили место). Возвращает только что выданные — для уведомления."""
    if not profile_id:
        return []
    places = {p for (p,) in (await session.execute(select(TournamentResult.place).where(
        TournamentResult.profile_id == profile_id))).all()}
    want = {MEDAL_CODES[p] for p in places if p in MEDAL_CODES}
    if places:
        want.add("first_tournament")
    new = []
    for code in sorted(want):
        a = await grant_by_code(session, profile_id, code)
        if a:
            new.append(a)
    stale = set(MEDAL_CODES.values()) | {"first_tournament"}
    stale -= want
    if stale:
        ids = [i for (i,) in (await session.execute(select(Achievement.id).where(Achievement.code.in_(stale)))).all()]
        if ids:
            for ua in (await session.execute(select(UserAchievement).where(
                    UserAchievement.profile_id == profile_id, UserAchievement.achievement_id.in_(ids)))).scalars():
                await session.delete(ua)
    return new


async def on_result_saved(session: AsyncSession, r: TournamentResult, old_profile_id: int | None = None) -> None:
    """После сохранения результата: ачивки бойца (и прежнего, если результат переназначили), поздравление."""
    if old_profile_id and old_profile_id != r.profile_id:
        await sync_medals(session, old_profile_id)
    new = await sync_medals(session, r.profile_id)
    if not r.profile_id:
        return
    p = await session.get(Profile, r.profile_id)
    if p is None:
        return
    t = await session.get(Tournament, r.tournament_id)
    if r.place in MEDAL_CODES:
        medal = {1: "🥇 Золото", 2: "🥈 Серебро", 3: "🥉 Бронза"}[r.place]
        await notify(session, p.user_id, "achievement", f"{medal}: {t.name}",
                     f"{p.name.split(' ')[0] if p.name else 'Боец'}, поздравляем! Результат уже на доске зала",
                     profile_id=p.id, data={"tournament_id": t.id}, dedupe=f"result:{r.id}:{r.place}")
    for a in new:
        await notify(session, p.user_id, "achievement", f"Новая ачивка: {a.title}", a.description,
                     profile_id=p.id, data={"achievement": a.code}, dedupe=f"ach:{p.id}:{a.code}")


async def medals_of(session: AsyncSession, profile_id: int) -> dict:
    rows = (await session.execute(select(TournamentResult.place, func.count()).where(
        TournamentResult.profile_id == profile_id).group_by(TournamentResult.place))).all()
    by = dict(rows)
    return {"gold": by.get(1, 0), "silver": by.get(2, 0), "bronze": by.get(3, 0),
            "tournaments": sum(by.values())}


async def apply(session: AsyncSession, t: Tournament, profile: Profile, weight_class: str = "",
                note: str = "") -> TournamentEntry:
    """«Я участвую» — заявка тренеру. Повторная заявка обновляет вес/комментарий; отказ тренера не перебивается."""
    e = (await session.execute(select(TournamentEntry).where(
        TournamentEntry.tournament_id == t.id, TournamentEntry.profile_id == profile.id))).scalar_one_or_none()
    if e is None:
        e = TournamentEntry(tournament_id=t.id, profile_id=profile.id, status="applied")
        try:
            async with session.begin_nested():  # двойной тап: вторая вставка упирается в unique — не 500, а повтор заявки
                session.add(e)
                await session.flush()
        except IntegrityError:
            e = (await session.execute(select(TournamentEntry).where(
                TournamentEntry.tournament_id == t.id, TournamentEntry.profile_id == profile.id))).scalar_one()
        else:
            from app.services.tg_events import on_tournament_apply  # Telegram-бот: заявка тренеру
            await on_tournament_apply(session, t, profile, weight_class)
    e.weight_class, e.note = weight_class.strip()[:40], note.strip()[:300]
    await session.flush()
    return e


async def board(session: AsyncSession, me_ids: set[int], *, limit: int = 60) -> dict:
    """Доска результатов: последние результаты и медальный зачёт бойцов зала."""
    rows = (await session.execute(select(TournamentResult).join(Tournament, Tournament.id == TournamentResult.tournament_id)
                                  .where(Tournament.active.is_(True))
                                  .order_by(Tournament.date.desc(), TournamentResult.place == 0, TournamentResult.place,
                                            TournamentResult.id).limit(limit))).scalars().all()
    hidden = await hidden_profiles(session) - me_ids
    rows = [r for r in rows if r.profile_id not in hidden]
    tally: dict[str, dict] = {}
    all_rows = (await session.execute(select(TournamentResult).join(Tournament, Tournament.id == TournamentResult.tournament_id)
                                      .where(Tournament.active.is_(True), TournamentResult.place.in_((1, 2, 3))))).scalars().all()
    for r in all_rows:
        if r.profile_id in hidden:
            continue
        key = f"p{r.profile_id}" if r.profile_id else f"n{r.fighter_name}"
        row = tally.setdefault(key, {"fighter": short_name(r.fighter_name),
                                     "profile_id": r.profile_id if r.profile_id in me_ids else None,
                                     "gold": 0, "silver": 0, "bronze": 0, "me": r.profile_id in me_ids})
        row[{1: "gold", 2: "silver", 3: "bronze"}[r.place]] += 1
    medal_table = sorted(tally.values(), key=lambda x: (-x["gold"], -x["silver"], -x["bronze"], x["fighter"]))
    return {"items": [result_dict(r, mine=r.profile_id in me_ids) for r in rows], "medal_table": medal_table[:20]}


async def going_names(session: AsyncSession, t_id: int) -> list[str]:
    rows = (await session.execute(select(Profile.name).join(TournamentEntry, TournamentEntry.profile_id == Profile.id)
                                  .join(User, User.id == Profile.user_id).where(
        TournamentEntry.tournament_id == t_id, TournamentEntry.status == "going", Profile.deleted_at.is_(None),
        User.hide_from_leaderboard.is_(False)).order_by(TournamentEntry.id))).all()
    return [short_name(n) for (n,) in rows]
