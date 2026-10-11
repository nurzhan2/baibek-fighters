"""Админка сайта (s16): ссылки на сторы и описание для поисковиков, фото сайта, отзывы.
Остальное содержимое сайта (секции, тарифы, расписание, тренеры, новости, контакты) берётся из существующих разделов."""
from fastapi import APIRouter, Depends, File, Form, Request, UploadFile
from fastapi.responses import RedirectResponse
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import flash, render, require
from app.db import get_session
from app.models import Review, Staff
from app.services import app_settings
from app.services.audit import audit
from app.services.site import SITE_SLOT_KEYS, SITE_SLOTS
from app.services.uploads import remove_uploaded, save_image

router = APIRouter()
TABS = ("main", "photos", "reviews")


def _redir(url: str) -> RedirectResponse:
    return RedirectResponse(url, status_code=303)


def _url_ok(v: str) -> bool:
    return not v or v.lower().startswith("https://")


@router.get("/site")
async def site_page(request: Request, tab: str = "main", staff: Staff = Depends(require("admin")),
                    session: AsyncSession = Depends(get_session)):
    tab = tab if tab in TABS else "main"
    reviews = (await session.execute(select(Review).order_by(Review.sort, Review.id.desc()))).scalars().all()
    photos = await app_settings.get(session, "site_photos") or {}
    return await render(request, "site.html", staff, session, active="site", tab=tab, reviews=reviews,
                        slots=SITE_SLOTS, photos=photos)


@router.post("/site/save")
async def site_save(request: Request, staff: Staff = Depends(require("admin")),
                    session: AsyncSession = Depends(get_session)):
    form = await request.form()
    get = lambda k, n=300: str(form.get(k, "")).strip()[:n]  # noqa: E731
    ios, android = get("site_app_store_url"), get("site_google_play_url")
    if not _url_ok(ios) or not _url_ok(android):
        flash(request, "Не сохранено: ссылки на магазины должны начинаться с https://", "err")
        return _redir("/admin/site")
    values = {"site_app_store_url": ios, "site_google_play_url": android,
              "site_description": get("site_description", 300), "site_description_kk": get("site_description_kk", 300)}
    for k, v in values.items():
        await app_settings.set_value(session, k, v)
    audit(session, staff.id, "site_save", "settings")
    await session.commit()
    flash(request, "Сохранено — сайт уже обновился")
    return _redir("/admin/site")


@router.post("/site/photos/{slot}/upload")
async def site_photo_upload(slot: str, request: Request, photo: UploadFile = File(...),
                            staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    if slot not in SITE_SLOT_KEYS or not photo.filename:
        flash(request, "Неизвестный слот или файл не выбран", "err")
        return _redir("/admin/site?tab=photos")
    url = await save_image(photo, "site")
    photos = dict(await app_settings.get(session, "site_photos") or {})
    remove_uploaded(photos.get(slot))
    photos[slot] = url
    await app_settings.set_value(session, "site_photos", photos)
    audit(session, staff.id, "site_photo", slot, url)
    await session.commit()
    flash(request, "Фото заменено")
    return _redir(f"/admin/site?tab=photos#{slot}")


@router.post("/site/photos/{slot}/reset")
async def site_photo_reset(slot: str, request: Request, staff: Staff = Depends(require("admin")),
                           session: AsyncSession = Depends(get_session)):
    photos = dict(await app_settings.get(session, "site_photos") or {})
    if slot in photos:
        remove_uploaded(photos.pop(slot))
        await app_settings.set_value(session, "site_photos", photos)
        audit(session, staff.id, "site_photo_reset", slot)
        await session.commit()
        flash(request, "Вернули встроенное фото")
    return _redir(f"/admin/site?tab=photos#{slot}")


@router.post("/reviews/save")
async def review_save(request: Request, id: int | None = Form(None), author: str = Form(""), caption: str = Form(""),
                      text: str = Form(""), text_kk: str = Form(""), rating: str = Form(""), source_url: str = Form(""),
                      sort: int = Form(0), active: str | None = Form(None), staff: Staff = Depends(require("admin")),
                      session: AsyncSession = Depends(get_session)):
    author, text = author.strip()[:80], text.replace("\r\n", "\n").strip()[:2000]
    source_url = source_url.strip()[:300]
    errors = []
    if not author or not text:
        errors.append("нужны имя автора и текст отзыва")
    if not _url_ok(source_url):
        errors.append("ссылка на оригинал — https://…")
    stars = int(rating) if rating.strip().isdigit() and 1 <= int(rating) <= 5 else None
    if errors:
        flash(request, "Не сохранено: " + "; ".join(errors), "err")
        return _redir("/admin/site?tab=reviews")
    r = await session.get(Review, id) if id else None
    if r is None:
        r = Review(author=author, text=text)
        session.add(r)
    r.author, r.caption, r.text = author, caption.strip()[:120], text
    r.text_kk, r.rating, r.source_url = text_kk.replace("\r\n", "\n").strip()[:2000], stars, source_url or None
    r.sort, r.active = max(0, min(sort, 9999)), active == "on"
    await session.flush()
    audit(session, staff.id, "review_save", f"review:{r.id}")
    await session.commit()
    flash(request, "Отзыв сохранён")
    return _redir("/admin/site?tab=reviews")


@router.post("/reviews/{rid}/delete")
async def review_delete(rid: int, request: Request, staff: Staff = Depends(require("admin")),
                        session: AsyncSession = Depends(get_session)):
    r = await session.get(Review, rid)
    if r is not None:
        await session.delete(r)
        audit(session, staff.id, "review_delete", f"review:{rid}")
        await session.commit()
        flash(request, "Отзыв удалён")
    return _redir("/admin/site?tab=reviews")
