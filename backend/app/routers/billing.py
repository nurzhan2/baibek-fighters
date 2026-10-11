"""Тарифы, мои абонементы, покупка и оплата."""
import hashlib
import hmac
import json
from datetime import timedelta

from fastapi import APIRouter, Depends, Request
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.db import get_session
from app.deps import api_error, current_user, own_profile
from app.models import Membership, Payment, Plan, Profile, User

IAP_METHODS = ("apple_iap", "google_iap")
from app.services.memberships import membership_dict, membership_query, profile_memberships, record_sale
from app.services import promos
from app.services.payments import ProviderResult, ProviderUnavailable, get_provider
from app.timeutil import local_today, now_utc

RETRY_WINDOW = timedelta(seconds=90)  # окно, в котором одинаковая покупка считается повтором, а не новой

router = APIRouter(tags=["billing"])


def plan_dict(p: Plan) -> dict:
    promo = p.old_price is not None and p.old_price > p.price and (p.promo_until is None or p.promo_until >= local_today())
    return {"id": p.id, "name": p.name, "name_kk": p.name_kk, "description": p.description,
            "description_kk": p.description_kk, "section_ids": list(p.section_ids), "audience": p.audience,
            "price": p.price, "visits": p.visits, "duration_days": p.duration_days,
            "start_on_first_visit": p.start_on_first_visit,
            # акция: старая цена зачёркнута; после promo_until ярлык и старая цена исчезают сами
            "old_price": p.old_price if promo else None, "promo_label": p.promo_label if promo else "",
            "promo_label_kk": p.promo_label_kk if promo else "",
            "promo_until": p.promo_until.isoformat() if promo and p.promo_until else None}


def payment_dict(p: Payment) -> dict:
    return {"id": p.id, "profile_id": p.profile_id, "plan_id": p.plan_id, "plan_name": p.plan.name if p.plan else None,
            "membership_id": p.membership_id, "amount": p.amount, "method": p.method, "status": p.status,
            "discount": p.discount or 0, "promo": bool(p.promo_id), "gift": bool(p.gift_id),
            "created_at": p.created_at.isoformat(), "paid_at": p.paid_at.isoformat() if p.paid_at else None}


@router.get("/plans")
async def list_plans(section_id: int | None = None, session: AsyncSession = Depends(get_session),
                     user: User = Depends(current_user)):
    q = select(Plan).where(Plan.active.is_(True)).order_by(Plan.sort, Plan.id)
    if section_id is not None:
        q = q.where(Plan.section_ids.any(section_id))
    return {"items": [plan_dict(p) for p in (await session.execute(q)).scalars()]}


@router.get("/memberships")
async def my_memberships(profile_id: int | None = None, user: User = Depends(current_user),
                         session: AsyncSession = Depends(get_session)):
    p = await own_profile(session, user, profile_id)
    return {"items": [membership_dict(m) for m in await profile_memberships(session, p.id)]}


async def _own_membership(session: AsyncSession, user: User, membership_id: int) -> Membership:
    m = (await session.execute(membership_query().join(Profile, Profile.id == Membership.profile_id).where(
        Membership.id == membership_id, Profile.user_id == user.id))).scalar_one_or_none()
    if m is None:
        raise api_error(404, "membership_not_found", "Абонемент не найден")
    return m


@router.get("/memberships/{membership_id}")
async def get_membership(membership_id: int, user: User = Depends(current_user),
                         session: AsyncSession = Depends(get_session)):
    m = await _own_membership(session, user, membership_id)
    return membership_dict(m)


class PurchaseBody(BaseModel):
    plan_id: int
    profile_id: int | None = None
    provider: str | None = None  # mock / kaspi / freedompay; по умолчанию из .env
    promo_code: str | None = Field(None, max_length=32)  # s18


class PromoCheckBody(BaseModel):
    code: str = Field(max_length=32)
    plan_id: int


