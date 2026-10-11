"""Логин, дашборд, сканер/ресепшен, журнал посещений."""
import time
from datetime import date, timedelta

from fastapi import APIRouter, Depends, Form, Request
from fastapi.responses import JSONResponse, RedirectResponse
from pydantic import BaseModel
from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import (allowed_section_ids, current_staff, flash, redirect_exc, render, require)
from app.admin.stats import dashboard_data
from app.db import get_session
from app.models import (Attendance, ClassRating, Membership, Profile, Section, Staff, StreakState, Trainer, User)
from app.security import verify_password
from app.services import ratelimit, totp
from app.services import ratings as ratings_svc
from app.services.attendance import check_in
from app.services.audit import audit
from app.services.memberships import effective_status, membership_query
from app.services.streaks import recalculate
from app.timeutil import local_today, to_local

router = APIRouter()


# ---------- вход ----------
@router.get("/login")
async def login_page(request: Request):
    if request.session.get("staff_id"):
        return RedirectResponse("/admin/", status_code=303)
    return await render(request, "login.html", None, error=None)


def _login_keys(request: Request, login: str) -> tuple[str, str]:
    ip = request.client.host if request.client else "?"
    return (f"login-ip:{ip}", f"login-user:{login.strip().lower()}")


def _fail(keys) -> None:
    for k in keys:
        ratelimit.hit(k, 10**6, 900)


async def _finish_login(request: Request, session: AsyncSession, staff: Staff):
    request.session.clear()  # новая сессия после входа — защита от фиксации
    request.session["staff_id"] = staff.id
    audit(session, staff.id, "login")
    await session.commit()
    return RedirectResponse("/admin/", status_code=303)


@router.post("/login")
async def login_submit(request: Request, login: str = Form(...), password: str = Form(...),
                       session: AsyncSession = Depends(get_session)):
    keys = _login_keys(request, login)
    # перебор пароля: 8 неудач за 15 минут блокируют и IP, и логин (даже при верном пароле — иначе перебор не остановить)
    if any(ratelimit.blocked(k, 8, 900) for k in keys):
        return await render(request, "login.html", None, error="Слишком много попыток, подождите 15 минут")
    staff = (await session.execute(select(Staff).where(Staff.login == login.strip()))).scalar_one_or_none()
    if staff is None or not staff.active or not verify_password(password, staff.password_hash):
        _fail(keys)
        return await render(request, "login.html", None, error="Неверный логин или пароль")
    if staff.totp_enabled and staff.totp_secret:
        # пароль верен, нужен код из приложения; сессия входа ещё не выдана — только «ожидание кода» на 5 минут
        request.session.clear()
        request.session["pending_2fa"] = [staff.id, int(time.time())]
        return RedirectResponse("/admin/login/2fa", status_code=303)
    ratelimit.reset(keys[1])
    return await _finish_login(request, session, staff)


def _pending_staff_id(request: Request) -> int | None:
    pend = request.session.get("pending_2fa")
    if not pend or time.time() - pend[1] > 300:
        request.session.pop("pending_2fa", None)
        return None
    return pend[0]


@router.get("/login/2fa")
async def login_2fa_page(request: Request):
    if _pending_staff_id(request) is None:
        return RedirectResponse("/admin/login", status_code=303)
    return await render(request, "login_2fa.html", None, error=None)


@router.post("/login/2fa")
async def login_2fa_submit(request: Request, code: str = Form(...), session: AsyncSession = Depends(get_session)):
    sid = _pending_staff_id(request)
    staff = await session.get(Staff, sid) if sid else None
    if staff is None or not staff.active or not staff.totp_secret:
        return RedirectResponse("/admin/login", status_code=303)
    keys = _login_keys(request, staff.login)
    if any(ratelimit.blocked(k, 8, 900) for k in keys):
        return await render(request, "login_2fa.html", None, error="Слишком много попыток, подождите 15 минут")
    step = totp.verify(staff.totp_secret, code, staff.totp_last_step)
    if step is None:
        _fail(keys)
        return await render(request, "login_2fa.html", None, error="Неверный код")
    staff.totp_last_step = step
    ratelimit.reset(keys[1])
    return await _finish_login(request, session, staff)


@router.post("/logout")
async def logout(request: Request):
    request.session.clear()
    return RedirectResponse("/admin/login", status_code=303)


# ---------- дашборд ----------
@router.get("/")
async def dashboard(request: Request, days: int = 30, staff: Staff = Depends(current_staff),
                    session: AsyncSession = Depends(get_session)):
    days = days if days in (7, 30, 90) else 30
    sections = await allowed_section_ids(session, staff)
    data = await dashboard_data(session, days=days, section_ids=sections, with_money=staff.role == "owner",
                                with_calls=staff.role != "trainer")
    return await render(request, "dashboard.html", staff, session, active="dashboard", d=data)


# ---------- сканер ----------
@router.get("/scanner")
async def scanner_page(request: Request, staff: Staff = Depends(require("admin")),
                       session: AsyncSession = Depends(get_session)):
    return await render(request, "scanner.html", staff, session, active="scanner")


class ScanBody(BaseModel):
    token: str
    section_id: int | None = None


class ManualBody(BaseModel):
    profile_id: int
    section_id: int | None = None


def _with_links(res: dict) -> dict:
    if res.get("profile"):
        res["client_url"] = f"/admin/clients/{res['profile']['id']}"
        res["sell_url"] = res["client_url"] + "#sell"
    return res


