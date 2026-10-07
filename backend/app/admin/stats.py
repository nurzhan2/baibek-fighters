"""Данные для дашборда (ТЗ 5.5)."""
from collections import Counter, defaultdict
from datetime import date, timedelta

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Attendance, Membership, Payment, Profile, Section, User
from app.services.memberships import effective_status, membership_query
from app.services.schedule import slots_for_range
from app.timeutil import local_today, to_local


async def dashboard_data(session: AsyncSession, *, days: int, section_ids: list[int] | None, with_money: bool) -> dict:
    today = local_today()
    start = today - timedelta(days=days - 1)
    data: dict = {"days": days, "start": start}

    def scoped(q, col):
        return q.where(col.in_(section_ids or [0])) if section_ids is not None else q

    # --- выручка ---
    if with_money:
        pays = (await session.execute(select(Payment).where(
            Payment.status == "paid", Payment.paid_at >= _midnight(start)))).scalars().all()
        by_day: Counter = Counter()
        by_sec: Counter = Counter()
        for p in pays:
            by_day[to_local(p.paid_at).date()] += p.amount
            share = p.amount / max(len(p.section_ids), 1)
            for sid in p.section_ids or []:
                by_sec[sid] += share
        names = {s.id: s.name for s in (await session.execute(select(Section))).scalars()}
        data["revenue_total"] = sum(p.amount for p in pays)
        data["sales_count"] = len(pays)
        data["revenue_days"] = [{"d": (start + timedelta(days=i)).strftime("%d.%m"),
                                 "v": by_day.get(start + timedelta(days=i), 0)} for i in range(days)]
        data["revenue_sections"] = [{"name": names.get(k, "—"), "v": int(v)} for k, v in by_sec.most_common()]

    # --- посещаемость: тепловая карта день недели × час ---
    q = scoped(select(Attendance.checked_at, Attendance.date).where(Attendance.date >= start), Attendance.section_id)
    heat = [[0] * 24 for _ in range(7)]
    per_day: Counter = Counter()
    total_att = 0
    for checked_at, d in (await session.execute(q)).all():
        lt = to_local(checked_at)
        heat[lt.weekday()][lt.hour] += 1
        per_day[d] += 1
        total_att += 1
    data["heat"] = heat
    data["heat_max"] = max((max(r) for r in heat), default=0) or 1
    data["heat_hours"] = list(range(6, 23))
    data["attendance_total"] = total_att
    data["attendance_days"] = [{"d": (start + timedelta(days=i)).strftime("%d.%m"),
                                "v": per_day.get(start + timedelta(days=i), 0)} for i in range(days)]

    # --- загрузка групп: среднее число отметок на занятие / вместимость ---
    secs = (await session.execute(select(Section).where(Section.active.is_(True)))).scalars().all()
    secs = [s for s in secs if section_ids is None or s.id in section_ids]
    occurrences = Counter()
    for slot, d, cancelled in await slots_for_range(session, start, today, section_ids=[s.id for s in secs] or [0]):
        if not cancelled:
            occurrences[slot.section_id] += 1
    att_by_sec = dict((await session.execute(
        select(Attendance.section_id, func.count()).where(Attendance.date >= start)
        .group_by(Attendance.section_id))).all())
    data["load"] = [{"name": s.name, "color": s.color, "avg": round(att_by_sec.get(s.id, 0) / occurrences[s.id], 1)
                     if occurrences[s.id] else 0, "capacity": s.capacity,
                     "pct": min(100, round(100 * att_by_sec.get(s.id, 0) / occurrences[s.id] / max(s.capacity, 1)))
                     if occurrences[s.id] else 0} for s in secs]

    # --- клиенты: активные, новые, отток ---
    mems = (await session.execute(membership_query().where(Membership.status != "closed"))).scalars().all()
    by_profile = defaultdict(list)
    for m in mems:
        if section_ids is None or set(m.section_ids) & set(section_ids):
            by_profile[m.profile_id].append(m)
    active_ids = {pid for pid, ms in by_profile.items() if any(effective_status(m, today) in ("active", "frozen") for m in ms)}
    churn = 0
    for pid, ms in by_profile.items():
        if pid in active_ids:
            continue
        ends = [m.ends_on for m in ms if m.ends_on]
        if ends and start <= max(ends) < today:
            churn += 1
    data["active_clients"] = len(active_ids)
    data["new_clients"] = (await session.execute(select(func.count()).select_from(User).where(
        User.created_at >= _midnight(start)))).scalar_one() if section_ids is None else None
    data["churn"] = churn

    # --- списки на обзвон ---
    last = dict((await session.execute(select(Attendance.profile_id, func.max(Attendance.date))
                                       .group_by(Attendance.profile_id))).all())
    ids = set(by_profile)
    profs = {p.id: p for p in (await session.execute(select(Profile).where(
        Profile.id.in_(ids or {0}), Profile.deleted_at.is_(None)))).scalars()}
    users = {u.id: u for u in (await session.execute(select(User).where(
        User.id.in_({p.user_id for p in profs.values()} or {0})))).scalars()}
    ending, away = [], []
    for pid, ms in by_profile.items():
        p = profs.get(pid)
        if p is None:
            continue
        live = [m for m in ms if effective_status(m, today) == "active"]
        row = {"id": pid, "name": p.name or "—", "phone": users[p.user_id].phone}
        for m in live:
            if (m.ends_on and (m.ends_on - today).days <= 5) or (m.visits_left is not None and m.visits_left <= 2):
                ending.append({**row, "membership": m.name, "ends_on": m.ends_on, "visits_left": m.visits_left})
                break
        if live:
            ld = last.get(pid)
            if ld is None or (today - ld).days >= 14:
                away.append({**row, "last": ld})
    data["call_ending"] = sorted(ending, key=lambda r: r["ends_on"] or date.max)[:30]
    data["call_away"] = sorted(away, key=lambda r: r["last"] or date.min)[:30]
    return data


def _midnight(d: date):
    from app.timeutil import combine_local
    from datetime import time
    return combine_local(d, time(0, 0))
