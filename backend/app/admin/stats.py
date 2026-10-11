"""Данные для дашборда (ТЗ 5.5). Считаются тем же сервисом, что и раздел «Аналитика» (s11), —
цифры на главной и в аналитике всегда совпадают, и всё агрегируется в SQL."""
from datetime import timedelta

from sqlalchemy.ext.asyncio import AsyncSession

from app.services import analytics as an
from app.timeutil import local_today


async def dashboard_data(session: AsyncSession, *, days: int, section_ids: list[int] | None, with_money: bool,
                         with_calls: bool = True) -> dict:
    today = local_today()
    f = an.Filters(period="custom", start=today - timedelta(days=days - 1), end=today, today=today, secs=section_ids)
    data: dict = {"days": days, "start": f.start, "query": f.query()}
    data["kpi"] = await an.summary(session, f, with_money=with_money)
    if with_money:
        m = await an.money(session, f)
        data["revenue_days"], data["revenue_sections"] = m["chart_days"], m["chart_sections"]
    a = await an.attendance(session, f)
    data.update(attendance_days=a["chart_days"], heat=a["heat"], heat_hours=a["hours"], heat_max=a["heat_max"],
                load=a["tables"][1].rows)
    if with_calls:
        c = await an.calls(session, f, away_days=14, limit=30)
        data["call_ending"], data["call_away"] = c["ending"][:30], c["away"]
    return data
