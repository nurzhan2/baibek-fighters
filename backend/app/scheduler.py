"""Фоновые задачи внутри процесса (APScheduler, Asia/Almaty)."""
import logging

from apscheduler.schedulers.asyncio import AsyncIOScheduler
from apscheduler.triggers.cron import CronTrigger

from app.db import SessionLocal
from app.services.reminders import run_reminders
from app.services.streaks import recalc_all
from app.timeutil import TZ

log = logging.getLogger("jobs")


async def nightly_job() -> None:
    """00:30 — пересчёт стриков у всех (пропуски вчерашнего дня) и напоминания."""
    async with SessionLocal() as session:
        n = await recalc_all(session)
        counts = await run_reminders(session)
        await session.commit()
    log.info("Ночная задача: стрик пересчитан у %s профилей, напоминания %s", n, counts)


async def hourly_job() -> None:
    async with SessionLocal() as session:
        counts = await run_reminders(session)
        await session.commit()
    log.info("Почасовые напоминания: %s", counts)


def create_scheduler() -> AsyncIOScheduler:
    sched = AsyncIOScheduler(timezone=TZ)
    sched.add_job(nightly_job, CronTrigger(hour=0, minute=30, timezone=TZ), id="nightly", replace_existing=True)
    sched.add_job(hourly_job, CronTrigger(minute=5, timezone=TZ), id="hourly", replace_existing=True)
    return sched
