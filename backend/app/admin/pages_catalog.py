"""Секции, расписание (недельная сетка), тарифы, тренеры."""
from datetime import date, time, timedelta

from fastapi import APIRouter, Depends, File, Form, HTTPException, Request, UploadFile
from fastapi.responses import RedirectResponse
from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import allowed_section_ids, current_staff, flash, render, require
from app.db import get_session
from app.models import (Booking, Plan, ScheduleSlot, Section, SectionTrainer, SlotCancellation, Staff, Trainer)
from app.services.audit import audit
from app.services.booking_cleanup import cancel_future_bookings
from app.services.broadcast import notify_many, section_user_ids
from app.services.notifications import notify
from app.services.schedule import slots_for_range
from app.services.uploads import save_image
from app.timeutil import local_today, week_start

router = APIRouter()


def _to_time(v: str) -> time:
    """«HH:MM» → time; кривая строка даёт ValueError, а его ловит общий обработчик формы."""
    h, m = v.strip().split(":")[:2]
    return time(int(h), int(m))


def _redir(url: str) -> RedirectResponse:
    # возвращаемся только внутрь админки (параметр back приходит из формы)
    if not url.startswith("/admin") or url.startswith("//"):
        url = "/admin/schedule"
    return RedirectResponse(url, status_code=303)


# ---------- секции ----------
@router.get("/sections")
async def sections_page(request: Request, staff: Staff = Depends(require("admin")),
                        session: AsyncSession = Depends(get_session)):
    sections = (await session.execute(select(Section).order_by(Section.sort, Section.id))).scalars().all()
    trainers = (await session.execute(select(Trainer).where(Trainer.active.is_(True)).order_by(Trainer.name))).scalars().all()
    return await render(request, "sections.html", staff, session, active="sections", sections=sections,
                        trainers=trainers)


