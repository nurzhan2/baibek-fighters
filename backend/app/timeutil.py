"""Всё время в БД хранится в UTC, а «календарные» понятия (день посещения,
неделя, месяц) считаются по Asia/Almaty."""
from datetime import date, datetime, time, timedelta, timezone
from zoneinfo import ZoneInfo

TZ = ZoneInfo("Asia/Almaty")


def now_utc() -> datetime:
    return datetime.now(timezone.utc)


def to_local(dt: datetime) -> datetime:
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(TZ)


def local_now() -> datetime:
    return datetime.now(TZ)


def local_today() -> date:
    return local_now().date()


def combine_local(d: date, t: time) -> datetime:
    return datetime.combine(d, t, tzinfo=TZ)


def week_start(d: date) -> date:
    return d - timedelta(days=d.weekday())


def month_key(d: date) -> str:
    return f"{d.year:04d}-{d.month:02d}"
