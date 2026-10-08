"""Бизнес-логика ИИ-помощника: доступность, лимит, контекст клиента, нормализация ответов модели."""
import base64
from datetime import date, timedelta

from sqlalchemy import func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.deps import api_error
from app.models import AiUsage, Attendance, Profile, User
from app.services import app_settings
from app.services.ai import provider
from app.services.ai.nutrition import age_years, norm_for_profile
from app.services.memberships import effective_status, profile_memberships
from app.services.schedule import slots_for_range
from app.timeutil import local_today


async def is_enabled(session: AsyncSession) -> bool:
    """ИИ включён, только если владелец включил флаг И на сервере задан ключ провайдера."""
    return bool(await app_settings.get(session, "ai_enabled")) and provider.is_configured()


async def require_enabled(session: AsyncSession) -> None:
    if not await is_enabled(session):
        raise api_error(503, "ai_disabled", "ИИ-помощник сейчас недоступен")


async def daily_limit(session: AsyncSession) -> int:
    return int(await app_settings.get(session, "ai_daily_limit") or 0)


async def used_today(session: AsyncSession, user_id: int) -> int:
    row = (await session.execute(select(AiUsage.count).where(
        AiUsage.user_id == user_id, AiUsage.date == local_today()))).scalar_one_or_none()
    return row or 0


async def spend(session: AsyncSession, user: User) -> None:
    """Списывает один запрос из дневного лимита (атомарно, чтобы параллельные запросы не обошли лимит).
    Лимит — на аккаунт, а не на профиль ребёнка."""
    limit = await daily_limit(session)
    stmt = insert(AiUsage).values(user_id=user.id, date=local_today(), count=1).on_conflict_do_update(
        index_elements=["user_id", "date"], set_={"count": AiUsage.count + 1},
        where=AiUsage.count < limit).returning(AiUsage.count)
    got = None if limit <= 0 else (await session.execute(stmt)).scalar_one_or_none()
    if got is None:
        await session.rollback()
        raise api_error(429, "ai_limit", f"Дневной лимит ИИ-запросов исчерпан ({limit}). Попробуйте завтра")
    await session.commit()


async def refund(session: AsyncSession, user: User) -> None:
    """Сбой провайдера — не вина клиента, возвращаем запрос в лимит."""
    await session.execute(AiUsage.__table__.update().where(
        AiUsage.user_id == user.id, AiUsage.date == local_today(), AiUsage.count > 0)
        .values(count=AiUsage.count - 1))
    await session.commit()


async def sessions_per_week(session: AsyncSession, profile_id: int) -> float:
    since = local_today() - timedelta(days=28)
    n = (await session.execute(select(func.count()).select_from(Attendance).where(
        Attendance.profile_id == profile_id, Attendance.date >= since))).scalar_one()
    return n / 4


async def profile_norm(session: AsyncSession, p: Profile) -> dict:
    return norm_for_profile(p, local_today(), await sessions_per_week(session, p.id))


async def client_section_ids(session: AsyncSession, p: Profile) -> list[int]:
    """Секции клиента: по действующим абонементам, а если их нет — интересы из онбординга."""
    today = local_today()
    ids: list[int] = []
    for m in await profile_memberships(session, p.id):
        if effective_status(m, today) in ("active", "frozen"):
            ids += [s for s in m.section_ids if s not in ids]
    return ids or list(p.section_ids or [])


async def week_schedule(session: AsyncSession, section_ids: list[int], start: date) -> dict[date, list[dict]]:
    out: dict[date, list[dict]] = {}
    if not section_ids:
        return out
    for slot, d, cancelled in await slots_for_range(session, start, start + timedelta(days=6),
                                                    section_ids=section_ids):
        if cancelled:
            continue
        out.setdefault(d, []).append({"time": slot.start_time.strftime("%H:%M"),
                                      "end": slot.end_time.strftime("%H:%M"), "section": slot.section.name,
                                      "trainer": slot.trainer.name if slot.trainer else None})
    return out


def profile_brief(p: Profile, norm: dict, section_names: list[str], today: date) -> str:
    goals = {"lose_weight": "снизить вес", "get_fit": "быть в форме", "learn": "научиться драться",
             "compete": "выступать на соревнованиях"}
    exp = {"newbie": "новичок", "1_3": "1-3 года", "3_plus": "более 3 лет", "pro": "профессионал"}
    gender = {"m": "м", "f": "ж"}.get(p.gender or "", "не указан")
    parts = [
        f"Возраст: {age_years(p.birth_date, today)}" if p.birth_date else "Возраст: не указан",
        f"Пол: {gender}",
        f"Рост: {p.height_cm or '?'} см, вес: {p.weight_kg or '?'} кг",
        f"Опыт: {exp.get(p.experience or '', 'не указан')}",
        f"Цель: {goals.get(p.goal or '', 'не указана')}",
        f"Секции: {', '.join(section_names) or 'не указаны'}",
        "Ребёнок: только безопасные общеукрепляющие нагрузки, без диет" if p.is_child else "",
    ]
    if norm["ready"]:
        parts.append(f"Суточная норма: {norm['kcal']} ккал, Б {norm['protein']} г, Ж {norm['fat']} г, "
                     f"У {norm['carbs']} г")
    return "\n".join(x for x in parts if x)