@router.post("/sections/save")
async def section_save(request: Request, id: int | None = Form(None), name: str = Form(...),
                       description: str = Form(""), color: str = Form("#E10600"), icon: str = Form("sports_mma"),
                       capacity: int = Form(20), requires_booking: bool = Form(False), is_kids: bool = Form(False),
                       active: bool = Form(False), sort: int = Form(0), trainer_ids: list[int] = Form([]),
                       staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    name = name.strip()
    if not name or not 1 <= capacity <= 1000 or not 0 <= sort <= 10000:
        flash(request, "Укажите название и вместимость от 1 до 1000", "err")
        return _redir("/admin/sections")
    s = await session.get(Section, id) if id else Section()
    if s is None:
        flash(request, "Секция не найдена", "err")
        return _redir("/admin/sections")
    s.name, s.description, s.color, s.icon = name.strip(), description, color, icon
    s.capacity, s.requires_booking, s.is_kids, s.active, s.sort = capacity, requires_booking, is_kids, active or not id, sort
    if not id:
        session.add(s)
    await session.flush()
    await session.execute(delete(SectionTrainer).where(SectionTrainer.section_id == s.id))
    known = set((await session.execute(select(Trainer.id).where(Trainer.id.in_(trainer_ids)))).scalars()) if trainer_ids else set()
    for tid in set(trainer_ids) & known:
        session.add(SectionTrainer(section_id=s.id, trainer_id=tid))
    audit(session, staff.id, "section_save", f"section:{s.id}", s.name)
    await session.commit()
    flash(request, f"Секция «{s.name}» сохранена")
    return _redir("/admin/sections")


# ---------- расписание ----------
@router.get("/schedule")
async def schedule_page(request: Request, week: date | None = None, section_id: int | None = None,
                        trainer_id: int | None = None, staff: Staff = Depends(current_staff),
                        session: AsyncSession = Depends(get_session)):
    monday = week_start(week or local_today())
    allowed = await allowed_section_ids(session, staff)
    ids = [section_id] if section_id else allowed
    if allowed is not None and section_id:
        ids = [section_id] if section_id in allowed else [0]
    items = await slots_for_range(session, monday, monday + timedelta(days=6), section_ids=ids)
    items = [(s, d, c) for s, d, c in items if trainer_id is None or s.trainer_id == trainer_id]
    days = [[] for _ in range(7)]
    for s, d, cancelled in items:
        days[d.weekday()].append((s, d, cancelled))
    sections = (await session.execute(select(Section).where(Section.active.is_(True)).order_by(Section.sort, Section.id))).scalars().all()
    trainers = (await session.execute(select(Trainer).where(Trainer.active.is_(True)).order_by(Trainer.name))).scalars().all()
    cancels = {(c.slot_id, c.date): c for c in (await session.execute(select(SlotCancellation).where(
        SlotCancellation.date >= monday, SlotCancellation.date <= monday + timedelta(days=6)))).scalars()}
    return await render(request, "schedule.html", staff, session, active="schedule", days=days, monday=monday,
                        dates=[monday + timedelta(days=i) for i in range(7)], sections=sections, trainers=trainers,
                        section_id=section_id, trainer_id=trainer_id, cancels=cancels,
                        prev=monday - timedelta(days=7), nxt=monday + timedelta(days=7), today=local_today(),
                        can_edit=staff.role in ("owner", "admin"))


@router.post("/schedule/slot/save")
async def slot_save(request: Request, id: int | None = Form(None), section_id: int = Form(...),
                    trainer_id: int | None = Form(None), weekday: int = Form(...), start_time: str = Form(...),
                    end_time: str = Form(...), room: str = Form(""), capacity: int | None = Form(None),
                    back: str = Form("/admin/schedule"), staff: Staff = Depends(require("admin")),
                    session: AsyncSession = Depends(get_session)):
    try:
        start, end = _to_time(start_time), _to_time(end_time)
    except ValueError:
        start = end = time(0, 0)
    section = await session.get(Section, section_id)
    if section is None or not 0 <= weekday <= 6 or end <= start or (capacity is not None and not 0 <= capacity <= 1000):
        flash(request, "Проверьте секцию, день и время: конец должен быть позже начала", "err")
        return _redir(back)
    today = local_today()
    changed_time = False
    moved_from = None
    if id:
        old = await session.get(ScheduleSlot, id)
        if old is None:
            return _redir(back)
        moved = (old.weekday, old.start_time, old.end_time, old.section_id) != (weekday, start, end, section_id)
        if moved and old.valid_from < today:
            # перенос: старое расписание остаётся в истории (для стрика), новое действует с сегодня
            old.valid_to = today - timedelta(days=1)
            slot = ScheduleSlot(valid_from=today)
            session.add(slot)
        else:
            slot = old
        # записи на прежнее время уже не соответствуют сетке — отменим их после сохранения слота и предупредим
        moved_from = old.id if moved else None
        changed_time = moved
    else:
        slot = ScheduleSlot(valid_from=today)
        session.add(slot)
        changed_time = True
    slot.section_id, slot.trainer_id, slot.weekday = section_id, trainer_id or None, weekday
    slot.start_time, slot.end_time, slot.room, slot.capacity = start, end, room, capacity or None
    slot.valid_to = None
    await session.flush()
    if moved_from is not None:
        await cancel_future_bookings(session, slot_ids=[moved_from], title="Занятие перенесено",
                                     body=f"{section.name}: время занятия изменилось, запись отменена. Запишитесь заново")
    audit(session, staff.id, "slot_save", f"slot:{slot.id}", f"{section.name} {weekday} {start_time}-{end_time}")
    if changed_time:
        from app.admin.common import WEEKDAYS
        await notify_many(session, await section_user_ids(session, section_id), "schedule",
                          "Изменение расписания",
                          f"{section.name}: {WEEKDAYS[weekday]} {start:%H:%M}–{end:%H:%M}")
    await session.commit()
    flash(request, "Занятие сохранено")
    return _redir(back)


@router.post("/schedule/slot/{slot_id}/delete")
async def slot_delete(slot_id: int, request: Request, back: str = Form("/admin/schedule"),
                      staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    slot = await session.get(ScheduleSlot, slot_id)
    if slot is not None:
        today = local_today()
        # прошлые недели сохраняем для стрика, с сегодняшнего дня занятия больше нет
        slot.valid_to = today - timedelta(days=1)
        await cancel_future_bookings(session, slot_ids=[slot_id], title="Занятие убрано из расписания",
                                     body=f"{slot.section.name}: запись на занятие в {slot.start_time:%H:%M} отменена")
        audit(session, staff.id, "slot_delete", f"slot:{slot_id}", slot.section.name)
        await notify_many(session, await section_user_ids(session, slot.section_id), "schedule", "Изменение расписания",
                          f"{slot.section.name}: занятие в {slot.start_time:%H:%M} убрано из расписания")
        await session.commit()
        flash(request, "Занятие удалено из расписания")
    return _redir(back)


@router.post("/schedule/slot/{slot_id}/cancel")
async def slot_cancel(slot_id: int, request: Request, day: date = Form(...), reason: str = Form(""),
                      back: str = Form("/admin/schedule"), staff: Staff = Depends(require("admin")),
                      session: AsyncSession = Depends(get_session)):
    slot = await session.get(ScheduleSlot, slot_id)
    if slot is None:
        return _redir(back)
    exists = (await session.execute(select(SlotCancellation).where(
        SlotCancellation.slot_id == slot_id, SlotCancellation.date == day))).scalar_one_or_none()
    if exists is None:
        session.add(SlotCancellation(slot_id=slot_id, date=day, reason=reason, created_by=staff.id))
        for b in (await session.execute(select(Booking).where(
                Booking.slot_id == slot_id, Booking.date == day, Booking.status != "cancelled"))).scalars():
            b.status = "cancelled"
        text = f"{slot.section.name}, {day:%d.%m} в {slot.start_time:%H:%M} — занятие отменено"
        if reason:
            text += f" ({reason})"
        await notify_many(session, await section_user_ids(session, slot.section_id), "cancellation",
                          "Занятие отменено", text, {"slot_id": slot_id, "date": day.isoformat()})
        audit(session, staff.id, "slot_cancel", f"slot:{slot_id}", f"{day} {reason}")
        await session.commit()
        flash(request, "Занятие отменено, клиенты уведомлены")
    return _redir(back)


@router.post("/schedule/slot/{slot_id}/restore")
async def slot_restore(slot_id: int, day: date = Form(...), back: str = Form("/admin/schedule"),
                       staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    await session.execute(delete(SlotCancellation).where(
        SlotCancellation.slot_id == slot_id, SlotCancellation.date == day))
    audit(session, staff.id, "slot_restore", f"slot:{slot_id}", str(day))
    await session.commit()
    return _redir(back)


# ---------- тарифы ----------
@router.get("/plans")
async def plans_page(request: Request, staff: Staff = Depends(require()), session: AsyncSession = Depends(get_session)):
    plans = (await session.execute(select(Plan).order_by(Plan.sort, Plan.id))).scalars().all()
    sections = (await session.execute(select(Section).order_by(Section.sort, Section.id))).scalars().all()
    return await render(request, "plans.html", staff, session, active="plans", plans=plans, sections=sections,
                        snames={s.id: s.name for s in sections})


@router.post("/plans/save")
async def plan_save(request: Request, id: int | None = Form(None), name: str = Form(...), description: str = Form(""),
                    section_ids: list[int] = Form([]), price: int = Form(...), visits: str = Form(""),
                    duration_days: int = Form(30), freeze_limit: int = Form(1), freeze_max_days: int = Form(14),
                    start_on_first_visit: bool = Form(False), active: bool = Form(False), sort: int = Form(0),
                    staff: Staff = Depends(require()), session: AsyncSession = Depends(get_session)):
    visits = visits.strip()
    if (not section_ids or not name.strip() or not 0 <= price <= 10_000_000 or not 1 <= duration_days <= 3650
            or freeze_limit < 0 or freeze_max_days < 0 or freeze_limit > 100 or freeze_max_days > 3650
            or (visits and (not visits.isdigit() or not 1 <= int(visits) <= 10000))):
        flash(request, "Проверьте тариф: секция, название, цена (0–10 000 000 ₸), посещения (число ≥ 1 или пусто), срок 1–3650 дней", "err")
        return _redir("/admin/plans")
    if len((await session.execute(select(Section.id).where(Section.id.in_(section_ids)))).scalars().all()) != len(set(section_ids)):
        flash(request, "Выбрана несуществующая секция", "err")
        return _redir("/admin/plans")
    p = await session.get(Plan, id) if id else Plan()
    if p is None:
        flash(request, "Тариф не найден", "err")
        return _redir("/admin/plans")
    p.name, p.description, p.section_ids, p.price = name.strip(), description, sorted(set(section_ids)), price
    p.visits = int(visits) if visits else None  # пусто = безлимит
    p.duration_days, p.freeze_limit, p.freeze_max_days = duration_days, freeze_limit, freeze_max_days
    p.start_on_first_visit, p.active, p.sort = start_on_first_visit, active or not id, sort
    if not id:
        session.add(p)
    await session.flush()
    audit(session, staff.id, "plan_save", f"plan:{p.id}", f"{p.name} {p.price} ₸")
    await session.commit()
    flash(request, f"Тариф «{p.name}» сохранён")
    return _redir("/admin/plans")


# ---------- тренеры ----------
@router.get("/trainers")
async def trainers_page(request: Request, staff: Staff = Depends(require("admin")),
                        session: AsyncSession = Depends(get_session)):
    trainers = (await session.execute(select(Trainer).order_by(Trainer.sort, Trainer.id))).scalars().all()
    return await render(request, "trainers.html", staff, session, active="trainers", trainers=trainers)


@router.post("/trainers/save")
async def trainer_save(request: Request, id: int | None = Form(None), name: str = Form(...), bio: str = Form(""),
                       regalia: str = Form(""), active: bool = Form(False), photo: UploadFile | None = File(None),
                       staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    if not name.strip():
        flash(request, "Укажите имя тренера", "err")
        return _redir("/admin/trainers")
    t = await session.get(Trainer, id) if id else Trainer()
    if t is None:
        flash(request, "Тренер не найден", "err")
        return _redir("/admin/trainers")
    t.name, t.bio, t.regalia, t.active = name.strip(), bio, regalia, active or not id
    if photo is not None and photo.filename:
        t.photo_url = await save_image(photo, "trainers")
    if not id:
        session.add(t)
    await session.flush()
    audit(session, staff.id, "trainer_save", f"trainer:{t.id}", t.name)
    await session.commit()
    flash(request, f"Тренер «{t.name}» сохранён")
    return _redir("/admin/trainers")
