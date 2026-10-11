"""Уведомления бота о событиях зала (s17): формулировки и точки подключения. Всё только кладёт строку в очередь
(`tg.enqueue`) в транзакции вызывающего — сеть и получателей решает бот. Ошибка формирования уведомления не должна
ломать продажу или заявку, поэтому вызовы обёрнуты в `safe`."""
import logging
from datetime import date, time
from functools import wraps

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Membership, Payment, Plan, Profile, Section, Tournament, TrialRequest
from app.services import tg
from app.services.analytics import DISCOUNT_FLAG, wa_link
from app.services.tg_reports import esc, kzt

log = logging.getLogger("tg")


def safe(fn):
    @wraps(fn)
    async def wrapper(*a, **kw):
        try:
            return await fn(*a, **kw)
        except Exception:  # noqa: BLE001 — уведомление вторично
            log.exception("не удалось поставить в очередь уведомление %s", fn.__name__)
    return wrapper


def _method(m: str) -> str:
    from app.admin.common import METHOD_RU  # лениво: админка импортирует сервисы
    return METHOD_RU.get(m, m)


def _wa_button(phone: str) -> list:
    return [[{"text": "💬 WhatsApp", "url": wa_link(phone)}]]


@safe
async def on_sale(session: AsyncSession, payment: Payment, profile: Profile, plan: Plan, membership: Membership) -> None:
    """Оплаченный абонемент: «покупка» для нового клиента, «продление» если абонементы уже были."""
    prior = (await session.execute(select(func.count()).select_from(Membership).where(
        Membership.profile_id == profile.id, Membership.id != membership.id))).scalar_one()
    seller = "{staff}" if payment.staff_id else "онлайн (приложение)"
    who = esc(profile.name or "(без имени)")
    tg.enqueue(session, "sale", (
        f"{'🔁 <b>Продление абонемента</b>' if prior else '🎫 <b>Новая покупка абонемента</b>'}\n"
        f"Клиент: {who} {esc(profile.user.phone if profile.user else '')}\n"
        f"Тариф: {esc(plan.name)}\n"
        f"Сумма: <b>{kzt(payment.amount)}</b> · {esc(_method(payment.method))}\n"
        f"Продал: {seller}"), staff_id=payment.staff_id)
    # продажа сотрудника с нулевой суммой или большой скидкой — повод проверить (те же пороги, что в аналитике s11)
    if payment.staff_id and plan.price > 0 and payment.amount < plan.price * (100 - DISCOUNT_FLAG) / 100:
        what = "бесплатно" if payment.amount == 0 else f"скидка {round(100 - 100 * payment.amount / plan.price)} %"
        tg.enqueue(session, "suspicious", (
            f"⚠️ <b>Продажа со скидкой</b> ({what})\nСотрудник: {{staff}}\nКлиент: {who}\n"
            f"{esc(plan.name)}: {kzt(payment.amount)} вместо {kzt(plan.price)}"), staff_id=payment.staff_id)


@safe
async def on_new_client(session: AsyncSession, phone: str, *, name: str = "", source: str = "app",
                        staff_id: int | None = None) -> None:
    by = "в приложении" if source == "app" else "через сотрудника: {staff}"
    tg.enqueue(session, "new_client", f"🆕 <b>Новый клиент</b> {by}\n{esc(name) + ' ' if name else ''}{esc(phone)}",
               markup=_wa_button(phone), staff_id=staff_id)


@safe
async def on_trial(session: AsyncSession, t: TrialRequest) -> None:
    section = await session.get(Section, t.section_id) if t.section_id else None
    src = "сайт" if t.source == "site" else "приложение"
    lines = [f"🔥 <b>Заявка на пробное</b> ({src})", f"{esc(t.name)} {esc(t.phone)}"]
    if section:
        lines.append(f"Секция: {esc(section.name)}")
    if t.preferred_time:
        lines.append(f"Удобное время: {esc(t.preferred_time)}")
    if t.comment:
        lines.append(f"Комментарий: {esc(t.comment)}")
    lines.append("Позвоните в течение часа — так конверсия выше.")
    tg.enqueue(session, "trial", "\n".join(lines), markup=_wa_button(t.phone))


@safe
async def on_payment_failed(session: AsyncSession, payment: Payment) -> None:
    profile = await session.get(Profile, payment.profile_id) if payment.profile_id else None
    plan = await session.get(Plan, payment.plan_id) if payment.plan_id else None
    tg.enqueue(session, "payment_failed", (
        f"❌ <b>Сбой оплаты</b>\nКлиент: {esc(profile.name if profile else '—')}\n"
        f"Тариф: {esc(plan.name if plan else '—')} · {kzt(payment.amount)} · {esc(_method(payment.method))}\n"
        "Деньги не поступили — свяжитесь с клиентом."))


@safe
async def on_tournament_apply(session: AsyncSession, t: Tournament, profile: Profile, weight_class: str = "") -> None:
    """Клиент нажал «я участвую» — тренеру секции турнира (и владельцу/админу) заявка на подтверждение."""
    who = esc(profile.name or "(без имени)") + (" (ребёнок)" if profile.is_child else "")
    lines = ["🏆 <b>Заявка на турнир</b>", f"{esc(t.name)} · {t.date:%d.%m.%Y}" + (f" · {esc(t.city)}" if t.city else ""),
             f"Боец: {who}"]
    if weight_class.strip():
        lines.append(f"Вес/категория: {esc(weight_class.strip())}")
    lines.append("Подтвердите в админке: «Соревнования» → турнир → участники.")
    tg.enqueue(session, "tournament", "\n".join(lines), section_id=t.section_id)


def on_cancel(session: AsyncSession, *, section: Section, day: date, start: time, reason: str, staff_id: int) -> None:
    tg.enqueue(session, "cancel", (
        f"🚫 <b>Занятие отменено</b>\n{esc(section.name)} · {day:%d.%m} в {start:%H:%M}\n"
        f"Кто: {{staff}}" + (f"\nПричина: {esc(reason)}" if reason else "")), section_id=section.id, staff_id=staff_id)


# действия из журнала аудита, о которых владельцу надо знать сразу (остальное он увидит в «Подозрительном» s11)
AUDIT_ALERTS = {
    "grant_visits": "Начислены посещения без оплаты",
    "membership_extend": "Продлён срок абонемента без оплаты",
    "attendance_delete": "Удалена отметка посещения",
}


def on_audit(session: AsyncSession, staff_id: int | None, action: str, target: str, details: str) -> None:
    title = AUDIT_ALERTS.get(action)
    if title is None or details.startswith("-"):  # списание — не подарок
        return
    tg.enqueue(session, "suspicious", f"⚠️ <b>{esc(title)}</b>\nСотрудник: {{staff}}\n{esc(target)} · {esc(details)}",
               staff_id=staff_id)
