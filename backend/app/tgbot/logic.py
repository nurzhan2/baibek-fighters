"""Логика команд бота без aiogram: принимает чат и текст, возвращает готовый ответ. Так права и привязку можно проверить
тестами, а `bot.py` остаётся тонкой обёрткой над Telegram API."""
import logging
from dataclasses import dataclass, field

from sqlalchemy.ext.asyncio import AsyncSession

from app.services import app_settings, tg, tg_reports as rep
from app.timeutil import local_now

log = logging.getLogger("tgbot")

NO_ACCESS = ("⛔ Этот чат не привязан к сотруднику. Откройте админку → «Сотрудники» → «Подключить Telegram» "
             "и перейдите по ссылке.")


@dataclass
class Reply:
    text: str = ""
    buttons: list[list[dict]] = field(default_factory=list)  # [[{"text":…, "url":…} | {"text":…, "data":…}]]
    contact: tuple[str, str] | None = None  # (телефон, имя): карточка контакта — по ней можно позвонить одним тапом


async def handle_command(session: AsyncSession, chat_id: int, command: str, arg: str = "",
                         username: str | None = None) -> Reply:
    command = command.lower().lstrip("/").split("@")[0]
    if command == "start" and arg.strip():
        staff, err = await tg.consume_link_code(session, arg, chat_id, username)
        if staff is None:
            return Reply(f"❌ {err}")
        await session.commit()
        return Reply(f"✅ Готово, {rep.esc(staff.name)}! Telegram подключён.\n\n{rep.help_text(staff)}")
    staff = await tg.staff_by_chat(session, chat_id)
    if staff is None:
        return Reply(NO_ACCESS)
    if command in ("start", "help"):
        return Reply(rep.help_text(staff))
    if command == "today":
        return Reply(await rep.build_report(session, staff, "today", title="Сегодня"))
    if command == "week":
        return Reply(await rep.build_report(session, staff, "week", title="Последние 7 дней"))
    if command == "expiring":
        return Reply(await rep.expiring_text(session, staff))
    if command == "client":
        return await _client(session, staff, arg)
    if command == "unlink":
        await tg.unlink(session, staff)
        await session.commit()
        return Reply("Telegram отключён. Чтобы подключить снова, создайте ссылку в админке.")
    return Reply("Не знаю такой команды. /help — список команд.")


async def _client(session: AsyncSession, staff, query: str) -> Reply:
    if not query.strip():
        return Reply("Укажите телефон или имя: /client +77011234567 или /client Айдар")
    found = await rep.find_clients(session, staff, query)
    if not found:
        return Reply("Никого не нашёл. Проверьте номер/имя (минимум 2 символа).")
    if len(found) == 1:
        return await card_reply(session, staff, found[0][0])
    return Reply(f"Найдено несколько ({len(found)}), выберите:",
                 [[{"text": f"{n or '(без имени)'} · {p}", "data": f"c:{pid}"}] for pid, n, p in found])


async def card_reply(session: AsyncSession, staff, profile_id: int) -> Reply:
    card = await rep.client_card(session, staff, profile_id)
    if card is None:
        return Reply("Клиент не найден или недоступен вам.")
    return Reply(card.text, [[{"text": "📞 Позвонить", "data": f"call:{profile_id}"},
                              {"text": "💬 WhatsApp", "url": card.wa_url}]])


async def handle_callback(session: AsyncSession, chat_id: int, data: str) -> Reply:
    staff = await tg.staff_by_chat(session, chat_id)
    if staff is None:
        return Reply(NO_ACCESS)
    kind, _, raw = data.partition(":")
    if not raw.isdigit():
        return Reply("Кнопка устарела.")
    if kind == "c":
        return await card_reply(session, staff, int(raw))
    if kind == "call":
        card = await rep.client_card(session, staff, int(raw))  # те же права, что у карточки
        if card is None:
            return Reply("Клиент не найден или недоступен вам.")
        # Telegram не разрешает tel: в кнопках, поэтому шлём карточку контакта — на ней есть кнопка «Позвонить»
        return Reply(contact=(card.phone, card.name or "Клиент"))
    return Reply("Кнопка устарела.")


async def run_daily_report(session: AsyncSession, now_local=None) -> int:
    """Раз в сутки в заданное время кладёт в очередь отчёт каждому привязанному сотруднику (по его роли).
    Возвращает число поставленных сообщений. Вызывается циклом бота каждые несколько секунд — дёшево, пока не пора."""
    now_local = now_local or local_now()
    cfg = await app_settings.get_all(session)
    if not rep.report_due(now_local, cfg["tg_report_time"], cfg["tg_report_last"] or None):
        return 0
    # отметку ставим до сборки: сбой одного отчёта не должен привести к повторной рассылке всем каждые 5 секунд
    await app_settings.set_value(session, "tg_report_last", now_local.date().isoformat())
    await session.commit()
    sent = 0
    for staff in await tg.linked_staff(session):
        if not tg.kind_enabled(staff, "report"):
            continue
        try:
            text = await rep.build_report(session, staff, "today", title="Итоги дня", tomorrow=True)
        except Exception:  # noqa: BLE001
            log.exception("отчёт для сотрудника #%s не собран", staff.id)
            text = "Не удалось собрать отчёт за день — загляните в админку. Мы уже знаем об ошибке."
        sent += tg.enqueue_to(session, staff, "report", text)
    await session.commit()
    return sent
