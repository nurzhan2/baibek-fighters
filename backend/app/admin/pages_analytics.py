"""Раздел «Аналитика» (s11) — только владелец. Вкладки: деньги, клиенты, посещаемость, тренеры, воронка,
контроль, обзвон. Каждая таблица выгружается в Excel с теми же фильтрами."""
from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import JSONResponse, RedirectResponse, Response
from pydantic import BaseModel, Field
from starlette.concurrency import run_in_threadpool
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin import xlsx
from app.admin.common import render, require
from app.db import get_session
from app.models import CallMark, Section, Staff, Trainer, TrialRequest
from app.services import analytics as an
from app.services.audit import audit
from app.timeutil import local_today

router = APIRouter()

TABS = [("money", "Деньги"), ("clients", "Клиенты"), ("attendance", "Посещаемость"), ("trainers", "Тренеры"),
        ("funnel", "Воронка"), ("control", "Контроль"), ("calls", "Обзвон")]
TAB_KEYS = {k for k, _ in TABS}
AWAY_CHOICES = (7, 14, 30)


INT32 = 2**31 - 1


def _int(v: str | None) -> int | None:
    """Число из адреса; мусор и числа вне int32 (их не примет БД) — как «не задано», а не ошибка 400."""
    try:
        n = int(v) if v not in (None, "") else None
    except ValueError:
        return None
    return n if n is None or -INT32 <= n <= INT32 else None


def _date(v: str | None) -> date | None:
    try:
        return date.fromisoformat(v) if v else None
    except ValueError:
        return None


async def _filters(request: Request, session: AsyncSession) -> an.Filters:
    qp = request.query_params
    return await an.make_filters(session, qp.get("period", "month"), _date(qp.get("start")), _date(qp.get("end")),
                                 _int(qp.get("section_id")), _int(qp.get("trainer_id")))


