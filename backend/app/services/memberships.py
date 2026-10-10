"""Правила абонементов: статусы, создание, заморозка, начисление посещений."""
from datetime import date, timedelta

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload
from sqlalchemy.orm.attributes import set_committed_value

from app.models import Membership, MembershipFreeze, Payment, Plan, Profile, User
from app.services import app_settings
from app.timeutil import local_today, now_utc


class DomainError(Exception):
    def __init__(self, code: str, message: str, status: int = 400):
        self.code, self.message, self.status = code, message, status
        super().__init__(message)


def active_freeze(m: Membership, today: date) -> MembershipFreeze | None:
    for f in m.freezes:
        if f.status == "approved" and f.start_date <= today <= f.end_date:
            return f
    return None


def effective_status(m: Membership, today: date | None = None) -> str:
    """active / frozen / expired / exhausted / closed.
    exhausted — срок ещё идёт, но посещения кончились."""
    today = today or local_today()
    if m.status == "closed":
        return "closed"
    if m.ends_on is not None and m.ends_on < today:
        return "expired"
    if m.visits_left is not None and m.visits_left <= 0:
        return "exhausted"
    if active_freeze(m, today):
        return "frozen"
    return "active"


def membership_query():
    return select(Membership).options(selectinload(Membership.freezes))


async def profile_memberships(session: AsyncSession, profile_id: int) -> list[Membership]:
    res = await session.execute(
        membership_query().where(Membership.profile_id == profile_id).order_by(Membership.id.desc())
        .execution_options(populate_existing=True))
    return list(res.scalars().all())


def freezes_used(m: Membership) -> int:
    return sum(1 for f in m.freezes if f.status in ("approved", "ended", "pending"))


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
            if effective_status(old, today) in ("active", "frozen") and old.visits_left and \
                    set(old.section_ids) & set(plan.section_ids):
                carried += old.visits_left
                old.visits_left = 0
                old.status = "closed"
    total = None if visits_total is None else visits_total + carried
    m = Membership(
        profile_id=profile.id, plan_id=plan.id, name=plan.name, section_ids=list(plan.section_ids),
        visits_total=total, visits_left=total,
        duration_days=plan.duration_days, freeze_limit=plan.freeze_limit,
        freeze_max_days=plan.freeze_max_days, status="active",
    )
    if not plan.start_on_first_visit:
        m.starts_on = today
        m.ends_on = today + timedelta(days=plan.duration_days)
    session.add(m)
    await session.flush()
    set_committed_value(m, "freezes", [])  # новая запись: пустая коллекция без ленивой загрузки
    return m


async def record_sale(
    session: AsyncSession, profile: Profile, plan: Plan, *, method: str, amount: int | None = None,
    staff_id: int | None = None, status: str = "paid", external_id: str | None = None,
) -> tuple[Payment, Membership | None]:
    """Платёж + (если оплачен) абонемент. Единая точка для онлайн-оплаты и ручной продажи."""
    payment = Payment(
        user_id=profile.user_id, profile_id=profile.id, plan_id=plan.id,
        amount=plan.price if amount is None else amount, method=method, status=status,
        external_id=external_id, staff_id=staff_id, section_ids=list(plan.section_ids),
    )
    session.add(payment)
    await session.flush()
    membership = None
    if status == "paid":
        membership = await fulfil_payment(session, payment, profile, plan)
    return payment, membership


async def fulfil_payment(session: AsyncSession, payment: Payment, profile: Profile, plan: Plan) -> Membership:
    from app.services.referrals import reward_referrer_on_first_purchase  # избегаем цикла
    membership = await create_membership(session, profile, plan)
    payment.membership_id = membership.id
    payment.status = "paid"
    payment.paid_at = now_utc()
    await reward_referrer_on_first_purchase(session, profile.user_id)
    return membership


async def request_freeze(session: AsyncSession, m: Membership, *, days: int, start: date | None,
                         reason: str) -> MembershipFreeze:
    today = local_today()
    if effective_status(m, today) in ("expired", "closed"):
        raise DomainError("membership_inactive", "Абонемент не действует", 409)
    if days < 1 or days > m.freeze_max_days:
        raise DomainError("freeze_days_invalid", f"Заморозка от 1 до {m.freeze_max_days} дн.")
    if freezes_used(m) >= m.freeze_limit:
        raise DomainError("freeze_limit", "Лимит заморозок по тарифу исчерпан", 409)
    if any(f.status == "pending" for f in m.freezes):
        raise DomainError("freeze_pending", "Запрос на заморозку уже отправлен", 409)
    start = start or today
    if start < today:
        raise DomainError("freeze_start_past", "Дата начала не может быть в прошлом")
    if start > today + timedelta(days=365):
        raise DomainError("freeze_start_invalid", "Дата начала слишком далеко")
    f = MembershipFreeze(membership_id=m.id, reason=reason, start_date=start, days=days,
                         end_date=start + timedelta(days=days - 1), status="pending")
    session.add(f)
    m.freezes.append(f)
    await session.flush()
    return f


def approve_freeze(m: Membership, f: MembershipFreeze, staff_id: int | None) -> None:
    """Заморозка сдвигает дату окончания абонемента на её длину."""
    f.status = "approved"
    f.decided_by = staff_id
    if m.ends_on is not None:
        m.ends_on = m.ends_on + timedelta(days=f.days)


def end_freeze_early(m: Membership, f: MembershipFreeze, today: date) -> None:
    """Размораживаем досрочно: неиспользованные дни возвращаем из ends_on."""
    if f.status != "approved" or f.end_date < today:
        return
    unused = f.days if f.start_date >= today else (f.end_date - today).days + 1
    if m.ends_on is not None:
        m.ends_on = m.ends_on - timedelta(days=unused)
    f.end_date = max(f.start_date - timedelta(days=1), today - timedelta(days=1))
    f.status = "ended"


def membership_dict(m: Membership, today: date | None = None) -> dict:
    today = today or local_today()
    fr = active_freeze(m, today)
    return {
        "id": m.id, "profile_id": m.profile_id, "plan_id": m.plan_id, "name": m.name,
        "section_ids": list(m.section_ids), "status": effective_status(m, today),
        "visits_total": m.visits_total, "visits_left": m.visits_left,
        "starts_on": m.starts_on.isoformat() if m.starts_on else None,
        "ends_on": m.ends_on.isoformat() if m.ends_on else None,
        "duration_days": m.duration_days,
        "days_left": (m.ends_on - today).days if m.ends_on else None,
        "freeze_limit": m.freeze_limit, "freezes_used": freezes_used(m),
        "freeze_max_days": m.freeze_max_days,
        "frozen_until": fr.end_date.isoformat() if fr else None,
        "pending_freeze": any(f.status == "pending" for f in m.freezes),
    }
