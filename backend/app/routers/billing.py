"""Тарифы, мои абонементы, покупка и оплата, запросы на заморозку."""
from datetime import date

from fastapi import APIRouter, Depends, Request
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.db import get_session
from app.deps import api_error, current_user, domain_http, own_profile
from app.models import Membership, MembershipFreeze, Payment, Plan, Profile, User
from app.services.memberships import (DomainError, membership_dict, membership_query, profile_memberships,
                                      record_sale, request_freeze)
from app.services.payments import ProviderUnavailable, get_provider
from app.timeutil import local_today

router = APIRouter(tags=["billing"])


def plan_dict(p: Plan) -> dict:
    return {"id": p.id, "name": p.name, "description": p.description, "section_ids": list(p.section_ids),
            "price": p.price, "visits": p.visits, "duration_days": p.duration_days,
            "freeze_limit": p.freeze_limit, "freeze_max_days": p.freeze_max_days,
            "start_on_first_visit": p.start_on_first_visit}


def payment_dict(p: Payment) -> dict:
    return {"id": p.id, "profile_id": p.profile_id, "plan_id": p.plan_id, "plan_name": p.plan.name if p.plan else None,
            "membership_id": p.membership_id, "amount": p.amount, "method": p.method, "status": p.status,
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
    return {**membership_dict(m), "freezes": [freeze_dict(f) for f in m.freezes]}


def freeze_dict(f: MembershipFreeze) -> dict:
    return {"id": f.id, "membership_id": f.membership_id, "reason": f.reason, "days": f.days,
            "start_date": f.start_date.isoformat(), "end_date": f.end_date.isoformat(), "status": f.status}


class FreezeBody(BaseModel):
    days: int = Field(ge=1, le=90)
    start_date: date | None = None
    reason: str = Field("", max_length=300)


@router.post("/memberships/{membership_id}/freeze-requests", status_code=201)
async def freeze_request(membership_id: int, body: FreezeBody, user: User = Depends(current_user),
                         session: AsyncSession = Depends(get_session)):
    m = await _own_membership(session, user, membership_id)
    try:
        f = await request_freeze(session, m, days=body.days, start=body.start_date, reason=body.reason)
    except DomainError as e:
        raise domain_http(e)
    await session.commit()
    return freeze_dict(f)


@router.delete("/freeze-requests/{freeze_id}")
async def cancel_freeze_request(freeze_id: int, user: User = Depends(current_user),
                                session: AsyncSession = Depends(get_session)):
    f = (await session.execute(select(MembershipFreeze).join(Membership, Membership.id == MembershipFreeze.membership_id)
         .join(Profile, Profile.id == Membership.profile_id)
         .where(MembershipFreeze.id == freeze_id, Profile.user_id == user.id))).scalar_one_or_none()
    if f is None or f.status != "pending":
        raise api_error(404, "freeze_not_found", "Запрос не найден или уже обработан")
    await session.delete(f)
    await session.commit()
    return {"ok": True}


class PurchaseBody(BaseModel):
    plan_id: int
    profile_id: int | None = None
    provider: str | None = None  # mock / kaspi / freedompay; по умолчанию из .env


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
    amount = plan.price
    if user.discount_percent:
        amount = plan.price * (100 - max(0, min(100, user.discount_percent))) // 100
    payment, _ = await record_sale(session, profile, plan, method=provider.name, amount=amount, status="pending")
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
    if membership:
        await session.refresh(membership, ["freezes"])
    return {"payment": payment_dict(payment), "redirect_url": result.redirect_url,
            "membership": membership_dict(membership) if membership else None}


@router.get("/payments")
async def my_payments(profile_id: int | None = None, user: User = Depends(current_user),
                      session: AsyncSession = Depends(get_session)):
    q = select(Payment).where(Payment.user_id == user.id).order_by(Payment.id.desc()).limit(100)
    if profile_id is not None:
        p = await own_profile(session, user, profile_id)
        q = q.where(Payment.profile_id == p.id)
    return {"items": [payment_dict(p) for p in (await session.execute(q)).scalars()]}


@router.post("/payments/webhook/{provider}")
async def payment_webhook(provider: str, request: Request):
    # TODO(kaspi/freedompay): проверить подпись, найти платёж по external_id, вызвать fulfil_payment.
    raise api_error(501, "provider_unavailable", "Вебхук провайдера ещё не реализован")
