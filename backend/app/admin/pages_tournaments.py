"""Админка «Соревнования» (s18): турниры, кто из зала едет (заявки «я участвую» из приложения), результаты с фото.
Доступ — владелец, администратор и тренер (тренер возит бойцов на турниры и вносит результаты)."""
from datetime import date

from fastapi import APIRouter, Depends, File, Form, Request, UploadFile
from fastapi.responses import RedirectResponse
from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import allowed_section_ids, flash, render, require
from app.db import get_session
from app.models import (Attendance, Membership, Profile, Section, Staff, Tournament, TournamentEntry, TournamentResult,
                        User)
from app.services import tournaments as svc
from app.services.audit import audit
from app.services.notifications import notify
from app.services.uploads import remove_uploaded, save_image
from app.timeutil import local_today

router = APIRouter()
ROLES = ("admin", "trainer")


def _redir(url: str) -> RedirectResponse:
    return RedirectResponse(url, status_code=303)


def _date(v: str) -> date | None:
    try:
        return date.fromisoformat(v.strip()) if v and v.strip() else None
    except ValueError:
        return None


@router.get("/tournaments")
async def tournaments_page(request: Request, staff: Staff = Depends(require(*ROLES)),
                           session: AsyncSession = Depends(get_session)):
    today = local_today()
    rows = (await session.execute(select(Tournament).order_by(Tournament.date.desc()))).scalars().all()
    ids = [t.id for t in rows]
    going = await svc.going_counts(session, ids)
    pending = {}  # новые заявки «я участвую», ждут решения тренера
    for (tid,) in (await session.execute(select(TournamentEntry.tournament_id).where(
            TournamentEntry.tournament_id.in_(ids or [0]), TournamentEntry.status == "applied"))).all():
        pending[tid] = pending.get(tid, 0) + 1
    results = {}
    for (tid,) in (await session.execute(select(TournamentResult.tournament_id).where(
            TournamentResult.tournament_id.in_(ids or [0])))).all():
        results[tid] = results.get(tid, 0) + 1
    sections = (await session.execute(select(Section).where(Section.active.is_(True)).order_by(Section.sort))).scalars().all()
    return await render(request, "tournaments.html", staff, session, active="tournaments", today=today,
                        upcoming=[t for t in reversed(rows) if (t.date_end or t.date) >= today],
                        past=[t for t in rows if (t.date_end or t.date) < today], going=going, pending=pending,
                        results=results, sections=sections)


@router.post("/tournaments/save")
async def tournament_save(request: Request, id: int | None = Form(None), name: str = Form(""), name_kk: str = Form(""),
                          date_: str = Form("", alias="date"), date_end: str = Form(""), city: str = Form(""),
                          discipline: str = Form(""), section_id: str = Form(""), link_url: str = Form(""),
                          description: str = Form(""), description_kk: str = Form(""), apply_until: str = Form(""),
                          active: str | None = Form(None), staff: Staff = Depends(require(*ROLES)),
                          session: AsyncSession = Depends(get_session)):
    d, d_end, until = _date(date_), _date(date_end), _date(apply_until)
    link_url = link_url.strip()[:300]
    errors = []
    if not name.strip() or d is None:
        errors.append("нужны название и дата")
    if d and d_end and d_end < d:
        errors.append("дата окончания раньше начала")
    if link_url and not link_url.lower().startswith(("https://", "http://")):
        errors.append("ссылка на положение — https://…")
    if errors:
        flash(request, "Не сохранено: " + "; ".join(errors), "err")
        return _redir(f"/admin/tournaments/{id}" if id else "/admin/tournaments")
    t = await session.get(Tournament, id) if id else None
    if t is None:
        t = Tournament(name=name.strip(), date=d)
        session.add(t)
    t.name, t.name_kk, t.date, t.date_end = name.strip()[:160], name_kk.strip()[:160], d, d_end
    t.city, t.discipline = city.strip()[:80], discipline.strip()[:80]
    t.section_id = int(section_id) if section_id.isdigit() else None
    t.link_url = link_url or None
    t.description = description.replace("\r\n", "\n").strip()[:4000]
    t.description_kk = description_kk.replace("\r\n", "\n").strip()[:4000]
    t.apply_until, t.active = until, active == "on" or not id
    await session.flush()
    audit(session, staff.id, "tournament_save", f"tournament:{t.id}", f"{t.name}, {t.date:%d.%m.%Y}")
    await session.commit()
    flash(request, "Турнир сохранён — он уже в приложении" if t.active else "Турнир сохранён (скрыт)")
    return _redir(f"/admin/tournaments/{t.id}")


