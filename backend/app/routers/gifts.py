"""Подарочные абонементы (s18): купить в подарок, мои подарки, предпросмотр по коду, активация."""
from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy import or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.db import get_session
from app.deps import api_error, current_user, own_profile
from app.models import Gift, Payment, Plan, User
from app.routers.auth import normalize_phone
from app.routers.billing import RETRY_WINDOW, payment_dict, price_for
from app.services import gifts as gifts_svc
from app.services.memberships import fulfil_payment, record_sale
from app.services.payments import ProviderResult, ProviderUnavailable, get_provider
from app.timeutil import local_today, now_utc

router = APIRouter(tags=["gifts"])


class GiftBody(BaseModel):
    plan_id: int
    recipient_name: str = Field(min_length=1, max_length=120)
    recipient_phone: str = Field(max_length=32)
    message: str = Field("", max_length=500)
    promo_code: str | None = Field(None, max_length=32)
    provider: str | None = None


@router.post("/gifts", status_code=201)
async def buy_gift(body: GiftBody, user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    """Покупка абонемента в подарок. Оплата — как обычная покупка (mock сразу, боевые провайдеры — вебхуком);
    после оплаты подарок получает код и ссылку, которые покупатель отправляет получателю."""
    plan = await session.get(Plan, body.plan_id)
    if plan is None or not plan.active:
        raise api_error(404, "plan_not_found", "Тариф не найден")
    phone = normalize_phone(body.recipient_phone)
    name = body.recipient_name.strip()
    if not name:
        raise api_error(422, "name_required", "Укажите имя получателя")
    try:
        provider = get_provider(body.provider if settings.is_dev else None)
    except ProviderUnavailable as e:
        raise api_error(400, "provider_unknown", str(e))
    await session.execute(select(User.id).where(User.id == user.id).with_for_update())
    await session.refresh(user)
    price = await price_for(session, user, plan, body.promo_code, lock=True)
    own = await own_profile(session, user, None)
    # повтор после обрыва связи: такой же подарок (тот же получатель, тариф, сумма) за последние минуты — отдаём его
    dup = (await session.execute(select(Gift).where(
        Gift.buyer_user_id == user.id, Gift.plan_id == plan.id, Gift.recipient_phone == phone,
        Gift.amount == price["amount"], Gift.status.in_(("pending", "active")),
        Gift.created_at >= now_utc() - RETRY_WINDOW).order_by(Gift.id.desc()).limit(1))).scalars().first()
    if dup is not None:
        pay = (await session.execute(select(Payment).where(Payment.gift_id == dup.id).order_by(Payment.id.desc())
                                     .limit(1))).scalars().first()
        if pay is not None:
            return {"gift": gifts_svc.gift_dict(dup, mine=True), "payment": payment_dict(pay), "redirect_url": None}
    g = Gift(code=await gifts_svc.unique_code(session), buyer_user_id=user.id, plan_id=plan.id, plan_name=plan.name,
             amount=price["amount"], recipient_name=name, recipient_phone=phone, message=body.message.strip(),
             status="pending", expires_on=await gifts_svc.expiry_date(session))
    session.add(g)
    await session.flush()
    payment, _ = await record_sale(session, own, plan, method=provider.name, amount=price["amount"], status="pending",
                                   promo_id=price["promo_id"], discount=price["discount"], gift_id=g.id)
    if price["amount"] == 0:  # промокод 100 % — платить нечего
        result = ProviderResult(status="paid", external_id=f"free-{payment.id}", redirect_url=None)
    else:
        try:
            result = await provider.create(payment)
        except ProviderUnavailable as e:
            await session.rollback()
            raise api_error(501, "provider_unavailable", str(e))
    payment.external_id = result.external_id
    if result.status == "paid":
        await fulfil_payment(session, payment, own, plan)
    await session.commit()
    await session.refresh(g)
    await session.refresh(payment)
    return {"gift": gifts_svc.gift_dict(g, mine=True), "payment": payment_dict(payment),
            "redirect_url": result.redirect_url}


@router.get("/gifts")
async def my_gifts(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    """sent — купленные мной (кроме неоплаченных); received — подаренные на мой номер и ещё не активированные."""
    today = local_today()
    sent = (await session.execute(select(Gift).where(Gift.buyer_user_id == user.id, Gift.status != "pending")
                                  .order_by(Gift.id.desc()).limit(50))).scalars().all()
    received = (await session.execute(select(Gift).where(
        Gift.recipient_phone == user.phone, Gift.status == "active",
        or_(Gift.buyer_user_id.is_(None), Gift.buyer_user_id != user.id)).order_by(Gift.id.desc()))).scalars().all()
    return {"sent": [gifts_svc.gift_dict(g, mine=True, today=today) for g in sent],
            "received": [gifts_svc.gift_dict(g, mine=False, today=today, from_name=await gifts_svc.buyer_name(session, g))
                         for g in received if gifts_svc.effective_status(g, today) == "active"]}


@router.get("/gifts/{code}")
async def gift_preview(code: str, user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    """Что внутри подарка — перед активацией (код знает только получатель)."""
    g = (await session.execute(select(Gift).where(Gift.code == gifts_svc.normalize(code)))).scalar_one_or_none()
    if g is None or g.status in ("pending", "cancelled"):
        raise api_error(404, "gift_not_found", "Подарок с таким кодом не найден")
    plan = await session.get(Plan, g.plan_id) if g.plan_id else None
    d = gifts_svc.gift_dict(g, mine=g.buyer_user_id == user.id, from_name=await gifts_svc.buyer_name(session, g))
    d["plan"] = None if plan is None else {"visits": plan.visits, "duration_days": plan.duration_days,
                                           "section_ids": list(plan.section_ids)}
    return d


class RedeemBody(BaseModel):
    code: str = Field(max_length=20)
    profile_id: int | None = None


@router.post("/gifts/redeem")
async def redeem_gift(body: RedeemBody, user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    profile = await own_profile(session, user, body.profile_id)
    g, membership = await gifts_svc.redeem(session, body.code, profile)
    await session.commit()
    return {"gift": gifts_svc.gift_dict(g, mine=False), "membership": membership}
