"""Подписка ИИ: привязка покупки к пользователю, доступ, платежи для аналитики, обработка уведомлений сторов."""
import hashlib
import logging
from datetime import datetime, timezone

from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.models import AiIapEvent, AiSubscription, Payment
from app.services import app_settings
from app.services.iap import apple, google
from app.services.iap.types import PRODUCTS, IapError, StoreState

log = logging.getLogger("iap")

ACCESS_STATUSES = ("active", "grace", "canceled")  # canceled = автопродление выключено, но оплаченный срок идёт
PAY_METHOD = {"google": "google_iap", "apple": "apple_iap", "mock": "google_iap"}


def _now() -> datetime:
    return datetime.now(timezone.utc)


def has_access(sub: AiSubscription | None) -> bool:
    """Доступ по состоянию на сервере: статус даёт доступ И срок не истёк (если уведомление о конце потерялось)."""
    if sub is None or sub.status not in ACCESS_STATUSES:
        return False
    return sub.expires_at is None or sub.expires_at > _now()


def effective_status(sub: AiSubscription | None) -> str:
    if sub is None:
        return "none"
    if sub.status in ACCESS_STATUSES and not has_access(sub):
        return "expired"
    return sub.status


async def get(session: AsyncSession, user_id: int) -> AiSubscription | None:
    return (await session.execute(select(AiSubscription).where(AiSubscription.user_id == user_id))).scalar_one_or_none()


def sub_dict(sub: AiSubscription | None) -> dict:
    if sub is None:
        return {"active": False, "status": "none", "product_id": None, "platform": None, "expires_at": None,
                "auto_renew": False}
    return {"active": has_access(sub), "status": effective_status(sub), "product_id": sub.product_id,
            "platform": sub.platform, "expires_at": sub.expires_at.isoformat() if sub.expires_at else None,
            "auto_renew": bool(sub.auto_renew) and has_access(sub)}


async def price_of(session: AsyncSession, product_id: str) -> int:
    key = "ai_price_yearly" if PRODUCTS.get(product_id) == "year" else "ai_price_monthly"
    return int(await app_settings.get(session, key) or 0)


async def _record_payment(session: AsyncSession, user_id: int, st: StoreState) -> None:
    """Одно списание стора = один платёж (идемпотентно по id транзакции). Это «доход ИИ» в аналитике s11."""
    if not st.tx_id or st.status not in ACCESS_STATUSES:
        return
    ext = f"{st.platform}:{st.tx_id}"[:100]
    if (await session.execute(select(Payment.id).where(Payment.external_id == ext))).first():
        return
    session.add(Payment(user_id=user_id, amount=await price_of(session, st.product_id), method=PAY_METHOD[st.platform],
                        status="paid", external_id=ext, section_ids=[], comment=f"Подписка ИИ · {st.product_id}",
                        paid_at=st.purchased_at or _now()))


async def _refund_payments(session: AsyncSession, st: StoreState) -> None:
    if st.tx_id:
        await session.execute(update(Payment).where(Payment.external_id == f"{st.platform}:{st.tx_id}"[:100],
                                                    Payment.status == "paid").values(status="refunded"))


