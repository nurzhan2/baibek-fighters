"""Telegram-бот для сотрудников (s17): очередь уведомлений, привязка, права. Здесь нет aiogram — всё, что можно проверить
тестами без сети (кому слать, что слать, как повторять), живёт тут; `app/tgbot/` — тонкая оболочка над Telegram API.

Поток: код API вызывает `enqueue()` (одна строка в tg_outbox в той же транзакции) → бот раскладывает событие по получателям
(`fan_out`) → отправляет с повторами (`deliver`)."""
import logging
import secrets
from datetime import datetime, timedelta
from typing import Any, Protocol

from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Staff, TgOutbox
from app.timeutil import now_utc

log = logging.getLogger("tg")

# вид уведомления → (название для админки, роли, которым оно положено). Деньги и контроль — не тренеру
KINDS: dict[str, tuple[str, frozenset[str]]] = {
    "sale": ("Покупка / продление абонемента", frozenset({"owner", "admin"})),
    "new_client": ("Новый клиент", frozenset({"owner", "admin"})),
    "trial": ("Заявка на пробное (сайт и приложение)", frozenset({"owner", "admin"})),
    "suspicious": ("Подозрительные действия", frozenset({"owner"})),
    "payment_failed": ("Сбой оплаты", frozenset({"owner", "admin"})),
    "cancel": ("Отмена занятия", frozenset({"owner", "admin", "trainer"})),
    "report": ("Ежедневный отчёт", frozenset({"owner", "admin", "trainer"})),
    "tournament": ("Заявка на турнир («я участвую»)", frozenset({"owner", "admin", "trainer"})),
}
LINK_TTL = timedelta(minutes=15)
MAX_ATTEMPTS = 6
BACKOFF_SEC = 30  # 30 с, 1 мин, 2, 4, 8 … между повторами
MAX_LEN = 3900  # лимит Telegram — 4096 символов; запас на теги


def kind_enabled(staff: Staff, kind: str) -> bool:
    """Включено ли уведомление: положено по роли и не выключено в админке (нет записи = включено)."""
    spec = KINDS.get(kind)
    return bool(spec and staff.role in spec[1] and (staff.tg_prefs or {}).get(kind, True))


def chunks(text: str) -> list[str]:
    """Длинный текст режем по строкам, чтобы не упереться в лимит Telegram."""
    if len(text) <= MAX_LEN:
        return [text]
    out, cur = [], ""
    for line in text.split("\n"):
        while len(line) > MAX_LEN:
            head, line = line[:MAX_LEN], line[MAX_LEN:]
            if cur:
                out.append(cur)
                cur = ""
            out.append(head)
        if cur and len(cur) + len(line) + 1 > MAX_LEN:
            out.append(cur)
            cur = line
        else:
            cur = f"{cur}\n{line}" if cur else line
    if cur:
        out.append(cur)
    return out


def enqueue(session: AsyncSession, kind: str, text: str, *, markup: list | None = None, section_id: int | None = None,
            staff_id: int | None = None) -> None:
    """Положить событие в очередь. В тексте `{staff}` заменится именем сотрудника staff_id при рассылке.
    Не коммитит и не ходит в сеть: вместе с откатом действия откатится и уведомление."""
    meta: dict[str, Any] = {}
    if section_id:
        meta["section_id"] = section_id
    if staff_id:
        meta["staff_id"] = staff_id
    session.add(TgOutbox(kind=kind, status="event", text=text, markup=markup, meta=meta))


def enqueue_to(session: AsyncSession, staff: Staff, kind: str, text: str, markup: list | None = None) -> int:
    """Личное сообщение конкретному сотруднику (отчёт); возвращает число строк очереди."""
    if staff.tg_chat_id is None:
        return 0
    parts = chunks(text)
    for i, part in enumerate(parts):
        session.add(TgOutbox(kind=kind, status="pending", chat_id=staff.tg_chat_id, staff_id=staff.id, text=part,
                             markup=markup if i == len(parts) - 1 else None))
    return len(parts)


async def linked_staff(session: AsyncSession) -> list[Staff]:
    return list((await session.execute(select(Staff).where(
        Staff.active.is_(True), Staff.tg_chat_id.is_not(None)).order_by(Staff.id))).scalars())


async def fan_out(session: AsyncSession) -> int:
    """События → строки по получателям. Получатели: привязанные активные сотрудники, которым положено и включено;
    тренеру отмена занятия приходит только по его секциям."""
    from app.admin.common import allowed_section_ids  # избегаем цикла импортов
    events = list((await session.execute(select(TgOutbox).where(TgOutbox.status == "event").order_by(TgOutbox.id)
                                         .limit(200).with_for_update(skip_locked=True))).scalars())
    if not events:
        return 0
    staff_all = await linked_staff(session)
    scope = {s.id: await allowed_section_ids(session, s) for s in staff_all if s.role == "trainer"}
    authors: dict[int, str] = {}
    if any(e.meta.get("staff_id") for e in events):
        authors = {s.id: s.name for s in (await session.execute(select(Staff))).scalars()}
    n = 0
    for ev in events:
        sec = ev.meta.get("section_id")
        text = ev.text.replace("{staff}", authors.get(ev.meta.get("staff_id"), "—"))
        for s in staff_all:
            if not kind_enabled(s, ev.kind):
                continue
            if s.role == "trainer" and sec is not None and sec not in (scope.get(s.id) or []):
                continue
            for i, part in enumerate(chunks(text)):
                session.add(TgOutbox(kind=ev.kind, status="pending", chat_id=s.tg_chat_id, staff_id=s.id, text=part,
                                     markup=ev.markup if i == 0 else None))
                n += 1
        ev.status = "fanned"
    await session.flush()
    return n


