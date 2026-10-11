"""Оболочка над aiogram 3: приём команд (long polling или webhook) и фоновая отправка очереди с повторами."""
import asyncio
import logging
import time

from aiogram import Bot, Dispatcher, F
from aiogram.client.default import DefaultBotProperties
from aiogram.enums import ParseMode
from aiogram.exceptions import TelegramForbiddenError, TelegramNetworkError, TelegramRetryAfter
from aiogram.filters import Command, CommandObject
from aiogram.types import BotCommand, CallbackQuery, InlineKeyboardButton, InlineKeyboardMarkup, Message

from app.config import settings
from app.db import SessionLocal
from app.services import tg
from app.tgbot import logic

log = logging.getLogger("tgbot")

SEND_PAUSE = 0.05  # ≈20 сообщений в секунду — под лимитом Telegram (30/с на бота)
LOOP_SEC = 2
CMD_COOLDOWN = 2.0  # отчёты считаются в БД — не даём завалить их повторами одной кнопки


def keyboard(rows: list[list[dict]] | None) -> InlineKeyboardMarkup | None:
    if not rows:
        return None
    return InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text=b["text"], url=b["url"]) if "url" in b
         else InlineKeyboardButton(text=b["text"], callback_data=b["data"]) for b in row] for row in rows])


class AiogramSender:
    """Приводит исключения aiogram к тем, что понимает очередь (`tg.deliver`)."""

    def __init__(self, bot: Bot):
        self.bot = bot

    async def send(self, chat_id: int, text: str, markup: list | None) -> None:
        try:
            await self.bot.send_message(chat_id, text, reply_markup=keyboard(markup), disable_web_page_preview=True)
        except TelegramRetryAfter as e:
            raise tg.SendRetryAfter(e.retry_after) from e
        except TelegramForbiddenError as e:
            raise tg.SendForbidden(str(e)) from e
        except TelegramNetworkError:
            raise  # временный сбой сети — очередь повторит


async def answer(message: Message, reply: logic.Reply) -> None:
    if reply.text:
        await message.answer(reply.text, reply_markup=keyboard(reply.buttons), disable_web_page_preview=True)
    if reply.contact:
        phone, name = reply.contact
        await message.answer_contact(phone_number=phone, first_name=name)


def build_dispatcher() -> Dispatcher:
    dp = Dispatcher()
    last_call: dict[int, float] = {}

    def throttled(chat_id: int) -> bool:
        now = time.monotonic()
        if now - last_call.get(chat_id, 0) < CMD_COOLDOWN:
            return True
        last_call[chat_id] = now
        if len(last_call) > 1000:  # не копим чаты бесконечно
            last_call.clear()
        return False

    @dp.message(Command("start", "help", "today", "week", "expiring", "client", "unlink"))
    async def on_command(message: Message, command: CommandObject) -> None:
        if message.chat.type != "private":  # в группах бот молчит: отчёты с деньгами не должны попасть в общий чат
            return
        if throttled(message.chat.id):
            return
        try:
            async with SessionLocal() as session:
                reply = await logic.handle_command(session, message.chat.id, command.command, command.args or "",
                                                   message.from_user.username if message.from_user else None)
            await answer(message, reply)
        except Exception:  # noqa: BLE001 — ошибка команды не должна ронять бота
            log.exception("ошибка команды /%s", command.command)
            await message.answer("Что-то пошло не так, попробуйте ещё раз чуть позже.")

    @dp.callback_query(F.data)
    async def on_callback(cb: CallbackQuery) -> None:
        await cb.answer()
        if cb.message is None or cb.message.chat.type != "private" or throttled(cb.message.chat.id):
            return
        try:
            async with SessionLocal() as session:
                reply = await logic.handle_callback(session, cb.message.chat.id, cb.data)
            await answer(cb.message, reply)
        except Exception:  # noqa: BLE001
            log.exception("ошибка кнопки %s", cb.data)

    return dp


async def pump_once(sender: tg.Sender) -> dict:
    """Один оборот фонового цикла: события → получатели, отправка, ежедневный отчёт, уборка раз в сутки."""
    async with SessionLocal() as session:
        await tg.fan_out(session)
        await session.commit()
    async with SessionLocal() as session:
        res = await tg.deliver(session, sender, pause=lambda: asyncio.sleep(SEND_PAUSE))
        await session.commit()
    async with SessionLocal() as session:
        await logic.run_daily_report(session)
    return res


async def worker(sender: tg.Sender, stop: asyncio.Event) -> None:
    cleaned = 0.0
    while not stop.is_set():
        try:
            res = await pump_once(sender)
            if any(res.values()):
                log.info("очередь: %s", res)
            if time.monotonic() - cleaned > 86400:
                async with SessionLocal() as session:
                    await tg.cleanup(session)
                    await session.commit()
                cleaned = time.monotonic()
        except Exception:  # noqa: BLE001 — БД или Telegram недоступны: подождём и попробуем снова
            log.exception("сбой цикла отправки")
            await asyncio.sleep(10)
        try:
            await asyncio.wait_for(stop.wait(), LOOP_SEC)
        except asyncio.TimeoutError:
            pass


async def run() -> None:
    if not settings.telegram_bot_token:
        raise SystemExit("TELEGRAM_BOT_TOKEN не задан: создайте бота у @BotFather (docs/OWNER_TODO.md) и впишите токен в .env")
    bot = Bot(settings.telegram_bot_token, default=DefaultBotProperties(parse_mode=ParseMode.HTML))
    dp = build_dispatcher()
    stop = asyncio.Event()
    await bot.set_my_commands([
        BotCommand(command="today", description="Сводка за сегодня"),
        BotCommand(command="week", description="Сводка за 7 дней"),
        BotCommand(command="client", description="Карточка клиента: /client телефон или имя"),
        BotCommand(command="expiring", description="Кончаются абонементы"),
        BotCommand(command="help", description="Справка"),
    ])
    task = asyncio.create_task(worker(AiogramSender(bot), stop))
    try:
        if settings.telegram_mode == "webhook":
            await _run_webhook(bot, dp)
        else:
            await bot.delete_webhook()
            log.info("бот запущен (long polling)")
            await dp.start_polling(bot, handle_signals=True)
    finally:
        stop.set()
        await task
        await bot.session.close()


async def _run_webhook(bot: Bot, dp: Dispatcher) -> None:
    from aiohttp import web
    from aiogram.webhook.aiohttp_server import SimpleRequestHandler, setup_application
    if not settings.telegram_webhook_url:
        raise SystemExit("TELEGRAM_MODE=webhook требует TELEGRAM_WEBHOOK_URL (https://…/tg/webhook)")
    secret = settings.telegram_webhook_secret or None
    await bot.set_webhook(settings.telegram_webhook_url, secret_token=secret, drop_pending_updates=False)
    app = web.Application()
    path = "/" + settings.telegram_webhook_url.split("/", 3)[-1]
    SimpleRequestHandler(dp, bot, secret_token=secret).register(app, path=path)
    setup_application(app, dp, bot=bot)
    runner = web.AppRunner(app)
    await runner.setup()
    await web.TCPSite(runner, "0.0.0.0", settings.telegram_webhook_port).start()
    log.info("бот запущен (webhook %s, порт %s)", settings.telegram_webhook_url, settings.telegram_webhook_port)
    await asyncio.Event().wait()