@router.get("/tournaments/{tid}")
async def tournament_page(tid: int, request: Request, q: str = "", staff: Staff = Depends(require(*ROLES)),
                          session: AsyncSession = Depends(get_session)):
    t = await session.get(Tournament, tid)
    if t is None:
        return _redir("/admin/tournaments")
    entries = (await session.execute(select(TournamentEntry).where(TournamentEntry.tournament_id == tid)
                                     .order_by(TournamentEntry.status, TournamentEntry.id))).scalars().all()
    phones = dict((await session.execute(select(Profile.id, User.phone).join(User, User.id == Profile.user_id).where(
        Profile.id.in_([e.profile_id for e in entries] or [0])))).all())
    results = (await session.execute(select(TournamentResult).where(TournamentResult.tournament_id == tid).order_by(
        TournamentResult.place == 0, TournamentResult.place, TournamentResult.id))).scalars().all()
    found = []
    q = q.strip()[:60]
    if len(q) >= 2:
        digits = "".join(ch for ch in q if ch.isdigit())
        cond = [Profile.name.ilike(f"%{q}%")]
        if len(digits) >= 4:
            cond.append(User.phone.like(f"%{digits[-10:]}%"))
        found = (await session.execute(select(Profile, User.phone).join(User, User.id == Profile.user_id).where(
            or_(*cond), Profile.deleted_at.is_(None), User.deleted_at.is_(None)).order_by(Profile.name)
            .limit(20 if staff.role != "trainer" else 300))).all()
        if staff.role == "trainer":  # тренер ищет только среди клиентов своих секций (как в приложении Staff)
            found = [row for row in found if await _trainer_sees(session, staff, row[0].id)][:20]
    sections = (await session.execute(select(Section).where(Section.active.is_(True)).order_by(Section.sort))).scalars().all()
    return await render(request, "tournament.html", staff, session, active="tournaments", t=t, entries=entries,
                        phones=phones, results=results, found=found, q=q, sections=sections,
                        entry_ru=svc.ENTRY_RU, place_ru=svc.PLACE_RU)


async def _trainer_sees(session: AsyncSession, staff: Staff, pid: int) -> bool:
    allowed = await allowed_section_ids(session, staff)
    if allowed is None:
        return True
    mems = (await session.execute(select(Membership.section_ids).where(Membership.profile_id == pid))).scalars().all()
    atts = (await session.execute(select(Attendance.section_id).where(Attendance.profile_id == pid))).scalars().all()
    return bool(set(allowed) & ({s for ids in mems for s in ids} | set(atts)))


async def _notify_entry(session: AsyncSession, t: Tournament, e: TournamentEntry) -> None:
    p = await session.get(Profile, e.profile_id)
    if p is None:
        return
    who = (p.name or "").split(" ")[0]
    if e.status == "going":
        title, body = "Участие в турнире подтверждено", f"{who + ', ' if who else ''}тренер ждёт тебя на «{t.name}» {t.date:%d.%m}"
    else:
        title, body = "Заявка на турнир", f"По «{t.name}» тренер решил: в этот раз без участия. Обсудите с тренером"
    await notify(session, p.user_id, "tournament", title, body, profile_id=p.id, data={"tournament_id": t.id},
                 dedupe=f"tentry:{e.id}:{e.status}")


@router.post("/tournaments/{tid}/entries/add")
async def entry_add(tid: int, request: Request, profile_id: int = Form(...), staff: Staff = Depends(require(*ROLES)),
                    session: AsyncSession = Depends(get_session)):
    t = await session.get(Tournament, tid)
    p = await session.get(Profile, profile_id)
    if t is None or p is None or p.deleted_at is not None or not await _trainer_sees(session, staff, profile_id):
        return _redir("/admin/tournaments")
    e = (await session.execute(select(TournamentEntry).where(
        TournamentEntry.tournament_id == tid, TournamentEntry.profile_id == profile_id))).scalar_one_or_none()
    if e is None:
        e = TournamentEntry(tournament_id=tid, profile_id=profile_id, status="going")
        session.add(e)
    e.status = "going"
    await session.flush()
    await _notify_entry(session, t, e)
    audit(session, staff.id, "tournament_entry", f"tournament:{tid}", f"profile:{profile_id} едет")
    await session.commit()
    flash(request, f"{p.name or 'Клиент'} — в списке едущих")
    return _redir(f"/admin/tournaments/{tid}#entries")