# ---------- отправка с повторами ----------
class SendRetryAfter(Exception):
    """Telegram просит подождать (лимиты API)."""

    def __init__(self, seconds: float):
        super().__init__(f"retry after {seconds}")
        self.seconds = seconds


class SendForbidden(Exception):
    """Бот заблокирован пользователем / чата нет — повторять бессмысленно."""


class Sender(Protocol):
    async def send(self, chat_id: int, text: str, markup: list | None) -> None: ...


async def deliver(session: AsyncSession, sender: Sender, *, limit: int = 25, now: datetime | None = None,
                  pause: Any = None) -> dict[str, int]:
    """Отправить готовые к отправке сообщения. Ошибки Telegram наружу не бросает: бот должен жить дальше.
    `pause` — async-функция паузы между сообщениями (лимит ~30 сообщений в секунду на весь бот)."""
    now = now or now_utc()
    rows = list((await session.execute(select(TgOutbox).where(
        TgOutbox.status == "pending", TgOutbox.next_try_at <= now).order_by(TgOutbox.id)
        .limit(limit).with_for_update(skip_locked=True))).scalars())
    res = {"sent": 0, "retry": 0, "failed": 0}
    for row in rows:
        try:
            await sender.send(row.chat_id, row.text, row.markup)
        except SendRetryAfter as e:
            row.next_try_at = now + timedelta(seconds=e.seconds + 1)
            res["retry"] += 1
            break  # общий лимит: остальным тоже придётся подождать
        except SendForbidden as e:
            row.status, row.error = "failed", str(e)[:300]
            res["failed"] += 1
            if row.staff_id:  # пользователь заблокировал бота — отвязываем, чтобы не слать в пустоту
                staff = await session.get(Staff, row.staff_id)
                if staff is not None and staff.tg_chat_id == row.chat_id:
                    staff.tg_chat_id = None
        except Exception as e:  # noqa: BLE001 — любая другая ошибка Telegram/сети не должна ронять бота
            row.attempts += 1
            row.error = f"{type(e).__name__}: {e}"[:300]
            if row.attempts >= MAX_ATTEMPTS:
                row.status = "failed"
                res["failed"] += 1
                log.error("сообщение #%s не доставлено после %s попыток: %s", row.id, row.attempts, row.error)
            else:
                row.next_try_at = now + timedelta(seconds=BACKOFF_SEC * 2 ** (row.attempts - 1))
                res["retry"] += 1
        else:
            row.status, row.sent_at, row.error = "sent", now_utc(), ""
            res["sent"] += 1
        if pause is not None:
            await pause()
    await session.flush()
    return res


async def cleanup(session: AsyncSession, days: int = 30) -> None:
    """Отправленное и упавшее старше N дней не нужно — чтобы таблица не росла вечно."""
    await session.execute(delete(TgOutbox).where(TgOutbox.status.in_(("sent", "failed", "fanned")),
                                                 TgOutbox.created_at < now_utc() - timedelta(days=days)))


# ---------- привязка ----------
async def make_link_code(session: AsyncSession, staff: Staff) -> str:
    """Одноразовый код на 15 минут; новый код отменяет прежний."""
    staff.tg_link_code = secrets.token_hex(6)
    staff.tg_link_expires = now_utc() + LINK_TTL
    await session.flush()
    return staff.tg_link_code


def link_url(code: str, bot_username: str) -> str:
    return f"https://t.me/{bot_username.lstrip('@')}?start={code}" if bot_username else ""


async def consume_link_code(session: AsyncSession, code: str, chat_id: int,
                            username: str | None) -> tuple[Staff | None, str]:
    """Привязать чат по коду. Возвращает (сотрудник, '') или (None, причина-для-пользователя)."""
    code = (code or "").strip().lower()
    if not code:
        return None, "Код не указан. Откройте ссылку «Подключить Telegram» в админке."
    staff = (await session.execute(select(Staff).where(Staff.tg_link_code == code).with_for_update(of=Staff))).scalar_one_or_none()
    if staff is None or not staff.active or staff.tg_link_expires is None or staff.tg_link_expires < now_utc():
        return None, "Код недействителен или устарел. Создайте новую ссылку в админке (она живёт 15 минут)."
    other = (await session.execute(select(Staff).where(Staff.tg_chat_id == chat_id, Staff.id != staff.id))).scalar_one_or_none()
    if other is not None:
        return None, f"Этот Telegram уже привязан к сотруднику «{other.name}». Сначала отключите его в админке."
    staff.tg_chat_id, staff.tg_username = chat_id, (username or "")[:64] or None
    staff.tg_link_code = staff.tg_link_expires = None  # код одноразовый
    from app.services.audit import audit
    audit(session, staff.id, "tg_link", f"staff:{staff.id}", username or "", source="bot")
    await session.flush()
    return staff, ""


async def unlink(session: AsyncSession, staff: Staff) -> None:
    staff.tg_chat_id = staff.tg_username = staff.tg_link_code = staff.tg_link_expires = None
    await session.flush()


async def staff_by_chat(session: AsyncSession, chat_id: int) -> Staff | None:
    """Команды работают только для привязанных и активных сотрудников."""
    s = (await session.execute(select(Staff).where(Staff.tg_chat_id == chat_id))).scalar_one_or_none()
    return s if s is not None and s.active else None