@router.post("/scanner/scan", dependencies=[Depends(ratelimit.limiter("admin-scan", 90, 60, per_token=True))])
async def scan(body: ScanBody, staff: Staff = Depends(require("admin")),
               session: AsyncSession = Depends(get_session)):
    res = await check_in(session, token=body.token, section_id=body.section_id, staff_id=staff.id)
    if res["ok"]:
        audit(session, staff.id, "checkin", f"profile:{res['profile']['id']}", f"QR, {res['section']['name']}")
    await session.commit()
    return JSONResponse(_with_links(res))


@router.post("/scanner/manual", dependencies=[Depends(ratelimit.limiter("admin-manual", 60, 60, per_token=True))])
async def manual(body: ManualBody, staff: Staff = Depends(require("admin")),
                 session: AsyncSession = Depends(get_session)):
    res = await check_in(session, profile_id=body.profile_id, section_id=body.section_id, staff_id=staff.id)
    if res["ok"]:
        audit(session, staff.id, "checkin_manual", f"profile:{body.profile_id}", res["section"]["name"])
    await session.commit()
    return JSONResponse(_with_links(res))


@router.get("/scanner/search")
async def search_clients(q: str = "", staff: Staff = Depends(require("admin")),
                         session: AsyncSession = Depends(get_session)):
    q = q.strip()
    if len(q) < 2:
        return {"items": []}
    like = f"%{q}%"
    rows = (await session.execute(
        select(Profile, User.phone).join(User, User.id == Profile.user_id).where(
            Profile.deleted_at.is_(None), or_(Profile.name.ilike(like), User.phone.like(f"%{q.lstrip('+')}%")))
        .order_by(Profile.name).limit(15))).all()
    return {"items": [{"id": p.id, "name": p.name or "(без имени)", "phone": phone, "is_child": p.is_child}
                      for p, phone in rows]}


@router.get("/scanner/today")
async def today_feed(staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    rows = (await session.execute(
        select(Attendance, Staff.name).outerjoin(Staff, Staff.id == Attendance.staff_id)
        .where(Attendance.date == local_today()).order_by(Attendance.id.desc()).limit(100))).all()
    return {"items": [{"id": a.id, "time": to_local(a.checked_at).strftime("%H:%M"), "name": a.profile.name,
                       "section": a.section.name, "method": a.method, "by": by,
                       "profile_id": a.profile_id} for a, by in rows]}


# ---------- журнал посещений и оценки ----------
@router.get("/journal")
async def journal(request: Request, day: date | None = None, section_id: int | None = None,
                  staff: Staff = Depends(current_staff), session: AsyncSession = Depends(get_session)):
    day = day or local_today()
    allowed = await allowed_section_ids(session, staff)
    sections = (await session.execute(select(Section).where(Section.active.is_(True)).order_by(Section.sort, Section.id))).scalars().all()
    if allowed is not None:
        sections = [s for s in sections if s.id in allowed]
    q = select(Attendance).where(Attendance.date == day).order_by(Attendance.checked_at)
    if section_id:
        q = q.where(Attendance.section_id == section_id)
    if allowed is not None:
        q = q.where(Attendance.section_id.in_(allowed or [0]))
    items = (await session.execute(q)).scalars().all()
    # s18: оценки анонимны — кто и что поставил, видит только владелец (здесь и в аналитике «Тренеры»);
    # тренер видит свой средний балл, администратор — средние по тренерам
    full = staff.role == "owner"
    ratings, recent, summaries = {}, [], []
    if full:
        ratings = {r.attendance_id: r for r in (await session.execute(select(ClassRating).where(
            ClassRating.attendance_id.in_([a.id for a in items] or [0])))).scalars()}
        recent = (await session.execute(select(ClassRating).order_by(ClassRating.id.desc()).limit(30))).scalars().all()
    else:
        tq = select(Trainer).where(Trainer.active.is_(True)).order_by(Trainer.sort, Trainer.id)
        if staff.role == "trainer":
            tq = tq.where(Trainer.id == (staff.trainer_id or 0))
        for t in (await session.execute(tq)).scalars():
            summaries.append((t, await ratings_svc.trainer_summary(session, t.id)))
    names = {p.id: p.name for p in (await session.execute(select(Profile).where(
        Profile.id.in_([r.profile_id for r in recent] or [0])))).scalars()}
    snames = {s.id: s.name for s in sections}
    return await render(request, "journal.html", staff, session, active="journal", day=day, items=items,
                        sections=sections, section_id=section_id, ratings=ratings, recent=recent, full=full,
                        summaries=summaries,
                        names=names, snames=snames, prev=day - timedelta(days=1), nxt=day + timedelta(days=1))


@router.post("/journal/{attendance_id}/delete")
async def journal_delete(attendance_id: int, request: Request, staff: Staff = Depends(require("admin")),
                         session: AsyncSession = Depends(get_session)):
    """Отмена ошибочной отметки: посещение возвращается на абонемент, стрик пересчитывается."""
    a = await session.get(Attendance, attendance_id)
    day = a.date if a is not None else local_today()
    if a is not None:
        if a.membership_id:
            m = await session.get(Membership, a.membership_id)
            if m is not None and m.visits_left is not None:
                m.visits_left += 1
        pid = a.profile_id
        audit(session, staff.id, "attendance_delete", f"profile:{pid}", f"{day}")
        await session.delete(a)
        await session.flush()
        await recalculate(session, pid)
        await session.commit()
        flash(request, "Отметка отменена, посещение возвращено")
    return RedirectResponse(f"/admin/journal?day={day}", status_code=303)
