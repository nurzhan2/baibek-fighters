"""Секции, расписание (недельная сетка, залы, исключения на дату), тарифы, тренеры."""
import re
from datetime import date, time, timedelta

from fastapi import APIRouter, Depends, File, Form, HTTPException, Request, UploadFile
from fastapi.responses import RedirectResponse
from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import allowed_section_ids, current_staff, flash, render, require
from app.db import get_session
from app.models import (Booking, Plan, Room, ScheduleSlot, Section, SectionTrainer, SlotCancellation, Staff, Trainer)
from app.services.audit import audit
from app.services.booking_cleanup import cancel_future_bookings
from app.services.broadcast import notify_many, section_user_ids
from app.services.notifications import notify
from app.services.schedule import slots_for_range
from app.services import app_settings
from app.services.app_config import notif_text
from app.services.uploads import remove_uploaded, save_image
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
async def section_save(request: Request, id: int | None = Form(None), name: str = Form(...), name_kk: str = Form(""),
                       description: str = Form(""), description_kk: str = Form(""), color: str = Form("#E10600"),
                       icon: str = Form("sports_mma"), capacity: int = Form(20), requires_booking: bool = Form(False),
                       is_kids: bool = Form(False), active: bool = Form(False), sort: int = Form(0),
                       age_min: str = Form(""), age_max: str = Form(""), trainer_ids: list[int] = Form([]),
                       photo: UploadFile | None = File(None), photo_remove: bool = Form(False),
                       staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    name = name.strip()
    if not name or not 1 <= capacity <= 1000 or not 0 <= sort <= 10000:
        flash(request, "Укажите название и вместимость от 1 до 1000", "err")
        return _redir("/admin/sections")
    ages = []
    for v in (age_min.strip(), age_max.strip()):
        if v and (not v.isdigit() or not 0 <= int(v) <= 99):
            flash(request, "Возраст — число от 0 до 99", "err")
            return _redir("/admin/sections")
        ages.append(int(v) if v else None)
    if ages[0] is not None and ages[1] is not None and ages[0] > ages[1]:
        flash(request, "Возраст «от» больше, чем «до»", "err")
        return _redir("/admin/sections")
    if not re.fullmatch(r"#[0-9A-Fa-f]{6}", color):
        color = "#51D33A"
    s = await session.get(Section, id) if id else Section()
    if s is None:
        flash(request, "Секция не найдена", "err")
        return _redir("/admin/sections")
    s.name, s.name_kk, s.color, s.icon = name[:80], name_kk.strip()[:80], color, icon.strip()[:32] or "sports_mma"
    s.description, s.description_kk = description.strip(), description_kk.strip()
    s.capacity, s.requires_booking, s.is_kids, s.active, s.sort = capacity, requires_booking, is_kids, active or not id, sort
    s.age_min, s.age_max = ages
    if photo is not None and photo.filename:
        old = s.photo_url
        s.photo_url = await save_image(photo, "sections")
        remove_uploaded(old)
    elif photo_remove and s.photo_url:
        remove_uploaded(s.photo_url)
        s.photo_url = None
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
    rooms = (await session.execute(select(Room).order_by(Room.sort, Room.id))).scalars().all()
    cancels = {(c.slot_id, c.date): c for c in (await session.execute(select(SlotCancellation).where(
        SlotCancellation.date >= monday, SlotCancellation.date <= monday + timedelta(days=6)))).scalars()}
    return await render(request, "schedule.html", staff, session, active="schedule", days=days, monday=monday,
                        dates=[monday + timedelta(days=i) for i in range(7)], sections=sections, trainers=trainers,
                        section_id=section_id, trainer_id=trainer_id, cancels=cancels, rooms=rooms,
                        prev=monday - timedelta(days=7), nxt=monday + timedelta(days=7), today=local_today(),
                        can_edit=staff.role in ("owner", "admin"))


@router.post("/schedule/slot/save")
async def slot_save(request: Request, id: int | None = Form(None), section_id: int = Form(...),
                    trainer_id: int | None = Form(None), weekday: int = Form(...), start_time: str = Form(...),
                    end_time: str = Form(...), room_id: int | None = Form(None), capacity: int | None = Form(None),
                    back: str = Form("/admin/schedule"), staff: Staff = Depends(require("admin")),
                    session: AsyncSession = Depends(get_session)):
    try:
        start, end = _to_time(start_time), _to_time(end_time)
    except ValueError:
        start = end = time(0, 0)
    section = await session.get(Section, section_id)
    room = await session.get(Room, room_id) if room_id else None
    if section is None or not 0 <= weekday <= 6 or end <= start or (capacity is not None and not 0 <= capacity <= 1000) \
            or (room_id and room is None):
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
        room_changed = old.room_id != (room.id if room else None)
        if moved and old.valid_from < today:
            # перенос: старое расписание остаётся в истории (для стрика), новое действует с сегодня
            old.valid_to = today - timedelta(days=1)
            slot = ScheduleSlot(valid_from=today)
            session.add(slot)
        else:
            slot = old
        # записи на прежнее время уже не соответствуют сетке — отменим их после сохранения слота и предупредим
        moved_from = old.id if moved else None
        changed_time = moved or room_changed
    else:
        slot = ScheduleSlot(valid_from=today)
        session.add(slot)
        changed_time = True
    slot.section_id, slot.trainer_id, slot.weekday = section_id, trainer_id or None, weekday
    slot.start_time, slot.end_time, slot.capacity = start, end, capacity or None
    slot.room_id, slot.room = (room.id, room.name) if room else (None, "")
    slot.valid_to = None
    await session.flush()
    if moved_from is not None:
        await cancel_future_bookings(session, slot_ids=[moved_from], title="Занятие перенесено",
                                     body=f"{section.name}: время занятия изменилось, запись отменена. Запишитесь заново")
    audit(session, staff.id, "slot_save", f"slot:{slot.id}", f"{section.name} {weekday} {start_time}-{end_time}")
    if changed_time:
        from app.admin.common import WEEKDAYS
        cfg = await app_settings.get_all(session)
        where = f" · {room.name}" if room else ""
        await notify_many(session, await section_user_ids(session, section_id), "schedule",
                          *notif_text(cfg, "schedule", section=section.name,
                                      slot=f"{WEEKDAYS[weekday]} {start:%H:%M}–{end:%H:%M}{where}"))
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
    if exists is not None and exists.kind == "change":  # было изменение на эту дату — превращаем в отмену
        await session.delete(exists)
        await session.flush()
        exists = None
    if exists is None:
        session.add(SlotCancellation(slot_id=slot_id, date=day, reason=reason[:200], created_by=staff.id))
        for b in (await session.execute(select(Booking).where(
                Booking.slot_id == slot_id, Booking.date == day, Booking.status != "cancelled"))).scalars():
            b.status = "cancelled"
        cfg = await app_settings.get_all(session)
        title, text = notif_text(cfg, "cancellation", section=slot.section.name, date=f"{day:%d.%m}",
                                 time=f"{slot.start_time:%H:%M}", reason=f" ({reason})" if reason else "")
        await notify_many(session, await section_user_ids(session, slot.section_id), "cancellation",
                          title, text, {"slot_id": slot_id, "date": day.isoformat()})
        audit(session, staff.id, "slot_cancel", f"slot:{slot_id}", f"{day} {reason}")
        from app.services.tg_events import on_cancel
        on_cancel(session, section=slot.section, day=day, start=slot.start_time, reason=reason.strip(), staff_id=staff.id)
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
                    name_kk: str = Form(""), description_kk: str = Form(""), audience: str = Form("all"),
                    section_ids: list[int] = Form([]), price: int = Form(...), visits: str = Form(""),
                    duration_days: int = Form(30), start_on_first_visit: bool = Form(False), active: bool = Form(False), sort: int = Form(0),
                    old_price: str = Form(""), promo_label: str = Form(""), promo_label_kk: str = Form(""),
                    promo_until: str = Form(""),
                    staff: Staff = Depends(require()), session: AsyncSession = Depends(get_session)):
    visits = visits.strip()
    old_price, promo_until = old_price.strip(), promo_until.strip()
    if (audience not in ("all", "adults", "kids") or (old_price and (not old_price.isdigit() or int(old_price) <= price
                                                                     or int(old_price) > 10_000_000))):
        flash(request, "Акция: старая цена должна быть больше текущей (или пусто); аудитория — все/взрослые/дети", "err")
        return _redir("/admin/plans")
    try:
        promo_date = date.fromisoformat(promo_until) if promo_until else None
    except ValueError:
        flash(request, "Дата окончания акции — в формате ГГГГ-ММ-ДД", "err")
        return _redir("/admin/plans")
    if (not section_ids or not name.strip() or not 0 <= price <= 10_000_000 or not 1 <= duration_days <= 3650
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
    p.name, p.description, p.section_ids, p.price = name.strip()[:120], description.strip(), sorted(set(section_ids)), price
    p.name_kk, p.description_kk, p.audience = name_kk.strip()[:120], description_kk.strip(), audience
    p.old_price, p.promo_until = (int(old_price) if old_price else None), promo_date
    p.promo_label, p.promo_label_kk = promo_label.strip()[:60], promo_label_kk.strip()[:60]
    p.visits = int(visits) if visits else None  # пусто = безлимит
    p.duration_days = duration_days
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
    sections = (await session.execute(select(Section).order_by(Section.sort, Section.id))).scalars().all()
    by_trainer = {t.id: [s for s in sections if t in s.trainers] for t in trainers}
    return await render(request, "trainers.html", staff, session, active="trainers", trainers=trainers,
                        sections=sections, by_trainer=by_trainer)


@router.post("/trainers/save")
async def trainer_save(request: Request, id: int | None = Form(None), name: str = Form(...), bio: str = Form(""),
                       regalia: str = Form(""), active: bool = Form(False), photo: UploadFile | None = File(None),
                       photo_remove: bool = Form(False), sort: int = Form(0), section_ids: list[int] = Form([]),
                       staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    if not 0 <= sort <= 10000:
        sort = 0
    if not name.strip():
        flash(request, "Укажите имя тренера", "err")
        return _redir("/admin/trainers")
    t = await session.get(Trainer, id) if id else Trainer()
    if t is None:
        flash(request, "Тренер не найден", "err")
        return _redir("/admin/trainers")
    t.name, t.bio, t.regalia, t.active, t.sort = name.strip()[:120], bio.strip(), regalia.strip(), active or not id, sort
    if photo is not None and photo.filename:
        old = t.photo_url
        t.photo_url = await save_image(photo, "trainers")
        remove_uploaded(old)
    elif photo_remove and t.photo_url:
        remove_uploaded(t.photo_url)
        t.photo_url = None  # без фото приложение показывает инициалы
    if not id:
        session.add(t)
    await session.flush()
    # секции тренера редактируются и здесь, и в карточке секции — это одна и та же связь
    await session.execute(delete(SectionTrainer).where(SectionTrainer.trainer_id == t.id))
    known = set((await session.execute(select(Section.id).where(Section.id.in_(section_ids)))).scalars()) if section_ids else set()
    for sid in known:
        session.add(SectionTrainer(section_id=sid, trainer_id=t.id))
    audit(session, staff.id, "trainer_save", f"trainer:{t.id}", t.name)
    await session.commit()
    flash(request, f"Тренер «{t.name}» сохранён")
    return _redir("/admin/trainers")


@router.post("/schedule/slot/{slot_id}/change")
async def slot_change(slot_id: int, request: Request, day: date = Form(...), trainer_id: int | None = Form(None),
                      start_time: str = Form(""), end_time: str = Form(""), room_id: int | None = Form(None),
                      reason: str = Form(""), back: str = Form("/admin/schedule"),
                      staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    """Изменение одного занятия на дату (перенос времени, замена тренера, другой зал) без правки недельной сетки.
    Записанным и клиентам секции уходит пуш."""
    slot = await session.get(ScheduleSlot, slot_id)
    if slot is None:
        return _redir(back)
    try:
        start = _to_time(start_time) if start_time.strip() else None
        end = _to_time(end_time) if end_time.strip() else None
    except ValueError:
        start = end = time(0, 0)
    eff_start, eff_end = start or slot.start_time, end or slot.end_time
    trainer = await session.get(Trainer, trainer_id) if trainer_id else None
    room = await session.get(Room, room_id) if room_id else None
    if eff_end <= eff_start or (trainer_id and trainer is None) or (room_id and room is None) or day < local_today():
        flash(request, "Проверьте время (конец позже начала), тренера, зал и дату (не в прошлом)", "err")
        return _redir(back)
    changes = []
    if (eff_start, eff_end) != (slot.start_time, slot.end_time):
        changes.append(f"время {eff_start:%H:%M}–{eff_end:%H:%M}")
    if trainer and trainer.id != slot.trainer_id:
        changes.append(f"тренер {trainer.name}")
    if room and room.id != slot.room_id:
        changes.append(f"зал {room.name}")
    exc = (await session.execute(select(SlotCancellation).where(
        SlotCancellation.slot_id == slot_id, SlotCancellation.date == day))).scalar_one_or_none()
    if not changes:
        if exc is not None and exc.kind == "change":  # всё вернули как в сетке — исключение больше не нужно
            await session.delete(exc)
            audit(session, staff.id, "slot_change_reset", f"slot:{slot_id}", str(day))
            await session.commit()
            flash(request, "Занятие на эту дату снова идёт по сетке")
        else:
            flash(request, "Ничего не изменилось", "err")
        return _redir(back)
    if exc is None:
        exc = SlotCancellation(slot_id=slot_id, date=day, created_by=staff.id)
        session.add(exc)
    exc.kind, exc.reason = "change", reason.strip()[:200]
    exc.start_time = start if start and start != slot.start_time else None
    exc.end_time = end if end and end != slot.end_time else None
    exc.trainer_id = trainer.id if trainer and trainer.id != slot.trainer_id else None
    exc.room_id = room.id if room and room.id != slot.room_id else None
    await session.flush()
    cfg = await app_settings.get_all(session)
    change = ", ".join(changes) + (f" ({reason.strip()})" if reason.strip() else "")
    title, body = notif_text(cfg, "schedule_change", section=slot.section.name, date=f"{day:%d.%m}", change=change)
    booked = {b.profile.user_id for b in (await session.execute(select(Booking).where(
        Booking.slot_id == slot_id, Booking.date == day, Booking.status != "cancelled"))).scalars()}
    users = sorted(set(await section_user_ids(session, slot.section_id)) | booked)
    await notify_many(session, users, "schedule", title, body, {"slot_id": slot_id, "date": day.isoformat()})
    audit(session, staff.id, "slot_change", f"slot:{slot_id}", f"{day} {change}")
    await session.commit()
    flash(request, f"Изменение на {day:%d.%m} сохранено, клиенты уведомлены: {len(users)}")
    return _redir(back)
