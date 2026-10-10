"""Реферальная программа: другу — скидка на первую покупку, пригласившему — +N посещений."""
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Membership, Payment, Profile, Referral, User
from app.services import app_settings
from app.services.notifications import notify
from app.timeutil import local_today, now_utc


async def apply_code(session: AsyncSession, user: User, code: str) -> Referral | None:
    code = (code or "").strip().upper()
    referrer = (await session.execute(select(User).where(User.referral_code == code))).scalar_one_or_none()
    if referrer is None or referrer.id == user.id:
        return None
    exists = (await session.execute(
        select(Referral).where(Referral.referred_user_id == user.id))).scalar_one_or_none()
    if exists:
        return None
    # код — для новичков: после первой оплаты скидка бессмысленна, а взаимные коды двух аккаунтов — накрутка бонусов
    paid = (await session.execute(select(Payment.id).where(
        Payment.user_id == user.id, Payment.status == "paid").limit(1))).first()
    if paid:
        return None
    mutual = (await session.execute(select(Referral.id).where(
        Referral.referrer_user_id == user.id, Referral.referred_user_id == referrer.id))).first()
    if mutual:
        return None
    cfg = await app_settings.get_all(session)
    user.discount_percent = max(0, min(100, int(cfg["referral_friend_discount_percent"])))
    ref = Referral(referrer_user_id=referrer.id, referred_user_id=user.id,
                   bonus_visits=int(cfg["referral_referrer_bonus_visits"]))
    session.add(ref)
    await session.flush()
    return ref


async def reward_referrer_on_first_purchase(session: AsyncSession, buyer_user_id: int) -> None:
    ref = (await session.execute(select(Referral).where(
        Referral.referred_user_id == buyer_user_id, Referral.status == "pending"))).scalar_one_or_none()
    if ref is None:
        return
    # скидка друга потрачена на первую покупку
    buyer = await session.get(User, buyer_user_id)
    if buyer:
        buyer.discount_percent = 0
    referrer = await session.get(User, ref.referrer_user_id)
    if referrer is None or referrer.deleted_at is not None:
        return
    ref.status = "rewarded"
    ref.rewarded_at = now_utc()
    # +N посещений на самый свежий действующий абонемент пригласившего, иначе — в «копилку»
    today = local_today()
    res = await session.execute(
        select(Membership).join(Profile, Profile.id == Membership.profile_id)
        .where(Profile.user_id == referrer.id, Membership.status == "active",
               Membership.visits_left.is_not(None))
        .order_by(Membership.id.desc()))
    target = next((m for m in res.scalars() if m.ends_on is None or m.ends_on >= today), None)
    if target is not None:
        target.visits_left += ref.bonus_visits
        target.visits_total = (target.visits_total or 0) + ref.bonus_visits
    else:
        referrer.bonus_visits += ref.bonus_visits
    await notify(session, referrer.id, "referral", "Друг пришёл в зал!",
                 f"Вам начислено +{ref.bonus_visits} посещ. за приглашённого друга", dedupe=f"ref:{ref.id}")
    from app.services.achievements import grant_by_code
    own = (await session.execute(select(Profile).where(
        Profile.user_id == referrer.id, Profile.is_child.is_(False)))).scalars().first()
    if own:
        await grant_by_code(session, own.id, "brought_friend")