async def apply_state(session: AsyncSession, user_id: int | None, st: StoreState) -> AiSubscription | None:
    """Записывает состояние из стора. user_id=None (уведомление) — ищем подписку по store_ref; нет такой — игнор."""
    sub = (await session.execute(select(AiSubscription).where(
        AiSubscription.platform == st.platform, AiSubscription.store_ref == st.store_ref))).scalar_one_or_none()
    if sub is not None and user_id is not None and sub.user_id != user_id:
        raise IapError("iap_taken", "Эта подписка уже привязана к другому аккаунту", 409)
    if sub is None:
        if user_id is None:
            return None
        sub = await get(session, user_id)  # смена тарифа/платформы: у пользователя одна подписка
        if sub is None:
            sub = AiSubscription(user_id=user_id, platform=st.platform, store_ref=st.store_ref,
                                 product_id=st.product_id, status="expired")
            session.add(sub)
    if st.status == "pending":  # платёж ещё не прошёл — доступа нет, но покупку запомним
        st.status = "expired"
    sub.platform, sub.store_ref, sub.product_id = st.platform, st.store_ref, st.product_id
    sub.status, sub.expires_at, sub.auto_renew = st.status, st.expires_at, st.auto_renew
    if st.tx_id:
        sub.last_tx_id = st.tx_id
    sub.updated_at = _now()
    try:
        # запись в БД (в т.ч. автосброс перед запросами в _record_payment) — внутри try: при гонке
        # IntegrityError прилетает уже на flush, а не только на commit (s14: раньше это был 400)
        await _record_payment(session, sub.user_id if sub.user_id is not None else user_id, st)
        if st.status == "refunded":
            await _refund_payments(session, st)
        await session.commit()
    except IntegrityError:  # гонка: ту же покупку одновременно привязали двое
        await session.rollback()
        # s14: или это тот же пользователь дважды (двойной тап / verify + restore) — тогда параллельный запрос
        # уже всё записал (платёж уникален по external_id), отдаём его результат, а не «чужой аккаунт»
        same = (await session.execute(select(AiSubscription).where(
            AiSubscription.platform == st.platform, AiSubscription.store_ref == st.store_ref))).scalar_one_or_none()
        if same is not None and (user_id is None or same.user_id == user_id):
            return same
        raise IapError("iap_taken", "Эта подписка уже привязана к другому аккаунту", 409)
    return sub


async def verify(session: AsyncSession, user_id: int, platform: str, *, product_id: str | None,
                 purchase_token: str | None, signed_transaction: str | None) -> AiSubscription:
    """Проверка покупки по данным стора. Приложению верим только в том, какую покупку проверять."""
    if product_id is not None and product_id not in PRODUCTS:
        raise IapError("iap_invalid", "Неизвестный продукт")
    if platform == "google":
        if not purchase_token:
            raise IapError("iap_invalid", "Нет purchase_token")
        st = await google.check(purchase_token)
    elif platform == "apple":
        if not signed_transaction:
            raise IapError("iap_invalid", "Нет signed_transaction")
        st = apple.check_signed_transaction(signed_transaction)
        fresh = await apple.fetch_status(st.store_ref)  # свежий срок/статус, если настроен Server API
        if fresh is not None:
            fresh.tx_id, fresh.purchased_at = st.tx_id or fresh.tx_id, st.purchased_at
            st = fresh
    elif platform == "mock":
        if not settings.mock_iap_on:
            raise IapError("iap_invalid", "Имитация покупки отключена")
        st = mock_state(user_id, product_id or "ai_monthly")
    else:
        raise IapError("iap_invalid", "Неизвестная платформа")
    if st.status not in ACCESS_STATUSES:
        raise IapError("iap_invalid", "Подписка не действует")
    sub = await apply_state(session, user_id, st)
    assert sub is not None
    return sub


def mock_state(user_id: int, product_id: str) -> StoreState:
    """Dev-покупка без стора: срок — месяц/год от сейчас. Включается только IAP_ALLOW_MOCK (по умолчанию в dev)."""
    from datetime import timedelta
    days = 365 if PRODUCTS.get(product_id) == "year" else 30
    now = _now()
    ref = hashlib.sha1(f"mock:{user_id}:{now.isoformat()}".encode()).hexdigest()
    return StoreState(platform="mock", store_ref=ref, product_id=product_id, status="active",
                      expires_at=now + timedelta(days=days), auto_renew=True, tx_id=ref[:24], purchased_at=now)


