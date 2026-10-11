"""Промокоды (s18): проверка условий и расчёт цены. Одна функция [quote] для приложения, Baibek Staff и подарков —
чтобы правила нельзя было обойти выбором канала. Использования считаются по платежам (`payments.promo_id`):
оплаченные и ещё ожидающие оплаты (pending держит место, иначе лимит «первые 50» можно было бы превысить)."""
import re
from dataclasses import dataclass
from datetime import date

from datetime import timedelta

from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Payment, Plan, PromoCode
from app.services.memberships import DomainError
from app.timeutil import local_today, now_utc

IAP_METHODS = ("apple_iap", "google_iap")  # подписка ИИ — не покупка абонемента
PENDING_HOLD = timedelta(hours=2)
CODE_RE = re.compile(r"^[A-Z0-9_-]{3,32}$")

MESSAGES = {
    "promo_not_found": "Такого промокода нет",
    "promo_inactive": "Промокод больше не действует",
    "promo_not_started": "Промокод ещё не начал действовать",
    "promo_expired": "Срок действия промокода закончился",
    "promo_not_applicable": "Промокод не действует на этот тариф",
    "promo_exhausted": "Промокод уже использовали максимальное число раз",
    "promo_used": "Вы уже использовали этот промокод",
    "promo_new_only": "Промокод только для новых клиентов",
}


def normalize(code: str | None) -> str:
    return (code or "").strip().upper().replace(" ", "")


def promo_error(code: str) -> DomainError:
    return DomainError(code, MESSAGES[code], 404 if code == "promo_not_found" else 409)


def discount_for(promo: PromoCode, price: int) -> int:
    """Скидка в тенге (целых): процент округляем вниз, сумма не больше цены."""
    if promo.kind == "percent":
        return price * max(0, min(100, promo.value)) // 100
    return max(0, min(price, promo.value))


def applies_to(promo: PromoCode, plan: Plan) -> bool:
    if not promo.plan_ids and not promo.section_ids:
        return True
    return plan.id in (promo.plan_ids or []) or bool(set(promo.section_ids or []) & set(plan.section_ids or []))


async def uses(session: AsyncSession, promo_id: int, user_id: int | None = None) -> int:
    # ожидающая оплата держит место только PENDING_HOLD: брошенная оплата не должна навсегда сжигать промокод (s19)
    held = now_utc() - PENDING_HOLD
    q = select(func.count()).select_from(Payment).where(
        Payment.promo_id == promo_id,
        or_(Payment.status == "paid", (Payment.status == "pending") & (Payment.created_at >= held)))
    if user_id is not None:
        q = q.where(Payment.user_id == user_id)
    return (await session.execute(q)).scalar_one()


async def is_new_client(session: AsyncSession, user_id: int) -> bool:
    paid = (await session.execute(select(Payment.id).where(
        Payment.user_id == user_id, Payment.status == "paid", Payment.method.notin_(IAP_METHODS)).limit(1))).first()
    return paid is None


@dataclass
class Quote:
    promo: PromoCode
    price: int  # цена до промокода (с учётом реферальной скидки, если она лучше не стала)
    discount: int
    amount: int

    def as_dict(self) -> dict:
        p = self.promo
        return {"code": p.code, "kind": p.kind, "value": p.value, "price": self.price, "discount": self.discount,
                "amount": self.amount, "ends_on": p.ends_on.isoformat() if p.ends_on else None}


async def find(session: AsyncSession, code: str, *, lock: bool = False) -> PromoCode:
    code = normalize(code)
    if not CODE_RE.match(code):
        raise promo_error("promo_not_found")
    q = select(PromoCode).where(PromoCode.code == code)
    if lock:  # лимит «всего N раз»: две параллельные покупки последнего места проверяются по очереди
        q = q.with_for_update()
    promo = (await session.execute(q)).scalar_one_or_none()
    if promo is None:
        raise promo_error("promo_not_found")
    return promo


async def quote(session: AsyncSession, code: str, plan: Plan, user_id: int | None, *, price: int | None = None,
                today: date | None = None, lock: bool = False) -> Quote:
    """Проверяет промокод для тарифа и покупателя; возвращает итоговую сумму. Ошибка — DomainError с кодом promo_*.
    user_id=None — проверка без покупателя (Staff до выбора клиента): лимиты на человека не проверяются."""
    today = today or local_today()
    promo = await find(session, code, lock=lock)
    if not promo.active:
        raise promo_error("promo_inactive")
    if promo.starts_on and today < promo.starts_on:
        raise promo_error("promo_not_started")
    if promo.ends_on and today > promo.ends_on:
        raise promo_error("promo_expired")
    if not applies_to(promo, plan):
        raise promo_error("promo_not_applicable")
    if promo.max_uses is not None and await uses(session, promo.id) >= promo.max_uses:
        raise promo_error("promo_exhausted")
    if user_id is not None:
        if promo.max_uses_per_user is not None and await uses(session, promo.id, user_id) >= promo.max_uses_per_user:
            raise promo_error("promo_used")
        if promo.new_only and not await is_new_client(session, user_id):
            raise promo_error("promo_new_only")
    base = plan.price if price is None else price
    d = discount_for(promo, base)
    return Quote(promo=promo, price=base, discount=d, amount=base - d)


def promo_dict(p: PromoCode, used: int = 0) -> dict:
    return {"id": p.id, "code": p.code, "kind": p.kind, "value": p.value, "plan_ids": list(p.plan_ids or []),
            "section_ids": list(p.section_ids or []), "starts_on": p.starts_on, "ends_on": p.ends_on,
            "max_uses": p.max_uses, "max_uses_per_user": p.max_uses_per_user, "new_only": p.new_only,
            "active": p.active, "note": p.note, "used": used}
