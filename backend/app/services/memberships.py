"""Правила абонементов: статусы, создание, начисление посещений. Заморозок нет (решение заказчика s9)."""
from datetime import date, timedelta

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Membership, Payment, Plan, Profile, User
from app.services import app_settings
from app.timeutil import local_today, now_utc


class DomainError(Exception):
    def __init__(self, code: str, message: str, status: int = 400):
        self.code, self.message, self.status = code, message, status
        super().__init__(message)


def effective_status(m: Membership, today: date | None = None) -> str:
    """active / expired / exhausted / closed.
    exhausted — срок ещё идёт, но посещения кончились."""
    today = today or local_today()
    if m.status == "closed":
        return "closed"
    if m.ends_on is not None and m.ends_on < today:
        return "expired"
    if m.visits_left is not None and m.visits_left <= 0:
        return "exhausted"
    return "active"


def membership_query():
    return select(Membership)


async def profile_memberships(session: AsyncSession, profile_id: int) -> list[Membership]:
    res = await session.execute(
        membership_query().where(Membership.profile_id == profile_id).order_by(Membership.id.desc())
        .execution_options(populate_existing=True))
    return list(res.scalars().all())


async def create_membership(
    session: AsyncSession, profile: Profile, plan: Plan, *, today: date | None = None,
) -> Membership:
    """Создаёт абонемент по тарифу. Срок идёт с даты покупки (или с первого посещения).
    Переносит остатки, если включена опция carry_over_visits."""
    today = today or local_today()
    cfg = await app_settings.get_all(session)
    visits_total = plan.visits
    if visits_total is not None:
        # реферальный бонус, накопленный пока не было абонемента
        user = await session.get(User, profile.user_id)
        if user and user.bonus_visits:
            visits_total += user.bonus_visits
            user.bonus_visits = 0
    carried = 0
    if cfg.get("carry_over_visits") and plan.visits is not None:
        for old in await profile_memberships(session, profile.id):
            if effective_status(old, today) == "active" and old.visits_left and \
                    set(old.section_ids) & set(plan.section_ids):
                carried += old.visits_left
                old.visits_left = 0
                old.status = "closed"
    total = None if visits_total is None else visits_total + carried
    m = Membership(
        profile_id=profile.id, plan_id=plan.id, name=plan.name, section_ids=list(plan.section_ids),
        visits_total=total, visits_left=total,
        duration_days=plan.duration_days, status="active",
    )
    if not plan.start_on_first_visit:
        m.starts_on = today
        m.ends_on = today + timedelta(days=plan.duration_days)
    session.add(m)
    await session.flush()
    return m


async def record_sale(
    session: AsyncSession, profile: Profile, plan: Plan, *, method: str, amount: int | None = None,
    staff_id: int | None = None, status: str = "paid", external_id: str | None = None,
    promo_id: int | None = None, discount: int = 0, gift_id: int | None = None,
) -> tuple[Payment, Membership | None]:
    """Платёж + (если оплачен) абонемент. Единая точка для онлайн-оплаты и ручной продажи.
    gift_id — платёж за подарок (s18): абонемент появится, когда получатель активирует код."""
    payment = Payment(
        user_id=profile.user_id, profile_id=profile.id, plan_id=plan.id,
        amount=plan.price if amount is None else amount, method=method, status=status,
        external_id=external_id, staff_id=staff_id, section_ids=list(plan.section_ids),
        promo_id=promo_id, discount=max(0, discount), gift_id=gift_id,
    )
    session.add(payment)
    await session.flush()
    membership = None
    if status == "paid":
        membership = await fulfil_payment(session, payment, profile, plan)
    return payment, membership


async def fulfil_payment(session: AsyncSession, payment: Payment, profile: Profile, plan: Plan) -> Membership | None:
    from app.services.referrals import reward_referrer_on_first_purchase  # избегаем цикла
    if payment.gift_id:  # подарок: оплачено, абонемент создаст получатель при активации кода
        from app.services.gifts import on_paid
        payment.status = "paid"
        payment.paid_at = now_utc()
        await on_paid(session, payment)
        await reward_referrer_on_first_purchase(session, profile.user_id)
        return None
    membership = await create_membership(session, profile, plan)
    payment.membership_id = membership.id
    payment.status = "paid"
    payment.paid_at = now_utc()
    await reward_referrer_on_first_purchase(session, profile.user_id)
    from app.services.tg_events import on_sale  # Telegram-бот: покупка/продление (s17)
    await on_sale(session, payment, profile, plan, membership)
    return membership


def membership_dict(m: Membership, today: date | None = None) -> dict:
    today = today or local_today()
    return {
        "id": m.id, "profile_id": m.profile_id, "plan_id": m.plan_id, "name": m.name,
        "section_ids": list(m.section_ids), "status": effective_status(m, today),
        "visits_total": m.visits_total, "visits_left": m.visits_left,
        "starts_on": m.starts_on.isoformat() if m.starts_on else None,
        "ends_on": m.ends_on.isoformat() if m.ends_on else None,
        "duration_days": m.duration_days,
        "days_left": (m.ends_on - today).days if m.ends_on else None,
    }