async def price_for(session: AsyncSession, user: User, plan: Plan, promo_code: str | None, *,
                    lock: bool = False) -> dict:
    """Итоговая цена для клиента: реферальная скидка первой покупки и промокод не суммируются — берётся лучшая.
    Неверный промокод — ошибка (клиент ввёл его явно и должен узнать, что он не сработал)."""
    ref_amount = plan.price
    if user.discount_percent:
        ref_amount = plan.price * (100 - max(0, min(100, user.discount_percent))) // 100
    res = {"price": plan.price, "amount": ref_amount, "discount": plan.price - ref_amount,
           "applied": "referral" if ref_amount < plan.price else None, "promo": None, "promo_id": None}
    if promo_code and promos.normalize(promo_code):
        q = await promos.quote(session, promo_code, plan, user.id, lock=lock)
        res["promo"] = q.as_dict()
        if q.amount < ref_amount:  # при равенстве промокод ничего не даёт — не тратим его использование
            res.update(amount=q.amount, discount=q.discount, applied="promo", promo_id=q.promo.id)
    return res


@router.post("/promo/check")
async def promo_check(body: PromoCheckBody, user: User = Depends(current_user),
                      session: AsyncSession = Depends(get_session)):
    """Проверка промокода при оформлении: итоговая сумма или ошибка promo_* (§5 API)."""
    plan = await session.get(Plan, body.plan_id)
    if plan is None or not plan.active:
        raise api_error(404, "plan_not_found", "Тариф не найден")
    res = await price_for(session, user, plan, body.code)
    res.pop("promo_id")
    return res


@router.post("/payments", status_code=201)
async def purchase(body: PurchaseBody, user: User = Depends(current_user),
                   session: AsyncSession = Depends(get_session)):
    """Покупка/продление. Для mock абонемент создаётся сразу; для боевых провайдеров
    платёж остаётся pending до вебхука (пока заглушки → 501)."""
    profile = await own_profile(session, user, body.profile_id)
    plan = await session.get(Plan, body.plan_id)
    if plan is None or not plan.active:
        raise api_error(404, "plan_not_found", "Тариф не найден")
    try:
        # провайдера выбирает сервер: иначе клиент в проде прислал бы provider=mock и получил абонемент бесплатно
        provider = get_provider(body.provider if settings.is_dev else None)
    except ProviderUnavailable as e:
        raise api_error(400, "provider_unknown", str(e))
    # скидка по реферальному коду действует на первую покупку
    # строка пользователя блокируем: две параллельные покупки иначе обе получили бы скидку и дважды наградили пригласившего
    await session.execute(select(User.id).where(User.id == user.id).with_for_update())
    await session.refresh(user)
    price = await price_for(session, user, plan, body.promo_code, lock=True)
    # повтор после обрыва связи (ответ не дошёл, клиент жмёт «Оплатить» снова): тот же платёж за последние минуты — отдаём его
    dup = (await session.execute(select(Payment).where(
        Payment.user_id == user.id, Payment.profile_id == profile.id, Payment.plan_id == plan.id,
        Payment.amount == price["amount"], Payment.method == provider.name, Payment.gift_id.is_(None),
        Payment.status.in_(("paid", "pending")), Payment.created_at >= now_utc() - RETRY_WINDOW)
        .order_by(Payment.id.desc()).limit(1))).scalars().first()
    if dup is not None:
        membership = await session.get(Membership, dup.membership_id) if dup.membership_id else None
        return {"payment": payment_dict(dup), "redirect_url": None,
                "membership": membership_dict(membership) if membership else None}
    payment, _ = await record_sale(session, profile, plan, method=provider.name, amount=price["amount"],
                                   status="pending", promo_id=price["promo_id"], discount=price["discount"])
    if price["amount"] == 0:  # промокод 100 % — платить нечего, провайдеру нулевую сумму не отправляем
        result = ProviderResult(status="paid", external_id=f"free-{payment.id}", redirect_url=None)
    else:
        try:
            result = await provider.create(payment)
        except ProviderUnavailable as e:
            await session.rollback()
            raise api_error(501, "provider_unavailable", str(e))
    payment.external_id = result.external_id
    if result.status == "paid":
        from app.services.memberships import fulfil_payment
        await fulfil_payment(session, payment, profile, plan)
    await session.commit()
    await session.refresh(payment)
    membership = await session.get(Membership, payment.membership_id) if payment.membership_id else None
    return {"payment": payment_dict(payment), "redirect_url": result.redirect_url,
            "membership": membership_dict(membership) if membership else None}


