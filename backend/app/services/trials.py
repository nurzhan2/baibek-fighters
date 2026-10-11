"""Заявки на пробное занятие — общий путь для приложения и сайта (s16).

Уведомление в Telegram-бот (s17) кладётся в очередь здесь же, в транзакции заявки; `on_new_trial` — для прочих подписчиков.
Создание заявки живёт в одном месте, чтобы сайт и приложение не расходились."""
import logging
from collections.abc import Awaitable, Callable

from sqlalchemy.ext.asyncio import AsyncSession

from app.models import TrialRequest
from app.timeutil import now_utc

log = logging.getLogger("trials")

# подписчики на новую заявку (s17: бот). Ошибка подписчика не должна терять саму заявку
_listeners: list[Callable[[TrialRequest], Awaitable[None]]] = []


def on_new_trial(fn: Callable[[TrialRequest], Awaitable[None]]) -> Callable[[TrialRequest], Awaitable[None]]:
    _listeners.append(fn)
    return fn


async def create(session: AsyncSession, *, name: str, phone: str, section_id: int | None, source: str,
                 comment: str = "", preferred_time: str = "", user_id: int | None = None, lang: str = "ru",
                 consent: bool = False) -> TrialRequest:
    t = TrialRequest(user_id=user_id, name=name.strip()[:120], phone=phone, section_id=section_id,
                     comment=comment.strip()[:300], preferred_time=preferred_time.strip()[:60],
                     source=source, lang="kk" if lang == "kk" else "ru", consent_at=now_utc() if consent else None)
    session.add(t)
    await session.flush()
    from app.services.tg_events import on_trial  # Telegram-бот (s17); в той же транзакции, что и заявка
    await on_trial(session, t)
    await session.commit()
    log.info("новая заявка на пробное #%s (%s)", t.id, source)
    for fn in _listeners:
        try:
            await fn(t)
        except Exception:  # noqa: BLE001 — уведомление вторично, заявка уже сохранена
            log.exception("уведомление о заявке #%s не отправлено", t.id)
    return t