def image_data_url(data: bytes, content_type: str) -> str:
    return f"data:{content_type};base64,{base64.b64encode(data).decode()}"


def _num(v, lo: float, hi: float, default: float = 0) -> float:
    try:
        x = float(v)
    except (TypeError, ValueError):
        return default
    return min(max(x, lo), hi)


def normalize_food(raw: dict) -> dict:
    items = []
    for it in (raw.get("items") or [])[:12]:
        if not isinstance(it, dict) or not str(it.get("name", "")).strip():
            continue
        items.append({"name": str(it["name"]).strip()[:160], "grams": int(_num(it.get("grams"), 0, 3000)),
                      "kcal": int(_num(it.get("kcal"), 0, 5000)),
                      "protein": round(_num(it.get("protein"), 0, 500), 1),
                      "fat": round(_num(it.get("fat"), 0, 500), 1),
                      "carbs": round(_num(it.get("carbs"), 0, 800), 1),
                      "confidence": round(_num(it.get("confidence"), 0, 1, 0.5), 2)})
    return {"items": items, "comment": str(raw.get("comment") or "")[:300]}


def normalize_workout(raw: dict, start: date, schedule: dict[date, list[dict]]) -> dict:
    """Ровно 7 дней. Зал берём из реального расписания, а не из слов модели — иначе она может выдумать
    занятие, которого нет (или забыть настоящее)."""
    model_days = [d for d in (raw.get("days") or []) if isinstance(d, dict)]
    by_date = {str(d.get("date")): d for d in model_days}
    days = []
    for i in range(7):
        day = start + timedelta(days=i)
        m = by_date.get(day.isoformat()) or (model_days[i] if i < len(model_days) else {})
        exercises = [str(x)[:200] for x in (m.get("exercises") or []) if x][:12]
        slots = schedule.get(day, [])
        if slots:
            first = slots[0]
            days.append({"date": day.isoformat(), "weekday": day.weekday(), "type": "gym",
                         "title": str(m.get("title") or first["section"])[:80],
                         "time": first["time"], "end": first["end"], "section": first["section"],
                         "trainer": first["trainer"], "duration_min": int(_num(m.get("duration_min"), 20, 180, 90)),
                         "exercises": exercises})
        else:
            typ = m.get("type") if m.get("type") in ("home", "rest") else ("home" if exercises else "rest")
            days.append({"date": day.isoformat(), "weekday": day.weekday(), "type": typ,
                         "title": str(m.get("title") or ("Отдых" if typ == "rest" else "ОФП дома"))[:80],
                         "time": None, "end": None, "section": None, "trainer": None,
                         "duration_min": 0 if typ == "rest" else int(_num(m.get("duration_min"), 10, 120, 30)),
                         "exercises": [] if typ == "rest" else exercises})
    return {"summary": str(raw.get("summary") or "")[:600], "days": days,
            "tips": [str(t)[:240] for t in (raw.get("tips") or []) if t][:6]}


def normalize_nutrition(raw: dict, days_n: int) -> dict:
    days = []
    for i, d in enumerate([x for x in (raw.get("days") or []) if isinstance(x, dict)][:days_n]):
        meals = []
        for m in [x for x in (d.get("meals") or []) if isinstance(x, dict)][:6]:
            meal = m.get("meal") if m.get("meal") in ("breakfast", "lunch", "dinner", "snack") else "snack"
            meals.append({"meal": meal, "title": str(m.get("title") or "")[:120],
                          "items": [str(x)[:120] for x in (m.get("items") or []) if x][:10],
                          "kcal": int(_num(m.get("kcal"), 0, 3000)), "protein": int(_num(m.get("protein"), 0, 300)),
                          "fat": int(_num(m.get("fat"), 0, 300)), "carbs": int(_num(m.get("carbs"), 0, 600))})
        days.append({"day": i + 1, "meals": meals, "total_kcal": sum(x["kcal"] for x in meals)})
    return {"summary": str(raw.get("summary") or "")[:600], "days": days,
            "tips": [str(t)[:240] for t in (raw.get("tips") or []) if t][:6]}
