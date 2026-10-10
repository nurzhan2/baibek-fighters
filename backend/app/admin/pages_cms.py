"""CMS (s9): бренд и контакты зала, фото-слоты и тексты приложения, ачивки и пояса, шаблоны уведомлений,
тренажёры, залы/площадки. Всё, что меняется здесь, приложение подтягивает через /app/config без новой сборки."""
import re

from fastapi import APIRouter, Depends, File, Form, Request, UploadFile
from fastapi.responses import JSONResponse, RedirectResponse
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import flash, render, require
from app.db import get_session
from app.models import Achievement, Equipment, Room, ScheduleSlot, Staff
from app.services import app_settings
from app.services.achievements import ensure_catalog
from app.services.app_config import (NOTIF_TEMPLATES, NOTIF_KINDS, SLOT_KEYS, SLOTS, TEXT_KEYS, TEXTS, brand_palette,
                                     valid_hex)
from app.services.audit import audit
from app.services.uploads import remove_uploaded, save_image, save_logo

router = APIRouter()

WEEKDAYS_FULL = ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]
BRAND_PARTS = ("brand", "contacts", "legal", "texts")
DOC_KEYS = ("about_text", "rules_text", "offer_text", "privacy_text")
MAX_DOC = 30_000  # оферта/политика — длинные, но не бесконечные
_PHONE = re.compile(r"^\+?[\d\s()\-]{6,20}$")


def _redir(url: str) -> RedirectResponse:
    return RedirectResponse(url, status_code=303)


def _url_ok(v: str) -> bool:
    return not v or v.lower().startswith(("http://", "https://"))


def _coord(v: str, lim: float) -> bool:
    if not v:
        return True
    try:
        return -lim <= float(v.replace(",", ".")) <= lim
    except ValueError:
        return False


# ---------- бренд, контакты, реквизиты, тексты зала ----------
@router.get("/brand")
async def brand_page(request: Request, tab: str = "brand", staff: Staff = Depends(require()),
                     session: AsyncSession = Depends(get_session)):
    tab = tab if tab in BRAND_PARTS else "brand"
    return await render(request, "brand.html", staff, session, active="brand", tab=tab, weekdays=WEEKDAYS_FULL,
                        palette_now=brand_palette((await app_settings.get(session, "brand_accent")) or ""))


@router.get("/brand/palette")
async def brand_palette_preview(accent: str = "", staff: Staff = Depends(require())):
    """Для живого предпросмотра: палитру считает та же функция, что отдаёт её приложению."""
    return JSONResponse(brand_palette(accent))