@router.post("/tournaments/{tid}/entries/{eid}")
async def entry_status(tid: int, eid: int, request: Request, status: str = Form(...), weight_class: str = Form(""),
                       staff: Staff = Depends(require(*ROLES)), session: AsyncSession = Depends(get_session)):
    t = await session.get(Tournament, tid)
    e = await session.get(TournamentEntry, eid)
    if t is None or e is None or e.tournament_id != tid:
        return _redir("/admin/tournaments")
    if status == "delete":
        await session.delete(e)
        audit(session, staff.id, "tournament_entry", f"tournament:{tid}", f"profile:{e.profile_id} удалён")
        await session.commit()
        return _redir(f"/admin/tournaments/{tid}#entries")
    if status not in svc.ENTRY_RU:
        return _redir(f"/admin/tournaments/{tid}")
    changed = e.status != status
    e.status, e.weight_class = status, weight_class.strip()[:40] or e.weight_class
    await session.flush()
    if changed and status in ("going", "declined"):
        await _notify_entry(session, t, e)
    audit(session, staff.id, "tournament_entry", f"tournament:{tid}", f"profile:{e.profile_id} {svc.ENTRY_RU[status]}")
    await session.commit()
    return _redir(f"/admin/tournaments/{tid}#entries")


@router.post("/tournaments/{tid}/results/save")
async def result_save(tid: int, request: Request, id: int | None = Form(None), profile_id: str = Form(""),
                      fighter_name: str = Form(""), place: int = Form(0), category: str = Form(""),
                      photo: UploadFile | None = File(None), remove_photo: str | None = Form(None),
                      staff: Staff = Depends(require(*ROLES)), session: AsyncSession = Depends(get_session)):
    t = await session.get(Tournament, tid)
    if t is None:
        return _redir("/admin/tournaments")
    p = await session.get(Profile, int(profile_id)) if profile_id.isdigit() else None
    name = (p.name if p is not None and p.name else fighter_name).strip()[:120]
    if not name or place not in (0, 1, 2, 3):
        flash(request, "Не сохранено: выберите бойца (или впишите имя) и место", "err")
        return _redir(f"/admin/tournaments/{tid}#results")
    r = await session.get(TournamentResult, id) if id else None
    if r is not None and r.tournament_id != tid:
        r = None
    old_profile = r.profile_id if r is not None else None
    if r is None:
        r = TournamentResult(tournament_id=tid, fighter_name=name)
        session.add(r)
    r.profile_id, r.fighter_name, r.place, r.category = p.id if p else None, name, place, category.strip()[:80]
    if photo is not None and photo.filename:
        remove_uploaded(r.photo_url)
        r.photo_url = await save_image(photo, "results")
    elif remove_photo == "on":
        remove_uploaded(r.photo_url)
        r.photo_url = None
    await session.flush()
    await session.refresh(r)
    await svc.on_result_saved(session, r, old_profile)
    audit(session, staff.id, "tournament_result", f"tournament:{tid}", f"{name}: {svc.PLACE_RU[place]}")
    await session.commit()
    flash(request, "Результат сохранён — он на доске зала" + (" и в ачивках бойца" if p is not None and place else ""))
    return _redir(f"/admin/tournaments/{tid}#results")


@router.post("/tournaments/{tid}/results/{rid}/delete")
async def result_delete(tid: int, rid: int, request: Request, staff: Staff = Depends(require(*ROLES)),
                        session: AsyncSession = Depends(get_session)):
    r = await session.get(TournamentResult, rid)
    if r is not None and r.tournament_id == tid:
        pid = r.profile_id
        remove_uploaded(r.photo_url)
        await session.delete(r)
        await session.flush()
        await svc.sync_medals(session, pid)  # медаль-ачивка снимается, если других таких результатов нет
        audit(session, staff.id, "tournament_result_delete", f"tournament:{tid}", r.fighter_name)
        await session.commit()
        flash(request, "Результат удалён")
    return _redir(f"/admin/tournaments/{tid}#results")
