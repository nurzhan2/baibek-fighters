"""Стрик по ТЗ 4.6/6.

Считаем полным пересчётом по истории (идемпотентно): так ночная задача и отметка
всегда дают один и тот же результат и порядок событий не может «сломать» счётчик.

* +1 за каждую отметку;
* день, в котором по расписанию секции клиента (с действующим абонементом) было занятие,
  а отметки нет, — пропуск: тратится заморозка (лимит в месяц), иначе стрик = 0;
* пропуски оцениваем только по прошедшим дням (сегодняшний день ещё не закончился);
* недельный стрик — подряд идущие недели с нормой тренировок (настраивается).
"""
from collections import Counter, defaultdict
from datetime import date, timedelta

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Attendance, Membership, Profile, StreakState
from app.services import app_settings
from app.services.memberships import membership_query
from app.services.schedule import slots_for_range
from app.timeutil import local_today, month_key, week_start


async def recalculate(session: AsyncSession, profile_id: int, today: date | None = None) -> StreakState:
    today = today or local_today()
    cfg = await app_settings.get_all(session)
    freezes_per_month = int(cfg["streak_freezes_per_month"])
    week_norm = int(cfg["weekly_streak_norm"])

    att_rows = (await session.execute(select(Attendance.date, Attendance.membership_id, Attendance.section_id).where(
        Attendance.profile_id == profile_id))).all()
    att_by_day = Counter(d for d, _, _ in att_rows)
    att_sections = [(d, sid) for d, _, sid in att_rows]
    used_by_membership: dict[int, list[date]] = defaultdict(list)
    for d, mid, _ in att_rows:
        if mid is not None:
            used_by_membership[mid].append(d)
    memberships = (await session.execute(
        membership_query().where(Membership.profile_id == profile_id))).scalars().all()
    memberships = [m for m in memberships if m.starts_on is not None]

    state = await session.get(StreakState, profile_id)
    if state is None:
        state = StreakState(profile_id=profile_id, current=0, best=0, week_current=0, week_best=0,
                            freezes_used_month=0)
        session.add(state)

    starts = [m.starts_on for m in memberships] + list(att_by_day)
    if not starts:
        state.current = state.week_current = state.freezes_used_month = 0
        state.freeze_month, state.calculated_on = month_key(today), today
        await session.flush()
        return state
    start = min(starts)

    def frozen_on(m, d: date) -> bool:
        return any(f.status in ("approved", "ended") and f.start_date <= d <= f.end_date for f in m.freezes)

    def exhausted_on(m, d: date) -> bool:
        """Все посещения тарифа уже потрачены к этому дню — пропуски занятий не наказываем."""
        return m.visits_total is not None and sum(1 for x in used_by_membership[m.id] if x < d) >= m.visits_total

    def covered_sections(d: date) -> set[int]:
        res: set[int] = set()
        for m in memberships:
            if m.starts_on <= d and (m.ends_on is None or d <= m.ends_on) and not frozen_on(m, d)                     and not exhausted_on(m, d):
                res.update(m.section_ids)
        return res

    # дни, в которые клиенту «положено» прийти
    required_days: set[date] = set()
    all_sections = {s for m in memberships for s in m.section_ids}
    if all_sections and start < today:
        for slot, d, cancelled in await slots_for_range(session, start, today - timedelta(days=1),
                                                         section_ids=list(all_sections)):
            if cancelled:
                continue
            covered = covered_sections(d)
            # «секции клиента» = те, куда он реально ходил за последние 30 дней (безлимит на все
            # секции не должен требовать ходить на все); без истории — любая секция абонемента
            recent = {sid for ad, sid in att_sections if d - timedelta(days=30) <= ad < d} & covered
            if slot.section_id in (recent or covered):
                required_days.add(d)

    current = best = 0
    freeze_used: Counter = Counter()
    d = start
    while d <= today:
        n = att_by_day.get(d, 0)
        if n:
            current += n
            best = max(best, current)
        elif d < today and d in required_days:
            key = month_key(d)
            if freeze_used[key] < freezes_per_month:
                freeze_used[key] += 1  # заморозка тратится автоматически
            else:
                current = 0
        d += timedelta(days=1)

    # недельный стрик
    week_by = Counter()
    for day, n in att_by_day.items():
        week_by[week_start(day)] += n
    chain = week_best = 0
    w = week_start(start)
    this_week = week_start(today)
    while w < this_week:
        days = [w + timedelta(days=i) for i in range(7)]
        fully_frozen = any(all(frozen_on(m, x) for x in days) for m in memberships)
        if not fully_frozen:
            chain = chain + 1 if week_by.get(w, 0) >= week_norm else 0
            week_best = max(week_best, chain)
        w += timedelta(days=7)
    week_current = chain + (1 if week_by.get(this_week, 0) >= week_norm else 0)
    week_best = max(week_best, week_current)

    state.current = current
    state.best = max(state.best or 0, best, current)
    state.week_current = week_current
    state.week_best = max(state.week_best or 0, week_best)
    state.freeze_month = month_key(today)
    state.freezes_used_month = freeze_used.get(month_key(today), 0)
    state.last_attendance = max(att_by_day) if att_by_day else None
    state.calculated_on = today
    await session.flush()
    return state


def streak_dict(state: StreakState | None, freezes_per_month: int = 2) -> dict:
    if state is None:
        return {"current": 0, "best": 0, "week_current": 0, "week_best": 0,
                "freezes_left": freezes_per_month, "freezes_per_month": freezes_per_month,
                "last_attendance": None}
    return {
        "current": state.current, "best": state.best,
        "week_current": state.week_current, "week_best": state.week_best,
        "freezes_left": max(0, freezes_per_month - state.freezes_used_month),
        "freezes_per_month": freezes_per_month,
        "last_attendance": state.last_attendance.isoformat() if state.last_attendance else None,
    }


async def recalc_all(session: AsyncSession, today: date | None = None) -> int:
    """Ночная задача: пересчёт стрика у всех, у кого есть история."""
    ids = (await session.execute(select(Profile.id).where(Profile.deleted_at.is_(None)))).scalars().all()
    for pid in ids:
        await recalculate(session, pid, today)
    return len(ids)
