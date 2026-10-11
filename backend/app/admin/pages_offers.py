"""Админка s18: промокоды (владелец — это деньги) и подарочные абонементы (владелец, администратор)."""
from datetime import date, timedelta

from fastapi import APIRouter, Depends, Request
from fastapi.responses import RedirectResponse
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import flash, render, require
from app.db import get_session
from app.models import Gift, Payment, Plan, PromoCode, Section, Staff, User
from app.services import gifts as gifts_svc
from app.services import promos
from app.services.audit import audit
from app.timeutil import local_today

router = APIRouter()


def _redir(url: str) -> RedirectResponse:
    return RedirectResponse(url, status_code=303)


def _date(v) -> date | None:
    try:
        return date.fromisoformat(str(v or "").strip()) if str(v or "").strip() else None
    except ValueError:
        return None


def _int(v) -> int | None:
    v = str(v or "").strip()
    return int(v) if v.isdigit() and len(v) <= 9 else None  # длиннее — не влезет в Integer (был 500)


# ---------- промокоды ----------
@router.get("/promos")
async def promos_page(request: Request, staff: Staff = Depends(require()), session: AsyncSession = Depends(get_session)):
    items = (await session.execute(select(PromoCode).order_by(PromoCode.active.desc(), PromoCode.id.desc()))).scalars().all()
    # использования, выручка и сумма скидок по каждому коду — только оплаченные платежи
    stats = {pid: (n, rev or 0, disc or 0) for pid, n, rev, disc in (await session.execute(
        select(Payment.promo_id, func.count(), func.sum(Payment.amount), func.sum(Payment.discount))
        .where(Payment.promo_id.is_not(None), Payment.status == "paid").group_by(Payment.promo_id))).all()}
    plans = (await session.execute(select(Plan).order_by(Plan.active.desc(), Plan.sort, Plan.id))).scalars().all()
    sections = (await session.execute(select(Section).order_by(Section.sort, Section.id))).scalars().all()
    return await render(request, "promos.html", staff, session, active="promos", items=items, stats=stats,
                        plans=plans, sections=sections, today=local_today())


@router.post("/promos/save")
async def promo_save(request: Request, staff: Staff = Depends(require()), session: AsyncSession = Depends(get_session)):
    form = await request.form()
    pid = _int(form.get("id"))
    code = promos.normalize(str(form.get("code", "")))
    kind = "amount" if form.get("kind") == "amount" else "percent"
    value = _int(form.get("value")) or 0
    errors = []
    if not promos.CODE_RE.match(code):
        errors.append("код — 3–32 символа: латиница, цифры, - и _")
    if kind == "percent" and not 1 <= value <= 100:
        errors.append("скидка в процентах — от 1 до 100")
    if kind == "amount" and not 1 <= value <= 10_000_000:
        errors.append("скидка суммой — от 1 ₸")
    starts, ends = _date(form.get("starts_on")), _date(form.get("ends_on"))
    if starts and ends and ends < starts:
        errors.append("дата окончания раньше начала")
    dup = (await session.execute(select(PromoCode.id).where(PromoCode.code == code))).scalar_one_or_none()
    if dup and dup != pid:
        errors.append(f"код {code} уже есть")
    if errors:
        flash(request, "Не сохранено: " + "; ".join(errors), "err")
        return _redir("/admin/promos")
    p = await session.get(PromoCode, pid) if pid else None
    if p is None:
        p = PromoCode(code=code, value=value, created_by=staff.id)
        session.add(p)
    p.code, p.kind, p.value = code, kind, value
    p.plan_ids = [int(x) for x in form.getlist("plan_ids") if str(x).isdigit()]
    p.section_ids = [int(x) for x in form.getlist("section_ids") if str(x).isdigit()]
    p.starts_on, p.ends_on = starts, ends
    p.max_uses = _int(form.get("max_uses"))
    p.max_uses_per_user = _int(form.get("max_uses_per_user"))
    p.new_only = form.get("new_only") == "on"
    p.active = form.get("active") == "on"
    p.note = str(form.get("note", "")).strip()[:200]
    await session.flush()
    audit(session, staff.id, "promo_save", f"promo:{p.id}",
          f"{p.code}: {p.value}{' %' if kind == 'percent' else ' ₸'}{', выкл' if not p.active else ''}")
    await session.commit()
    flash(request, f"Промокод {p.code} сохранён")
    return _redir("/admin/promos")


@router.post("/promos/{pid}/toggle")
async def promo_toggle(pid: int, request: Request, staff: Staff = Depends(require()),
                       session: AsyncSession = Depends(get_session)):
    p = await session.get(PromoCode, pid)
    if p is not None:
        p.active = not p.active
        audit(session, staff.id, "promo_toggle", f"promo:{p.id}", "вкл" if p.active else "выкл")
        await session.commit()
        flash(request, f"{p.code}: {'включён' if p.active else 'выключен'}")
    return _redir("/admin/promos")


# ---------- подарочные абонементы ----------
GIFT_FILTERS = ("all", "active", "redeemed", "expired", "cancelled")


@router.get("/gifts")
async def gifts_page(request: Request, status: str = "all", staff: Staff = Depends(require("admin")),
                     session: AsyncSession = Depends(get_session)):
    status = status if status in GIFT_FILTERS else "all"
    today = local_today()
    rows = (await session.execute(select(Gift, User.phone).outerjoin(User, User.id == Gift.buyer_user_id)
                                  .where(Gift.status != "pending").order_by(Gift.id.desc()).limit(500))).all()
    items = [(g, phone, gifts_svc.effective_status(g, today)) for g, phone in rows]
    counts = {k: sum(1 for *_, st in items if st == k) for k in GIFT_FILTERS[1:]}
    if status != "all":
        items = [x for x in items if x[2] == status]
    return await render(request, "gifts.html", staff, session, active="gifts", items=items, status=status,
                        counts=counts, status_ru=gifts_svc.STATUS_RU, link=gifts_svc.gift_link)


@router.post("/gifts/{gid}/extend")
async def gift_extend(gid: int, request: Request, staff: Staff = Depends(require("admin")),
                      session: AsyncSession = Depends(get_session)):
    """+30 дней на активацию (получатель не успел). Истёкший подарок снова становится активным."""
    g = await session.get(Gift, gid, with_for_update={"of": Gift})
    if g is None or g.status not in ("active", "expired"):
        flash(request, "Продлить можно только неактивированный подарок", "err")
        return _redir("/admin/gifts")
    g.expires_on = max(g.expires_on, local_today()) + timedelta(days=30)
    g.status = "active"
    audit(session, staff.id, "gift_extend", f"gift:{g.id}", f"{g.code} до {g.expires_on:%d.%m.%Y}")
    await session.commit()
    flash(request, f"Подарок {g.code}: активировать можно до {g.expires_on:%d.%m.%Y}")
    return _redir("/admin/gifts")


@router.post("/gifts/{gid}/cancel")
async def gift_cancel(gid: int, request: Request, staff: Staff = Depends(require("admin")),
                      session: AsyncSession = Depends(get_session)):
    """Отмена неактивированного подарка (например, вернули деньги покупателю) — код перестаёт работать."""
    g = await session.get(Gift, gid, with_for_update={"of": Gift})
    if g is None or g.status not in ("active", "expired"):
        flash(request, "Отменить можно только неактивированный подарок", "err")
        return _redir("/admin/gifts")
    g.status = "cancelled"
    audit(session, staff.id, "gift_cancel", f"gift:{g.id}", g.code)
    await session.commit()
    flash(request, f"Подарок {g.code} отменён — деньги покупателю возвращаются вручную")
    return _redir("/admin/gifts")