async def best_of(session: AsyncSession, user_id: int, platform: str, purchases: list[dict]) -> AiSubscription:
    """Восстановление: проверяем все присланные покупки, берём действующую с самым поздним сроком."""
    best: AiSubscription | None = None
    last_err: IapError | None = None
    for p in purchases:
        try:
            sub = await verify(session, user_id, platform, product_id=p.get("product_id"),
                               purchase_token=p.get("purchase_token"), signed_transaction=p.get("signed_transaction"))
        except IapError as e:
            if e.status >= 500:
                raise
            last_err = e
            continue
        if best is None or (sub.expires_at or _now()) >= (best.expires_at or _now()):
            best = sub
    if best is None:
        if last_err is not None and last_err.code == "iap_taken":
            raise last_err
        raise IapError("iap_nothing_to_restore", "Действующих покупок не найдено", 404)
    return best


# ---------- серверные уведомления ----------
async def _log_event(session: AsyncSession, source: str, event_id: str, kind: str) -> bool:
    """True — событие новое. Повторная доставка того же id игнорируется (Pub/Sub и Apple повторяют)."""
    if not event_id:
        return True
    if (await session.execute(select(AiIapEvent.id).where(AiIapEvent.event_id == event_id))).first():
        return False
    session.add(AiIapEvent(source=source, event_id=event_id[:100], kind=kind[:60]))
    try:
        await session.commit()
    except IntegrityError:
        await session.rollback()
        return False
    return True


async def _event_result(session: AsyncSession, event_id: str, user_id: int | None, result: str) -> None:
    if event_id:
        await session.execute(update(AiIapEvent).where(AiIapEvent.event_id == event_id[:100])
                              .values(user_id=user_id, result=result))
        await session.commit()


GOOGLE_REVOKED = 12  # SUBSCRIPTION_REVOKED — возврат средств
GOOGLE_TYPES = {1: "RECOVERED", 2: "RENEWED", 3: "CANCELED", 4: "PURCHASED", 5: "ON_HOLD", 6: "IN_GRACE_PERIOD",
                7: "RESTARTED", 8: "PRICE_CHANGE_CONFIRMED", 9: "DEFERRED", 10: "PAUSED", 11: "PAUSE_SCHEDULE_CHANGED",
                12: "REVOKED", 13: "EXPIRED", 20: "PENDING_PURCHASE_CANCELED"}


async def handle_google(session: AsyncSession, message_id: str, payload: dict) -> str:
    """RTDN (Pub/Sub). Не доверяем содержимому уведомления — берём из него только purchase token и
    перечитываем реальное состояние из Google Play."""
    note = payload.get("subscriptionNotification")
    if not note:
        await _log_event(session, "google", message_id, "ignored")
        return "ignored"
    kind = GOOGLE_TYPES.get(int(note.get("notificationType") or 0), str(note.get("notificationType")))
    if not await _log_event(session, "google", message_id, kind):
        return "duplicate"
    token = note.get("purchaseToken") or ""
    sub = (await session.execute(select(AiSubscription).where(
        AiSubscription.platform == "google", AiSubscription.store_ref == token))).scalar_one_or_none()
    if sub is None:  # покупку ещё не привязали (уведомление пришло раньше verify) — состояние подтянет verify
        await _event_result(session, message_id, None, "unknown")
        return "unknown"
    st = await google.check(token, revoked=int(note.get("notificationType") or 0) == GOOGLE_REVOKED)
    await apply_state(session, None, st)
    await _event_result(session, message_id, sub.user_id, st.status)
    return st.status


async def handle_apple(session: AsyncSession, signed_payload: str) -> str:
    uuid, ntype, subtype, st = apple.parse_notification(signed_payload)
    if not await _log_event(session, "apple", uuid, f"{ntype}.{subtype}".strip(".")):
        return "duplicate"
    if st is None:
        return "ignored"
    if ntype == "DID_CHANGE_RENEWAL_STATUS" and subtype == "AUTO_RENEW_DISABLED" and st.status == "active":
        st.status, st.auto_renew = "canceled", False
    sub = await apply_state(session, None, st)
    await _event_result(session, uuid, sub.user_id if sub else None, st.status if sub else "unknown")
    return st.status if sub else "unknown"