@router.post("/brand/save")
async def brand_save(request: Request, part: str = Form(...), logo: UploadFile | None = File(None),
                     staff: Staff = Depends(require()), session: AsyncSession = Depends(get_session)):
    form = await request.form()
    get = lambda k, n=200: str(form.get(k, "")).strip()[:n]  # noqa: E731
    back = f"/admin/brand?tab={part}"
    errors: list[str] = []
    values: dict = {}
    if part == "brand":
        name, accent = get("gym_name", 60), get("brand_accent", 7).upper()
        if not name:
            errors.append("название зала не может быть пустым")
        if not valid_hex(accent):
            errors.append("цвет акцента — в формате #RRGGBB")
        values = {"gym_name": name, "brand_accent": accent}
        if logo is not None and logo.filename:
            old = await app_settings.get(session, "logo_url")
            values["logo_url"] = await save_logo(logo)
            remove_uploaded(old)
        elif form.get("logo_remove") == "on":
            remove_uploaded(await app_settings.get(session, "logo_url"))
            values["logo_url"] = ""
    elif part == "contacts":
        phones = [p.strip() for p in re.split(r"[\n,;]+", get("phones", 400)) if p.strip()]
        bad = [p for p in phones if not _PHONE.match(p)]
        if bad or len(phones) > 5:
            errors.append("телефоны — до 5 номеров, по одному в строке (+7 700 000 00 00)")
        for k in ("map_url",):
            if not _url_ok(get(k, 300)):
                errors.append("ссылка на карту должна начинаться с https://")
        if not _coord(get("geo_lat", 20), 90) or not _coord(get("geo_lng", 20), 180):
            errors.append("координаты — числа: широта −90…90, долгота −180…180")
        hours = [get(f"hours_{i}", 40) for i in range(7)]
        values = {"address": get("address", 200), "address_kk": get("address_kk", 200), "map_url": get("map_url", 300),
                  "geo_lat": get("geo_lat", 20).replace(",", "."), "geo_lng": get("geo_lng", 20).replace(",", "."),
                  "phones": phones, "whatsapp": get("whatsapp", 40), "instagram": get("instagram", 80),
                  "telegram": get("telegram", 80), "work_hours": hours, "work_hours_note": get("work_hours_note", 200)}
        if values["whatsapp"] and not _PHONE.match(values["whatsapp"]):
            errors.append("WhatsApp — номер телефона")
    elif part == "legal":
        bin_ = re.sub(r"\s", "", get("bin", 20))
        if bin_ and not re.fullmatch(r"\d{12}", bin_):
            errors.append("БИН/ИИН — 12 цифр")
        iban = re.sub(r"\s", "", get("iban", 40)).upper()
        if iban and not re.fullmatch(r"KZ[0-9A-Z]{18}", iban):
            errors.append("IBAN — KZ и 18 символов")
        form_ = get("legal_form", 10)
        values = {"legal_form": form_ if form_ in ("ИП", "ТОО") else "ИП", "legal_name": get("legal_name", 160),
                  "bin": bin_, "bank_name": get("bank_name", 120), "iban": iban, "bik": get("bik", 20).upper(),
                  "legal_address": get("legal_address", 240)}
    elif part == "texts":
        for k in DOC_KEYS:
            for key in (k, k + "_kk"):
                v = str(form.get(key, "")).replace("\r\n", "\n").strip()
                if len(v) > MAX_DOC:
                    errors.append(f"текст слишком длинный (до {MAX_DOC} символов)")
                values[key] = v[:MAX_DOC]
    else:
        return _redir("/admin/brand")
    if errors:
        flash(request, "Не сохранено: " + "; ".join(dict.fromkeys(errors)), "err")
        return _redir(back)
    for k, v in values.items():
        await app_settings.set_value(session, k, v)
    audit(session, staff.id, "brand_save", part)
    await session.commit()
    flash(request, "Сохранено — приложение обновится при следующем запуске или в течение нескольких минут")
    return _redir(back)


# ---------- фото-слоты приложения ----------
@router.get("/photos")
async def photos_page(request: Request, staff: Staff = Depends(require("admin")),
                      session: AsyncSession = Depends(get_session)):
    current = await app_settings.get(session, "photo_slots") or {}
    return await render(request, "photos.html", staff, session, active="photos", slots=SLOTS, current=current)