@router.get("/payments")
async def my_payments(profile_id: int | None = None, user: User = Depends(current_user),
                      session: AsyncSession = Depends(get_session)):
    # подписка ИИ (apple_iap/google_iap) — не оплата абонемента, её управляют в сторе
    q = select(Payment).where(Payment.user_id == user.id, Payment.method.notin_(IAP_METHODS)).order_by(Payment.id.desc()).limit(100)
    if profile_id is not None:
        p = await own_profile(session, user, profile_id)
        q = q.where(Payment.profile_id == p.id)
    return {"items": [payment_dict(p) for p in (await session.execute(q)).scalars()]}


def _webhook_secret(provider: str) -> str:
    return {"kaspi": settings.kaspi_webhook_secret, "freedompay": settings.freedompay_webhook_secret}.get(provider, "")


@router.post("/payments/webhook/{provider}")
async def payment_webhook(provider: str, request: Request, session: AsyncSession = Depends(get_session)):
    """Результат онлайн-оплаты от провайдера. Подпись — HMAC-SHA256 от СЫРОГО тела запроса, секрет из env,
    заголовок `X-Signature` (hex). Без секрета приём выключен (503): подделать «оплачено» нельзя.
    Тело: {"external_id": "...", "status": "paid"|"failed", "amount": 20000}. Точный формат конкретного провайдера
    сопоставим при получении договора (docs/DECISIONS.md, s15) — проверка подписи и идемпотентность от этого не зависят."""
    if provider not in ("kaspi", "freedompay"):
        raise api_error(404, "provider_unknown", "Неизвестный провайдер")
    secret = _webhook_secret(provider)
    if not secret:
        raise api_error(503, "webhook_not_configured", "Приём уведомлений провайдера не настроен")
    raw = await request.body()
    expected = hmac.new(secret.encode(), raw, hashlib.sha256).hexdigest()
    if not hmac.compare_digest(request.headers.get("x-signature", "").strip().lower(), expected):
        raise api_error(401, "bad_signature", "Неверная подпись")
    try:
        data = json.loads(raw)
        external_id, status = str(data["external_id"]), str(data["status"]).lower()
    except (ValueError, KeyError, TypeError) as e:
        raise api_error(400, "bad_request", "Некорректное уведомление") from e
    # строку платежа блокируем: повторная доставка уведомления параллельно с первой не создаст второй абонемент
    payment = (await session.execute(select(Payment).where(
        Payment.external_id == external_id, Payment.method == provider).with_for_update(of=Payment))).scalars().first()
    if payment is None:
        raise api_error(404, "payment_not_found", "Платёж не найден")
    if payment.status == "paid":
        return {"ok": True, "result": "already_paid"}
    if status in ("paid", "success", "ok"):
        amount = data.get("amount")
        try:
            amount_ok = amount is None or int(amount) == payment.amount
        except (TypeError, ValueError):
            amount_ok = False
        if not amount_ok:
            raise api_error(400, "amount_mismatch", "Сумма не совпадает с платежом")
        profile = await session.get(Profile, payment.profile_id) if payment.profile_id else None
        plan = await session.get(Plan, payment.plan_id) if payment.plan_id else None
        if profile is None or plan is None:
            raise api_error(409, "payment_orphan", "Профиль или тариф удалён")
        from app.services.memberships import fulfil_payment
        await fulfil_payment(session, payment, profile, plan)
        result = "paid"
    else:
        payment.status = "failed"
        result = "failed"
        from app.services.tg_events import on_payment_failed
        await on_payment_failed(session, payment)
    await session.commit()
    return {"ok": True, "result": result}
