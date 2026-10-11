"""День рождения (s18): только поздравление, без скидки (решение заказчика 11.10).
Утром по Алматы — пуш и запись в ленте; весь день на главной — праздничная карточка. Ребёнку поздравление получает
родитель (с именем ребёнка). Тексты — шаблоны `birthday` / `birthday_child` в админке."""
from datetime import date, datetime

from sqlalchemy import extract, or_, and_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Profile, User
from app.services import app_settings
from app.services.app_config import notif_text
from app.services.notifications import notify
from app.timeutil import local_now, local_today

BIRTHDAY_HOUR = 9  # раньше не будим: пуш приходит утром


def _leap(y: int) -> bool:
    return y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)


def is_birthday(bd: date | None, today: date) -> bool:
    """29 февраля в невисокосный год празднуем 28-го."""
    if bd is None:
        return False
    if (bd.month, bd.day) == (today.month, today.day):
        return True
    return (bd.month, bd.day) == (2, 29) and not _leap(today.year) and (today.month, today.day) == (2, 28)


def age_on(bd: date, today: date) -> int:
    return today.year - bd.year - ((today.month, today.day) < (bd.month, bd.day))


def first_name(p: Profile) -> str:
    return (p.name or "").strip().split(" ")[0]


def _texts(cfg: dict, p: Profile, today: date, lang: str) -> tuple[str, str]:
    return notif_text(cfg, "birthday_child" if p.is_child else "birthday", lang=lang,
                      name=first_name(p), age=age_on(p.birth_date, today) if p.birth_date else "")


async def home_card(session: AsyncSession, user: User, profile: Profile, today: date | None = None) -> dict | None:
    """Карточка на главной: день рождения выбранного профиля; на своём профиле — ещё и именинники-дети."""
    today = today or local_today()
    candidates = [profile]
    if not profile.is_child:
        candidates += (await session.execute(select(Profile).where(
            Profile.user_id == user.id, Profile.is_child.is_(True), Profile.deleted_at.is_(None))
            .order_by(Profile.id))).scalars().all()
    p = next((c for c in candidates if is_birthday(c.birth_date, today) and first_name(c)), None)
    if p is None:
        return None
    cfg = await app_settings.get_all(session)
    title, body = _texts(cfg, p, today, user.lang or "ru")
    return {"profile_id": p.id, "name": first_name(p), "is_child": p.is_child, "age": age_on(p.birth_date, today),
            "title": title, "body": body}


async def run_birthdays(session: AsyncSession, now: datetime | None = None) -> int:
    """Поздравления за сегодня. Повторный запуск в тот же день ничего не дублирует (dedupe по профилю и году)."""
    now = now or local_now()
    if now.hour < BIRTHDAY_HOUR:
        return 0
    today = now.date()
    days = [(today.month, today.day)]
    if (today.month, today.day) == (2, 28) and not _leap(today.year):
        days.append((2, 29))
    cond = or_(*[and_(extract("month", Profile.birth_date) == m, extract("day", Profile.birth_date) == d)
                 for m, d in days])
    rows = (await session.execute(select(Profile, User).join(User, User.id == Profile.user_id).where(
        Profile.birth_date.is_not(None), Profile.deleted_at.is_(None), User.deleted_at.is_(None), cond))).all()
    cfg = await app_settings.get_all(session)
    sent = 0
    for p, u in rows:
        if not is_birthday(p.birth_date, today) or not first_name(p):
            continue  # без имени поздравление выглядит как рассылка «Уважаемый клиент» — не шлём
        title, body = _texts(cfg, p, today, u.lang or "ru")
        if await notify(session, u.id, "birthday", title, body, profile_id=p.id,
                        data={"profile_id": p.id}, dedupe=f"birthday:{p.id}:{today.year}"):
            sent += 1
    return sent