@router.post("/photos/{slot}/upload")
async def photo_upload(slot: str, request: Request, photo: UploadFile = File(...),
                       staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    if slot not in SLOT_KEYS or not photo.filename:
        flash(request, "Неизвестный слот или файл не выбран", "err")
        return _redir("/admin/photos")
    # PNG с прозрачностью (вырезанный боец) остаётся прозрачным: WebP хранит альфа-канал
    url = await save_image(photo, "slots")
    slots = dict(await app_settings.get(session, "photo_slots") or {})
    remove_uploaded(slots.get(slot))
    slots[slot] = url
    await app_settings.set_value(session, "photo_slots", slots)
    audit(session, staff.id, "photo_slot", slot, url)
    await session.commit()
    flash(request, "Фото заменено")
    return _redir(f"/admin/photos#{slot}")


@router.post("/photos/{slot}/reset")
async def photo_reset(slot: str, request: Request, staff: Staff = Depends(require("admin")),
                      session: AsyncSession = Depends(get_session)):
    slots = dict(await app_settings.get(session, "photo_slots") or {})
    if slot in slots:
        remove_uploaded(slots.pop(slot))
        await app_settings.set_value(session, "photo_slots", slots)
        audit(session, staff.id, "photo_slot_reset", slot)
        await session.commit()
        flash(request, "Вернули встроенное фото")
    return _redir(f"/admin/photos#{slot}")


# ---------- тексты приложения ----------
@router.get("/texts")
async def texts_page(request: Request, staff: Staff = Depends(require("admin")),
                     session: AsyncSession = Depends(get_session)):
    current = await app_settings.get(session, "app_strings") or {}
    return await render(request, "texts.html", staff, session, active="texts", texts=TEXTS, current=current)


@router.post("/texts/save")
async def texts_save(request: Request, staff: Staff = Depends(require("admin")),
                     session: AsyncSession = Depends(get_session)):
    form = await request.form()
    out: dict[str, dict[str, str]] = {}
    for key in TEXT_KEYS:
        vals = {lang: str(form.get(f"{key}__{lang}", "")).strip()[:300] for lang in ("ru", "kk")}
        vals = {k: v for k, v in vals.items() if v}
        if vals:
            out[key] = vals
    await app_settings.set_value(session, "app_strings", out)
    audit(session, staff.id, "texts_save", "", f"{len(out)} переопределено")
    await session.commit()
    flash(request, f"Тексты сохранены (своих: {len(out)}; пустое поле = текст из сборки)")
    return _redir("/admin/texts")


# ---------- ачивки и пояса ----------
@router.get("/gamification")
async def gamification_page(request: Request, staff: Staff = Depends(require()),
                            session: AsyncSession = Depends(get_session)):
    await ensure_catalog(session)
    await session.commit()
    items = (await session.execute(select(Achievement).order_by(Achievement.sort, Achievement.id))).scalars().all()
    return await render(request, "gamification.html", staff, session, active="gamification", items=items,
                        belts=await app_settings.get(session, "belts"))


@router.post("/achievements/save")
async def achievements_save(request: Request, staff: Staff = Depends(require()),
                            session: AsyncSession = Depends(get_session)):
    """Названия, описания (ru/kk), иконка и порядок. Условия получения задаются кодом ачивки и не меняются."""
    form = await request.form()
    for a in (await session.execute(select(Achievement))).scalars():
        title = str(form.get(f"title_{a.id}", a.title)).strip()[:80]
        if not title:
            continue
        a.title = title
        a.title_kk = str(form.get(f"title_kk_{a.id}", a.title_kk)).strip()[:80]
        a.description = str(form.get(f"desc_{a.id}", a.description)).strip()[:200]
        a.description_kk = str(form.get(f"desc_kk_{a.id}", a.description_kk)).strip()[:200]
        icon = str(form.get(f"icon_{a.id}", a.icon)).strip()
        a.icon = icon if re.fullmatch(r"[a-z_]{2,32}", icon) else a.icon
        try:
            a.sort = max(0, min(1000, int(form.get(f"sort_{a.id}", a.sort))))
        except ValueError:
            pass
    audit(session, staff.id, "achievements_save")
    await session.commit()
    flash(request, "Ачивки сохранены")
    return _redir("/admin/gamification")


@router.post("/belts/save")
async def belts_save(request: Request, staff: Staff = Depends(require()),
                     session: AsyncSession = Depends(get_session)):
    form = await request.form()
    belts = await app_settings.get(session, "belts")
    out, prev = [], -1
    for i, b in enumerate(belts):
        try:
            visits = int(form.get(f"visits_{i}", b["visits"]))
        except ValueError:
            visits = -1
        if i == 0:
            visits = 0  # первый пояс — с нуля, иначе у новичка нет уровня
        if visits <= prev or visits > 100_000:
            flash(request, "Пороги поясов должны строго возрастать (первый — 0)", "err")
            return _redir("/admin/gamification#belts")
        prev = visits
        out.append({"code": b["code"], "name": str(form.get(f"name_{i}", b["name"])).strip()[:30] or b["name"],
                    "name_kk": str(form.get(f"name_kk_{i}", b.get("name_kk", ""))).strip()[:30], "visits": visits})
    await app_settings.set_value(session, "belts", out)
    audit(session, staff.id, "belts_save")
    await session.commit()
    flash(request, "Пояса сохранены")
    return _redir("/admin/gamification#belts")


# ---------- шаблоны уведомлений ----------
@router.get("/templates")
async def templates_page(request: Request, staff: Staff = Depends(require()),
                         session: AsyncSession = Depends(get_session)):
    current = await app_settings.get(session, "notif_templates") or {}
    return await render(request, "notif_templates.html", staff, session, active="templates",
                        items=NOTIF_TEMPLATES, current=current)


@router.post("/templates/save")
async def templates_save(request: Request, staff: Staff = Depends(require()),
                         session: AsyncSession = Depends(get_session)):
    form = await request.form()
    out = {}
    for kind in NOTIF_KINDS:
        title = str(form.get(f"{kind}__title", "")).strip()[:160]
        body = str(form.get(f"{kind}__body", "")).strip()[:500]
        if title or body:
            out[kind] = {"title": title, "body": body}
    await app_settings.set_value(session, "notif_templates", out)
    audit(session, staff.id, "templates_save", "", f"{len(out)} своих")
    await session.commit()
    flash(request, "Шаблоны сохранены (пустое поле = текст по умолчанию)")
    return _redir("/admin/templates")


# ---------- тренажёры и инвентарь ----------
@router.get("/equipment")
async def equipment_page(request: Request, staff: Staff = Depends(require("admin")),
                         session: AsyncSession = Depends(get_session)):
    items = (await session.execute(select(Equipment).order_by(Equipment.sort, Equipment.id))).scalars().all()
    return await render(request, "equipment.html", staff, session, active="equipment", items=items)


@router.post("/equipment/save")
async def equipment_save(request: Request, id: int | None = Form(None), name: str = Form(""), name_kk: str = Form(""),
                         quantity: int = Form(1), muscle_group: str = Form(""), sort: int = Form(0),
                         active: bool = Form(False), photo: UploadFile | None = File(None),
                         staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    if not name.strip() or not 0 <= quantity <= 1000 or not 0 <= sort <= 10000:
        flash(request, "Укажите название; количество 0–1000", "err")
        return _redir("/admin/equipment")
    e = await session.get(Equipment, id) if id else Equipment()
    if e is None:
        flash(request, "Тренажёр не найден", "err")
        return _redir("/admin/equipment")
    e.name, e.name_kk, e.quantity = name.strip()[:120], name_kk.strip()[:120], quantity
    e.muscle_group, e.sort, e.active = muscle_group.strip()[:80], sort, active or not id
    if photo is not None and photo.filename:
        old = e.photo_url
        e.photo_url = await save_image(photo, "equipment")
        remove_uploaded(old)
    if not id:
        session.add(e)
    await session.flush()
    audit(session, staff.id, "equipment_save", f"equipment:{e.id}", e.name)
    await session.commit()
    flash(request, f"«{e.name}» сохранён")
    return _redir("/admin/equipment")


@router.post("/equipment/{eid}/delete")
async def equipment_delete(eid: int, staff: Staff = Depends(require("admin")),
                           session: AsyncSession = Depends(get_session)):
    e = await session.get(Equipment, eid)
    if e is not None:
        remove_uploaded(e.photo_url)
        await session.delete(e)
        audit(session, staff.id, "equipment_delete", f"equipment:{eid}", e.name)
        await session.commit()
    return _redir("/admin/equipment")


# ---------- залы / площадки ----------
@router.post("/rooms/save")
async def room_save(request: Request, id: int | None = Form(None), name: str = Form(""), name_kk: str = Form(""),
                    sort: int = Form(0), active: bool = Form(False), staff: Staff = Depends(require("admin")),
                    session: AsyncSession = Depends(get_session)):
    if not name.strip() or not 0 <= sort <= 10000:
        flash(request, "Укажите название зала", "err")
        return _redir("/admin/schedule#rooms")
    # сравниваем в Python: lower() в PostgreSQL зависит от локали базы и не всегда понимает кириллицу
    clash = next((r for r in (await session.execute(select(Room))).scalars()
                  if r.name.casefold() == name.strip().casefold()), None)
    if clash is not None and clash.id != id:
        flash(request, "Зал с таким названием уже есть", "err")
        return _redir("/admin/schedule#rooms")
    r = await session.get(Room, id) if id else Room()
    if r is None:
        return _redir("/admin/schedule#rooms")
    r.name, r.name_kk, r.sort, r.active = name.strip()[:60], name_kk.strip()[:60], sort, active or not id
    if not id:
        session.add(r)
    await session.flush()
    # текстовое поле слотов держим в синхроне — его читают старые сборки
    await session.execute(update(ScheduleSlot).where(ScheduleSlot.room_id == r.id).values(room=r.name))
    audit(session, staff.id, "room_save", f"room:{r.id}", r.name)
    await session.commit()
    flash(request, f"Зал «{r.name}» сохранён")
    return _redir("/admin/schedule#rooms")
