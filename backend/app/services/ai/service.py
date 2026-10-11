"""Бизнес-логика ИИ-помощника: доступность, лимит, контекст клиента, нормализация ответов модели."""
import base64
from datetime import date, datetime, timedelta, timezone

from sqlalchemy import func, select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.deps import api_error
from app.models import AiPlan, AiUsage, Attendance, Profile, User
from app.services import app_settings
from app.services.ai import cost, provider
from app.services.iap import subscription as subs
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


# ---------- доступ (подписка) и пробный лимит ----------
async def free_total(session: AsyncSession) -> int:
    return max(int(await app_settings.get(session, "ai_free_food_photos") or 0), 0)


async def free_left(session: AsyncSession, user: User) -> int:
    used = (await session.execute(select(User.ai_free_used).where(User.id == user.id))).scalar_one()
    return max(await free_total(session) - used, 0)


async def has_access(session: AsyncSession, user: User) -> bool:
    return subs.has_access(await subs.get(session, user.id))


async def authorize(session: AsyncSession, user: User, kind: str) -> bool:
    """Проверка на сервере перед платным вызовом. True — идём по пробному лимиту (только фото еды),
    False — по подписке. Иначе 402. Состояние подписки приходит из стора (webhook/verify), не из приложения."""
    if await has_access(session, user):
        return False
    if kind == "food" and await free_left(session, user) > 0:
        return True
    raise api_error(402, "ai_subscription_required", "Для этого нужна подписка ИИ")


async def spend_free(session: AsyncSession, user: User) -> None:
    """Атомарно занимает один пробный анализ (параллельные запросы не обойдут лимит)."""
    total = await free_total(session)
    got = (await session.execute(update(User).where(User.id == user.id, User.ai_free_used < total)
                                 .values(ai_free_used=User.ai_free_used + 1).returning(User.id))).scalar_one_or_none()
    if got is None:
        await session.rollback()
        raise api_error(402, "ai_subscription_required", "Пробные анализы закончились — оформите подписку ИИ")
    await session.commit()


async def refund_free(session: AsyncSession, user: User) -> None:
    await session.execute(update(User).where(User.id == user.id, User.ai_free_used > 0)
                          .values(ai_free_used=User.ai_free_used - 1))
    await session.commit()


async def check_plan_limit(session: AsyncSession, user: User, kind: str) -> None:
    """Планы дороже обычных запросов — отдельный недельный лимит на аккаунт (на каждый вид плана)."""
    limit = int(await app_settings.get(session, "ai_plans_per_week") or 0)
    since = datetime.now(timezone.utc) - timedelta(days=7)
    n = (await session.execute(select(func.count()).select_from(AiPlan).join(Profile, Profile.id == AiPlan.profile_id)
                               .where(Profile.user_id == user.id, AiPlan.kind == kind,
                                      AiPlan.created_at >= since))).scalar_one()
    if n >= limit:
        raise api_error(429, "ai_plan_limit", f"Лимит планов на неделю исчерпан ({limit}). Попробуйте позже")


async def status_payload(session: AsyncSession, user: User) -> dict:
    from app.config import settings
    enabled = await is_enabled(session)
    limit = await daily_limit(session)
    used = await used_today(session, user.id) if enabled else 0
    sub = await subs.get(session, user.id)
    monthly = int(await app_settings.get(session, "ai_price_monthly") or 0)
    yearly = int(await app_settings.get(session, "ai_price_yearly") or 0)
    save = round((1 - yearly / (monthly * 12)) * 100) if monthly and 0 < yearly < monthly * 12 else 0
    base = settings.public_base_url.rstrip("/")
    return {"enabled": enabled, "daily_limit": limit, "used_today": used, "remaining": max(limit - used, 0),
            "access": subs.has_access(sub), "subscription": subs.sub_dict(sub),
            "free": {"food_photos_total": await free_total(session), "food_photos_left": await free_left(session, user)},
            "products": [{"id": "ai_monthly", "period": "month", "price": monthly},
                         {"id": "ai_yearly", "period": "year", "price": yearly, "save_percent": save}],
            "legal": {"terms_url": f"{base}/legal/offer", "privacy_url": f"{base}/legal/privacy"}}


async def log_cost(session: AsyncSession, user: User, kind: str, messages: list[dict], reply: str | None,
                   tier: str, *, ok: bool, free: bool) -> None:
    """Пишет расход вызова: токены из usage провайдера, а если его нет — оценка по длине текста."""
    u = provider.take_usage()
    model = u.model if u else provider.model_for(tier)
    pt, ct = (u.prompt_tokens, u.completion_tokens) if u else cost.estimate_tokens(messages, reply or "")
    await cost.log_call(session, user_id=user.id, kind=kind, model=model, prompt_tokens=pt,
                        completion_tokens=ct, ok=ok, free=free)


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
        if effective_status(m, today) == "active":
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