async def _tab(session: AsyncSession, tab: str, f: an.Filters, qp, *, export: bool = False, only: str = "all") -> dict:
    """Данные вкладки. export=True — постраничные таблицы целиком; only — какую таблицу выгружают
    (на «Контроле» журнал и проверки считаются отдельно, чтобы не делать лишнюю работу)."""
    page = min(max(_int(qp.get("page")) or 1, 1), 100_000)
    limit = None if export else an.PAGE
    if tab == "money":
        return await an.money(session, f)
    if tab == "clients":
        away = min(max(_int(qp.get("away")) or 30, 1), 3650)  # «не ходит N дней»: 1 день … 10 лет
        opts = {"q": qp.get("q", ""), "kind": qp.get("kind", ""), "state": qp.get("state", ""),
                "sort": qp.get("sort", "name"), "away_days": away}
        t = await an.clients_table(session, f, **opts, page=page, limit=limit)
        return {"k": await an.client_kpis(session, f, away), "tables": [t], "opts": opts, "page": page,
                "pages": (t.total + an.PAGE - 1) // an.PAGE}
    if tab == "attendance":
        return await an.attendance(session, f)
    if tab == "trainers":
        return await an.trainers(session, f)
    if tab == "funnel":
        return await an.funnel(session, f)
    if tab == "control":
        opts = {"staff_id": _int(qp.get("staff_id")), "action": qp.get("action", ""), "source": qp.get("source", ""),
                "q": qp.get("aq", "")}
        if export and only == "audit":
            return {"tables": [await an.audit_table(session, f, **opts, limit=None)]}
        if export and only != "all":
            return await an.suspicious(session, f)
        t = await an.audit_table(session, f, **opts, page=page, limit=limit)
        s = await an.suspicious(session, f)
        return {**s, "tables": s["tables"] + [t], "audit": t, "opts": opts, "page": page,
                "pages": (t.total + an.PAGE - 1) // an.PAGE}
    if tab == "calls":
        away = _int(qp.get("away"))
        away = away if away in AWAY_CHOICES else 14
        return await an.calls(session, f, away_days=away, limit=None if export else 300)
    raise HTTPException(404)


@router.get("/analytics")
async def analytics_root(request: Request, staff: Staff = Depends(require())):
    q = request.url.query
    return RedirectResponse("/admin/analytics/money" + (f"?{q}" if q else ""), status_code=303)


@router.get("/analytics/{tab}")
async def analytics_tab(tab: str, request: Request, staff: Staff = Depends(require()),
                        session: AsyncSession = Depends(get_session)):
    if tab not in TAB_KEYS:
        raise HTTPException(404)
    f = await _filters(request, session)
    data = await _tab(session, tab, f, request.query_params)
    sections = (await session.execute(select(Section).where(Section.active.is_(True))
                                      .order_by(Section.sort, Section.id))).scalars().all()
    trainers = (await session.execute(select(Trainer).where(Trainer.active.is_(True))
                                      .order_by(Trainer.sort, Trainer.id))).scalars().all()
    extra = {}
    if tab == "control":
        extra["staff_list"] = (await session.execute(select(Staff).order_by(Staff.name))).scalars().all()
        extra["actions"] = sorted(an.ACTION_RU.items(), key=lambda kv: kv[1])
    qp = request.query_params
    return await render(request, f"analytics/{tab}.html", staff, session, active="analytics", tab=tab, tabs=TABS,
                        f=f, d=data, sections=sections, trainers=trainers, periods=an.PERIODS, qp=qp,
                        export_q=str(request.url.query), away_choices=AWAY_CHOICES, wa=an.wa_link,
                        sorts=SORT_RU, states=an.CLIENT_STATES, **extra)


SORT_RU = {"name": "по имени", "new": "сначала новые", "last": "недавно были", "away": "давно не были",
           "ltv": "больше оплатили", "visits": "больше ходили"}


@router.get("/analytics/{tab}/export")
async def analytics_export(tab: str, request: Request, table: str = "all", staff: Staff = Depends(require()),
                           session: AsyncSession = Depends(get_session)):
    if tab not in TAB_KEYS:
        raise HTTPException(404)
    f = await _filters(request, session)
    data = await _tab(session, tab, f, request.query_params, export=True, only=table)
    tables = [t for t in data["tables"] if table in ("all", t.key)]
    if not tables:
        raise HTTPException(404)
    sec = ""
    if f.secs is not None:
        sec = " · фильтр по секции/тренеру"
    # сборка xlsx — чистый CPU; в потоке, чтобы большая выгрузка не держала остальные запросы
    body = await run_in_threadpool(xlsx.build, tables, f"Период: {f.label}{sec}")
    name = f"baibek-{tables[0].key if len(tables) == 1 else tab}-{xlsx.stamp(f.start)}-{xlsx.stamp(f.end)}.xlsx"
    audit(session, staff.id, "export", tab, ", ".join(t.key for t in tables))
    await session.commit()
    return Response(body, media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                    headers={"Content-Disposition": f'attachment; filename="{name}"'})


class MarkBody(BaseModel):
    kind: str = Field(max_length=10)
    ref_id: int = Field(ge=1, le=INT32)  # id профиля/заявки; огромное число раньше роняло INSERT
    undo: bool = False


@router.post("/analytics/calls/mark")
async def call_mark(body: MarkBody, staff: Staff = Depends(require()), session: AsyncSession = Depends(get_session)):
    if body.kind not in an.CALL_KINDS:
        raise HTTPException(422, detail={"code": "bad_kind", "message": "Неизвестный список"})
    if body.undo:
        marks = (await session.execute(select(CallMark).where(CallMark.kind == body.kind,
                                                              CallMark.ref_id == body.ref_id))).scalars().all()
        for m in marks:
            await session.delete(m)
        audit(session, staff.id, "call_mark", f"{body.kind}:{body.ref_id}", "снята отметка")
        await session.commit()
        return JSONResponse({"ok": True, "marked": False})
    session.add(CallMark(kind=body.kind, ref_id=body.ref_id, staff_id=staff.id))
    if body.kind == "trial":
        # заявку на пробное после звонка переводим в «связались» — так её видно и в разделе «Заявки»
        t = await session.get(TrialRequest, body.ref_id)
        if t is not None and t.status == "new":
            t.status = "contacted"
    audit(session, staff.id, "call_mark", f"profile:{body.ref_id}" if body.kind != "trial" else f"trial:{body.ref_id}",
          an.CALL_KINDS[body.kind])
    await session.commit()
    return JSONResponse({"ok": True, "marked": True, "at": local_today().strftime("%d.%m"), "by": staff.name})
