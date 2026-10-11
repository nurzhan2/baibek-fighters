"""Подарочные абонементы (s18). Покупатель платит за тариф → после оплаты подарок «активен» и ждёт получателя;
получатель вводит код в своём приложении → на выбранный профиль создаётся абонемент (срок — с дня активации).
Срок активации — настройка `gift_activation_days`; просроченные подарки закрывает ночная задача."""
import re
import secrets
from datetime import date, timedelta

from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.models import Gift, Payment, Plan, Profile, User
from app.services import app_settings
from app.services.memberships import DomainError, create_membership, membership_dict
from app.services.notifications import notify
from app.timeutil import local_today, now_utc

# без 0/O/1/I/L — код диктуют по телефону и переписывают с открытки
ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
STATUS_RU = {"pending": "ждёт оплату", "active": "ждёт активации", "redeemed": "активирован",
             "expired": "срок активации истёк", "cancelled": "отменён"}


def new_code() -> str:
    raw = "".join(secrets.choice(ALPHABET) for _ in range(8))
    return f"{raw[:4]}-{raw[4:]}"


def normalize(code: str | None) -> str:
    raw = re.sub(r"[^A-Z0-9]", "", (code or "").upper())
    return f"{raw[:4]}-{raw[4:]}" if len(raw) == 8 else raw


def gift_link(code: str) -> str:
    return f"{settings.public_base_url.rstrip('/')}/gift/{code}"


def effective_status(g: Gift, today: date | None = None) -> str:
    today = today or local_today()
    if g.status == "active" and g.expires_on < today:
        return "expired"
    return g.status


async def expiry_date(session: AsyncSession, today: date | None = None) -> date:
    days = int(await app_settings.get(session, "gift_activation_days") or 90)
    return (today or local_today()) + timedelta(days=max(1, days))


async def unique_code(session: AsyncSession) -> str:
    for _ in range(20):
        code = new_code()
        if not (await session.execute(select(Gift.id).where(Gift.code == code))).first():
            return code
    raise RuntimeError("не удалось подобрать уникальный код подарка")


async def on_paid(session: AsyncSession, payment: Payment) -> Gift | None:
    """Оплата подарка прошла (сразу для mock или вебхуком провайдера): подарок ждёт получателя.
    Срок активации считаем от дня оплаты; получателю, если он уже в приложении, — уведомление."""
    g = await session.get(Gift, payment.gift_id) if payment.gift_id else None
    if g is None or g.status != "pending":
        return g
    g.status = "active"
    g.expires_on = await expiry_date(session)
    buyer = await session.get(User, g.buyer_user_id) if g.buyer_user_id else None
    recipient = (await session.execute(select(User).where(
        User.phone == g.recipient_phone, User.deleted_at.is_(None)))).scalar_one_or_none()
    if recipient is not None and (buyer is None or recipient.id != buyer.id):
        await notify(session, recipient.id, "gift", "Вам подарили абонемент! 🎁",
                     f"«{g.plan_name}». Откройте, чтобы активировать", data={"gift_code": g.code},
                     dedupe=f"gift:{g.id}")
    return g


def gift_dict(g: Gift, *, mine: bool, today: date | None = None, from_name: str = "") -> dict:
    """mine=True — для покупателя (с телефоном получателя и суммой); для получателя — без суммы."""
    d = {"code": g.code, "plan_name": g.plan_name, "plan_id": g.plan_id, "recipient_name": g.recipient_name,
         "message": g.message, "status": effective_status(g, today),
         "expires_on": g.expires_on.isoformat(), "created_at": g.created_at.isoformat() if g.created_at else None,
         "redeemed_at": g.redeemed_at.isoformat() if g.redeemed_at else None, "from_name": from_name}
    if mine:
        d.update(recipient_phone=g.recipient_phone, amount=g.amount, link=gift_link(g.code))
    return d


async def buyer_name(session: AsyncSession, g: Gift) -> str:
    if not g.buyer_user_id:
        return ""
    own = (await session.execute(select(Profile).where(
        Profile.user_id == g.buyer_user_id, Profile.is_child.is_(False)))).scalars().first()
    return (own.name or "").split(" ")[0] if own else ""


async def redeem(session: AsyncSession, code: str, profile: Profile, *, today: date | None = None) -> tuple[Gift, dict]:
    """Активация подарка на профиль получателя. Строку подарка блокируем: двойной тап не создаст два абонемента."""
    today = today or local_today()
    g = (await session.execute(select(Gift).where(Gift.code == normalize(code)).with_for_update(of=Gift))).scalar_one_or_none()
    if g is None or g.status in ("pending", "cancelled"):
        raise DomainError("gift_not_found", "Подарок с таким кодом не найден", 404)
    status = effective_status(g, today)
    if status == "redeemed":
        raise DomainError("gift_redeemed", "Этот подарок уже активирован", 409)
    if status == "expired":
        raise DomainError("gift_expired", "Срок активации подарка истёк — обратитесь в зал", 409)
    plan = await session.get(Plan, g.plan_id) if g.plan_id else None
    if plan is None:
        raise DomainError("gift_plan_missing", "Тариф подарка удалён — обратитесь в зал", 409)
    m = await create_membership(session, profile, plan, today=today)
    g.status, g.redeemed_profile_id, g.membership_id, g.redeemed_at = "redeemed", profile.id, m.id, now_utc()
    # платёж за подарок связываем с абонементом — история и аналитика видят, кому он достался
    await session.execute(update(Payment).where(Payment.gift_id == g.id, Payment.status == "paid")
                          .values(membership_id=m.id))
    if g.buyer_user_id and g.buyer_user_id != profile.user_id:
        await notify(session, g.buyer_user_id, "gift", "Подарок активирован 🎉",
                     f"{g.recipient_name} активировал(а) «{g.plan_name}»", data={"gift_code": g.code},
                     dedupe=f"gift_redeemed:{g.id}")
    await notify(session, profile.user_id, "membership", "Абонемент из подарка активирован",
                 f"«{g.plan_name}» — хороших тренировок!", profile_id=profile.id, data={"membership_id": m.id},
                 dedupe=f"gift_membership:{g.id}")
    return g, membership_dict(m, today)


async def expire_overdue(session: AsyncSession, today: date | None = None) -> int:
    today = today or local_today()
    res = await session.execute(update(Gift).where(Gift.status == "active", Gift.expires_on < today)
                                .values(status="expired"))
    return res.rowcount or 0
