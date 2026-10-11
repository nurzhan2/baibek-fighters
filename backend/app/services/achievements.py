"""Ачивки (поясов нет — решение заказчика 11.10)."""
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Achievement, Attendance, UserAchievement
from app.timeutil import to_local

# code, title, title_kk, описание, иконка
CATALOG = [
    ("first_visit", "Первая тренировка", "Алғашқы жаттығу", "Ты сделал первый шаг", "flag"),
    ("visits_10", "10 тренировок", "10 жаттығу", "10 тренировок позади", "fitness_center"),
    ("visits_25", "25 тренировок", "25 жаттығу", "25 тренировок позади", "fitness_center"),
    ("visits_50", "50 тренировок", "50 жаттығу", "Полсотни — это сила", "fitness_center"),
    ("visits_100", "100 тренировок", "100 жаттығу", "Сотня! Настоящий боец", "military_tech"),
    ("visits_250", "250 тренировок", "250 жаттығу", "Легенда зала", "military_tech"),
    ("streak_5", "Стрик 5", "Стрик 5", "5 тренировок подряд", "local_fire_department"),
    ("streak_10", "Стрик 10", "Стрик 10", "10 тренировок подряд", "local_fire_department"),
    ("streak_25", "Стрик 25", "Стрик 25", "25 тренировок подряд", "local_fire_department"),
    ("streak_50", "Стрик 50", "Стрик 50", "50 тренировок подряд", "local_fire_department"),
    ("weeks_4", "4 недели подряд", "4 апта қатарынан", "Месяц без пропусков нормы", "calendar_month"),
    ("weeks_12", "12 недель подряд", "12 апта қатарынан", "Квартал дисциплины", "calendar_month"),
    ("weeks_26", "26 недель подряд", "26 апта қатарынан", "Полгода стабильности", "calendar_month"),
    ("early_bird", "Ранняя пташка", "Ерте тұрған", "Тренировка до 9:00", "wb_twilight"),
    ("brought_friend", "Привёл друга", "Дос әкелді", "Друг купил абонемент по твоему коду", "group_add"),
    # s18: результаты турниров из админки («Соревнования» → результаты)
    ("first_tournament", "Первый турнир", "Алғашқы турнир", "Выступил на турнире за зал", "sports"),
    ("medal_gold", "Золото турнира", "Турнир алтыны", "1 место на турнире", "emoji_events"),
    ("medal_silver", "Серебро турнира", "Турнир күмісі", "2 место на турнире", "military_tech"),
    ("medal_bronze", "Бронза турнира", "Турнир қоласы", "3 место на турнире", "workspace_premium"),
]
VISIT_STEPS = {"visits_10": 10, "visits_25": 25, "visits_50": 50, "visits_100": 100, "visits_250": 250}
STREAK_STEPS = {"streak_5": 5, "streak_10": 10, "streak_25": 25, "streak_50": 50}
WEEK_STEPS = {"weeks_4": 4, "weeks_12": 12, "weeks_26": 26}


async def ensure_catalog(session: AsyncSession) -> None:
    have = {c for (c,) in (await session.execute(select(Achievement.code))).all()}
    for i, (code, title, title_kk, desc, icon) in enumerate(CATALOG):
        if code not in have:
            session.add(Achievement(code=code, title=title, title_kk=title_kk, description=desc,
                                    description_kk=desc, icon=icon, sort=i))
    await session.flush()


async def grant_by_code(session: AsyncSession, profile_id: int, code: str) -> Achievement | None:
    ach = (await session.execute(select(Achievement).where(Achievement.code == code))).scalar_one_or_none()
    if ach is None:
        await ensure_catalog(session)
        ach = (await session.execute(select(Achievement).where(Achievement.code == code))).scalar_one_or_none()
    if ach is None:
        return None
    got = (await session.execute(select(UserAchievement.id).where(
        UserAchievement.profile_id == profile_id, UserAchievement.achievement_id == ach.id))).first()
    if got:
        return None
    session.add(UserAchievement(profile_id=profile_id, achievement_id=ach.id))
    await session.flush()
    return ach


async def total_visits(session: AsyncSession, profile_id: int) -> int:
    return (await session.execute(select(func.count()).select_from(Attendance).where(
        Attendance.profile_id == profile_id))).scalar_one()


async def evaluate(session: AsyncSession, profile_id: int, *, streak_best: int, week_best: int,
                   last_checked_at=None) -> list[Achievement]:
    """Проверяет все условия и выдаёт новые ачивки. Возвращает только что полученные."""
    await ensure_catalog(session)
    visits = await total_visits(session, profile_id)
    codes: list[str] = []
    if visits >= 1:
        codes.append("first_visit")
    codes += [c for c, n in VISIT_STEPS.items() if visits >= n]
    codes += [c for c, n in STREAK_STEPS.items() if streak_best >= n]
    codes += [c for c, n in WEEK_STEPS.items() if week_best >= n]
    if last_checked_at is not None and to_local(last_checked_at).hour < 9:
        codes.append("early_bird")
    new = []
    for code in codes:
        a = await grant_by_code(session, profile_id, code)
        if a:
            new.append(a)
    return new
