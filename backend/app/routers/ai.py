"""ИИ-помощник: распознавание еды, дневник питания, планы, чат-тренер."""
from datetime import date as Date, timedelta

from fastapi import APIRouter, Depends, File, Form, Query, UploadFile
from pydantic import BaseModel, Field
from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db import get_session
from app.deps import api_error, current_user, own_profile
from app.models import AiChatMessage, AiPlan, FoodEntry, Profile, Section, User
from app.services import ratelimit
from app.services.ai import prompts, provider, service, workout
from app.services.ai.nutrition import MEALS
from app.services.ai.provider import AiProviderError
from app.services.iap import subscription
from app.services.iap.types import IapError
from app.timeutil import local_today

# ИИ стоит денег: общий предохранитель от скрипта-«насоса» (дневные лимиты по аккаунту — отдельно, в сервисе)
router = APIRouter(prefix="/ai", tags=["ai"], dependencies=[Depends(ratelimit.limiter("ai", 40, 60, per_token=True))])

MAX_PHOTO = 5 * 1024 * 1024
PHOTO_TYPES = {"image/jpeg", "image/png", "image/webp"}
HISTORY_FOR_MODEL = 10


async def _ctx(session: AsyncSession, user: User, profile_id: int | None) -> Profile:
    await service.require_enabled(session)
    return await own_profile(session, user, profile_id)


TIER = {"food": "food", "workout": "plan", "next": "plan", "nutrition": "plan", "chat": "chat"}


async def _ask(session: AsyncSession, user: User, messages: list[dict], *, kind: str, free: bool = False,
               **kw) -> str:
    """Один платный вызов модели: доступ уже проверен (`service.authorize`), здесь списываем лимит заранее
    (дневной — подписчику, пробный — без подписки), при сбое провайдера возвращаем, расход пишем в журнал."""
    if free:
        await service.spend_free(session, user)
    else:
        await service.spend(session, user)
    provider.take_usage()  # сбросить usage предыдущего вызова в этой задаче
    tier = TIER[kind]
    try:
        text = await provider.complete(messages, tier=tier, **kw)
    except AiProviderError:
        await (service.refund_free if free else service.refund)(session, user)
        await service.log_cost(session, user, kind, messages, None, tier, ok=False, free=free)
        raise api_error(502, "ai_provider_error", "ИИ сейчас не отвечает, попробуйте чуть позже")
    await service.log_cost(session, user, kind, messages, text, tier, ok=True, free=free)
    return text


async def _refund(session: AsyncSession, user: User, free: bool) -> None:
    await (service.refund_free if free else service.refund)(session, user)


async def _ask_json(session: AsyncSession, user: User, messages: list[dict], *, kind: str, free: bool = False,
                    **kw) -> dict:
    text = await _ask(session, user, messages, kind=kind, free=free, json_mode=True, **kw)
    try:
        return provider.parse_json(text)
    except AiProviderError:
        await _refund(session, user, free)
        raise api_error(502, "ai_provider_error", "ИИ вернул непонятный ответ, попробуйте ещё раз")


# ---------- статус и норма ----------
@router.get("/status")
async def status(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    return {**await service.status_payload(session, user), "disclaimer": prompts.DISCLAIMER}


# ---------- подписка (In-App Purchase) ----------
class VerifyBody(BaseModel):
    platform: str = Field(pattern="^(google|apple|mock)$")
    product_id: str | None = Field(None, max_length=40)
    purchase_token: str | None = Field(None, max_length=600)
    signed_transaction: str | None = Field(None, max_length=20000)


class RestoreBody(BaseModel):
    platform: str = Field(pattern="^(google|apple)$")
    purchases: list[dict] = Field(default_factory=list, max_length=20)


def _iap_error(e: IapError):
    return api_error(e.status, e.code, e.message)


@router.post("/subscription/verify")
async def subscription_verify(body: VerifyBody, user: User = Depends(current_user),
                              session: AsyncSession = Depends(get_session)):
    try:
        sub = await subscription.verify(session, user.id, body.platform, product_id=body.product_id,
                                        purchase_token=body.purchase_token,
                                        signed_transaction=body.signed_transaction)
    except IapError as e:
        raise _iap_error(e)
    return {"subscription": subscription.sub_dict(sub), "access": subscription.has_access(sub)}


@router.post("/subscription/restore")
async def subscription_restore(body: RestoreBody, user: User = Depends(current_user),
                               session: AsyncSession = Depends(get_session)):
    if not body.purchases:
        raise api_error(404, "iap_nothing_to_restore", "Действующих покупок не найдено")
    try:
        sub = await subscription.best_of(session, user.id, body.platform, body.purchases)
    except IapError as e:
        raise _iap_error(e)
    return {"subscription": subscription.sub_dict(sub), "access": subscription.has_access(sub)}


@router.get("/norm")
async def norm(profile_id: int | None = None, user: User = Depends(current_user),
               session: AsyncSession = Depends(get_session)):
    p = await _ctx(session, user, profile_id)
    return await service.profile_norm(session, p)


# ---------- распознавание еды ----------
@router.post("/food/recognize", dependencies=[Depends(ratelimit.limiter("ai-photo", 10, 60, per_token=True))])
async def recognize(photo: UploadFile = File(...), profile_id: int | None = Form(None),
                    user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    p = await _ctx(session, user, profile_id)
    ctype = (photo.content_type or "").lower()
    if ctype not in PHOTO_TYPES:
        raise api_error(422, "bad_image", "Нужна фотография JPEG, PNG или WebP")
    data = await photo.read(MAX_PHOTO + 1)
    if not data or len(data) > MAX_PHOTO:
        raise api_error(422, "bad_image", "Фото пустое или больше 5 МБ")
    free = await service.authorize(session, user, "food")
    messages = [{"role": "system", "content": prompts.system(user.lang)},
                {"role": "user", "content": [{"type": "text", "text": prompts.FOOD_JSON},
                                             {"type": "image_url",
                                              "image_url": {"url": service.image_data_url(data, ctype)}}]}]
    raw = await _ask_json(session, user, messages, kind="food", free=free, vision=True, max_tokens=900,
                          temperature=0.2)
    return {**service.normalize_food(raw), "profile_id": p.id}


# ---------- дневник питания ----------
class FoodBody(BaseModel):
    date: Date | None = None
    meal: str = Field(pattern="^(breakfast|lunch|dinner|snack)$")
    name: str = Field(min_length=1, max_length=160)
    grams: int = Field(0, ge=0, le=5000)
    kcal: int = Field(ge=0, le=6000)
    protein: float = Field(0, ge=0, le=500)
    fat: float = Field(0, ge=0, le=500)
    carbs: float = Field(0, ge=0, le=1000)
    source: str = Field("manual", pattern="^(photo|manual)$")
    profile_id: int | None = None


class FoodPatch(BaseModel):
    meal: str | None = Field(None, pattern="^(breakfast|lunch|dinner|snack)$")
    name: str | None = Field(None, min_length=1, max_length=160)
    grams: int | None = Field(None, ge=0, le=5000)
    kcal: int | None = Field(None, ge=0, le=6000)
    protein: float | None = Field(None, ge=0, le=500)
    fat: float | None = Field(None, ge=0, le=500)
    carbs: float | None = Field(None, ge=0, le=1000)


def food_dict(f: FoodEntry) -> dict:
    return {"id": f.id, "date": f.date.isoformat(), "meal": f.meal, "name": f.name, "grams": f.grams,
            "kcal": f.kcal, "protein": f.protein, "fat": f.fat, "carbs": f.carbs, "source": f.source}


def totals(entries: list[FoodEntry]) -> dict:
    return {"kcal": sum(e.kcal for e in entries), "protein": round(sum(e.protein for e in entries), 1),
            "fat": round(sum(e.fat for e in entries), 1), "carbs": round(sum(e.carbs for e in entries), 1)}


async def day_summary(session: AsyncSession, p: Profile, day: Date) -> dict:
    rows = list((await session.execute(select(FoodEntry).where(
        FoodEntry.profile_id == p.id, FoodEntry.date == day).order_by(FoodEntry.id))).scalars())
    return {"date": day.isoformat(), "items": [food_dict(r) for r in rows], "totals": totals(rows),
            "by_meal": {m: totals([r for r in rows if r.meal == m]) for m in MEALS},
            "norm": await service.profile_norm(session, p)}


@router.get("/food")
async def food_day(day: Date | None = Query(None, alias="date"), profile_id: int | None = None,
                   user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    p = await _ctx(session, user, profile_id)
    return await day_summary(session, p, day or local_today())


@router.post("/food", status_code=201)
async def food_add(body: FoodBody, user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    p = await _ctx(session, user, body.profile_id)
    f = FoodEntry(profile_id=p.id, date=body.date or local_today(), **body.model_dump(exclude={"date", "profile_id"}))
    session.add(f)
    await session.commit()
    return food_dict(f)


async def _own_food(session: AsyncSession, user: User, fid: int) -> FoodEntry:
    f = (await session.execute(select(FoodEntry).join(Profile, Profile.id == FoodEntry.profile_id).where(
        FoodEntry.id == fid, Profile.user_id == user.id))).scalar_one_or_none()
    if f is None:
        raise api_error(404, "food_not_found", "Запись не найдена")
    return f


@router.patch("/food/{fid}")
async def food_edit(fid: int, body: FoodPatch, user: User = Depends(current_user),
                    session: AsyncSession = Depends(get_session)):
    await service.require_enabled(session)
    f = await _own_food(session, user, fid)
    for k, v in body.model_dump(exclude_unset=True).items():
        if v is not None:
            setattr(f, k, v)
    await session.commit()
    return food_dict(f)


@router.delete("/food/{fid}")
async def food_delete(fid: int, user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    await service.require_enabled(session)
    await session.delete(await _own_food(session, user, fid))
    await session.commit()
    return {"ok": True}


@router.get("/food/history")
async def food_history(days: int = Query(7, ge=1, le=60), profile_id: int | None = None,
                       user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    """Калории по дням (для мини-графика)."""
    p = await _ctx(session, user, profile_id)
    since = local_today() - timedelta(days=days - 1)
    rows = (await session.execute(select(FoodEntry).where(
        FoodEntry.profile_id == p.id, FoodEntry.date >= since))).scalars().all()
    return {"norm": await service.profile_norm(session, p), "items": [
        {"date": (since + timedelta(days=i)).isoformat(),
         **totals([r for r in rows if r.date == since + timedelta(days=i)])} for i in range(days)]}


# ---------- планы ----------
class WorkoutBody(BaseModel):
    trainings_per_week: int | None = Field(None, ge=1, le=7)
    notes: str = Field("", max_length=300)
    limitations: str = Field("", max_length=300)  # травмы и ограничения
    profile_id: int | None = None


class NutritionBody(BaseModel):
    days: int = Field(1, ge=1, le=7)
    preferences: str = Field("", max_length=300)
    profile_id: int | None = None


def plan_dict(pl: AiPlan) -> dict:
    content = workout.upgrade_legacy(pl.content) if pl.kind == "workout" else pl.content
    out = {"id": pl.id, "kind": pl.kind, "params": pl.params, "content": content,
           "created_at": pl.created_at.isoformat()}
    if pl.kind == "workout":
        progress = pl.progress or {}
        out.update(progress=progress, done_percent=workout.done_percent(content, progress),
                   week=content.get("week", 1), trainer_edited=pl.edited_at is not None,
                   trainer_edited_at=pl.edited_at.isoformat() if pl.edited_at else None)
    return out


@router.get("/plans")
async def plans(kind: str | None = Query(None, pattern="^(workout|nutrition)$"), profile_id: int | None = None,
                limit: int = Query(5, ge=1, le=20), user: User = Depends(current_user),
                session: AsyncSession = Depends(get_session)):
    p = await _ctx(session, user, profile_id)
    q = select(AiPlan).where(AiPlan.profile_id == p.id)
    if kind:
        q = q.where(AiPlan.kind == kind)
    rows = (await session.execute(q.order_by(AiPlan.id.desc()).limit(limit))).scalars().all()
    return {"items": [plan_dict(r) for r in rows]}


async def _section_names(session: AsyncSession, ids: list[int]) -> list[str]:
    if not ids:
        return []
    return [r for r in (await session.execute(select(Section.name).where(Section.id.in_(ids)))).scalars()]


async def _build_workout(session: AsyncSession, user: User, p: Profile, *, start: Date, week: int,
                         per_week: int | None, notes: str, limitations: str, progression: str, kind: str,
                         params: dict, prev_id: int | None = None) -> AiPlan:
    """Общая часть «новый план» и «следующая неделя»: контекст → модель → проверка по списку тренажёров → план."""
    eq = await workout.load_equipment(session)
    if not eq:
        raise api_error(422, "no_equipment", "В зале не заполнен список тренажёров — план составить не из чего")
    free = await service.authorize(session, user, kind)
    await service.check_plan_limit(session, user, "workout")
    sec_ids = await service.client_section_ids(session, p)
    schedule = await service.week_schedule(session, sec_ids, start)
    norm = await service.profile_norm(session, p)
    gym_lines = "\n".join(
        f"{d.isoformat()} ({workout.WEEKDAYS[d.weekday()]}): "
        + "; ".join(f"{s['time']}-{s['end']} {s['section']}" for s in slots) for d, slots in sorted(schedule.items()))
    prompt = workout.build_prompt(start=start, week=week, eq=eq, schedule_lines=gym_lines, per_week=per_week,
                                  habits=await workout.habit_weekdays(session, p.id), progression=progression)
    user_msg = (f"{service.profile_brief(p, norm, await _section_names(session, sec_ids), start)}\n"
                f"Ограничения и травмы: {limitations or 'нет'}\nПожелания: {notes or 'нет'}\n\n{prompt}")
    raw = await _ask_json(session, user, [{"role": "system", "content": prompts.system(user.lang)},
                                          {"role": "user", "content": user_msg}], kind=kind, free=free,
                          max_tokens=3500)
    content = workout.normalize(raw, start, schedule, eq, per_week=per_week, week=week)
    if workout.count_exercises(content) == 0:
        await _refund(session, user, free)
        raise api_error(502, "ai_provider_error", "ИИ не составил план из тренажёров зала, попробуйте ещё раз")
    pl = AiPlan(profile_id=p.id, kind="workout", params={**params, "prev_plan_id": prev_id}, content=content,
                progress={})
    session.add(pl)
    await session.commit()
    return pl


@router.post("/plans/workout", status_code=201)
async def plan_workout(body: WorkoutBody, user: User = Depends(current_user),
                       session: AsyncSession = Depends(get_session)):
    p = await _ctx(session, user, body.profile_id)
    pl = await _build_workout(session, user, p, start=local_today(), week=1, per_week=body.trainings_per_week,
                              notes=body.notes, limitations=body.limitations, progression="", kind="workout",
                              params=body.model_dump(exclude={"profile_id"}))
    return plan_dict(pl)


class NextWeekBody(BaseModel):
    notes: str = Field("", max_length=300)


async def _own_plan(session: AsyncSession, user: User, plan_id: int) -> AiPlan:
    pl = (await session.execute(select(AiPlan).join(Profile, Profile.id == AiPlan.profile_id).where(
        AiPlan.id == plan_id, Profile.user_id == user.id))).scalar_one_or_none()
    if pl is None:
        raise api_error(404, "plan_not_found", "План не найден")
    return pl


@router.post("/plans/workout/{plan_id}/next", status_code=201)
async def plan_workout_next(plan_id: int, body: NextWeekBody, user: User = Depends(current_user),
                            session: AsyncSession = Depends(get_session)):
    """Прогрессия: следующая неделя на основе прошлой и процента выполнения."""
    await service.require_enabled(session)
    prev = await _own_plan(session, user, plan_id)
    if prev.kind != "workout":
        raise api_error(404, "plan_not_found", "План не найден")
    p = await session.get(Profile, prev.profile_id)
    content = workout.upgrade_legacy(prev.content)
    pct = workout.done_percent(content, prev.progress or {})
    prev_start = Date.fromisoformat(content["days"][0]["date"]) if content.get("days") else local_today()
    progression = workout.PROGRESSION.format(pct=pct, previous=workout.previous_lines(content, prev.progress or {}))
    old = prev.params or {}
    pl = await _build_workout(session, user, p, start=max(prev_start + timedelta(days=7), local_today()),
                              week=int(content.get("week", 1)) + 1, per_week=old.get("trainings_per_week"),
                              notes=body.notes or old.get("notes", ""), limitations=old.get("limitations", ""),
                              progression=progression, kind="next",
                              params={**old, "notes": body.notes or old.get("notes", ""), "prev_done_percent": pct},
                              prev_id=prev.id)
    return plan_dict(pl)


class ProgressBody(BaseModel):
    date: Date
    exercise: int = Field(ge=0, le=50)
    done: bool


@router.put("/plans/{plan_id}/progress")
async def plan_progress(plan_id: int, body: ProgressBody, user: User = Depends(current_user),
                        session: AsyncSession = Depends(get_session)):
    """Отметка выполнения упражнения. Не платное действие — подписка не нужна."""
    pl = await _own_plan(session, user, plan_id)
    content = workout.upgrade_legacy(pl.content)
    day = next((d for d in content.get("days") or [] if d.get("date") == body.date.isoformat()), None)
    if pl.kind != "workout" or day is None or body.exercise >= len(day.get("exercises") or []):
        raise api_error(422, "bad_progress", "Нет такого упражнения в плане")
    progress = {k: list(v) for k, v in (pl.progress or {}).items()}
    marks = set(progress.get(body.date.isoformat(), []))
    (marks.add if body.done else marks.discard)(body.exercise)
    progress[body.date.isoformat()] = sorted(marks)
    pl.progress = progress  # новый словарь: JSON-колонка не отслеживает мутации внутри
    await session.commit()
    return plan_dict(pl)


@router.post("/plans/nutrition", status_code=201)
async def plan_nutrition(body: NutritionBody, user: User = Depends(current_user),
                         session: AsyncSession = Depends(get_session)):
    p = await _ctx(session, user, body.profile_id)
    today = local_today()
    norm = await service.profile_norm(session, p)
    if not norm["ready"]:
        raise api_error(422, "profile_incomplete",
                        "Для плана питания укажите пол, рост, вес и дату рождения в профиле")
    await service.authorize(session, user, "nutrition")
    await service.check_plan_limit(session, user, "nutrition")
    sec_ids = await service.client_section_ids(session, p)
    user_msg = (f"{service.profile_brief(p, norm, await _section_names(session, sec_ids), today)}\n"
                f"Предпочтения и ограничения: {body.preferences or 'нет'}\n\n"
                + prompts.NUTRITION_JSON.format(days=body.days))
    raw = await _ask_json(session, user, [{"role": "system", "content": prompts.system(user.lang)},
                                          {"role": "user", "content": user_msg}], kind="nutrition",
                          max_tokens=3800)
    content = service.normalize_nutrition(raw, body.days)
    if not content["days"]:
        await service.refund(session, user)
        raise api_error(502, "ai_provider_error", "ИИ вернул пустой план, попробуйте ещё раз")
    pl = AiPlan(profile_id=p.id, kind="nutrition", params={**body.model_dump(exclude={"profile_id"}),
                                                           "kcal_norm": norm["kcal"]}, content=content)
    session.add(pl)
    await session.commit()
    return plan_dict(pl)


# ---------- чат-тренер ----------
class ChatBody(BaseModel):
    message: str = Field(min_length=1, max_length=1000)
    profile_id: int | None = None


def msg_dict(m: AiChatMessage) -> dict:
    return {"id": m.id, "role": m.role, "content": m.content, "created_at": m.created_at.isoformat()}


@router.get("/chat")
async def chat_history(profile_id: int | None = None, limit: int = Query(60, ge=1, le=200),
                       user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    p = await _ctx(session, user, profile_id)
    rows = (await session.execute(select(AiChatMessage).where(AiChatMessage.profile_id == p.id)
                                  .order_by(AiChatMessage.id.desc()).limit(limit))).scalars().all()
    return {"items": [msg_dict(m) for m in reversed(rows)]}


@router.post("/chat")
async def chat_send(body: ChatBody, user: User = Depends(current_user),
                    session: AsyncSession = Depends(get_session)):
    p = await _ctx(session, user, body.profile_id)
    await service.authorize(session, user, "chat")
    today = local_today()
    norm = await service.profile_norm(session, p)
    names = await _section_names(session, await service.client_section_ids(session, p))
    history = list(reversed((await session.execute(select(AiChatMessage).where(
        AiChatMessage.profile_id == p.id).order_by(AiChatMessage.id.desc()).limit(HISTORY_FOR_MODEL))).scalars().all()))
    messages = [{"role": "system", "content": prompts.system(user.lang)
                 + "\nКоротко (до 150 слов), по делу, дружелюбно. Данные клиента:\n"
                 + service.profile_brief(p, norm, names, today)}]
    messages += [{"role": m.role, "content": m.content} for m in history]
    messages.append({"role": "user", "content": body.message})
    reply = (await _ask(session, user, messages, kind="chat", max_tokens=700, temperature=0.6)).strip()
    if not reply:
        await service.refund(session, user)
        raise api_error(502, "ai_provider_error", "ИИ вернул пустой ответ, попробуйте ещё раз")
    u, a = AiChatMessage(profile_id=p.id, role="user", content=body.message), \
        AiChatMessage(profile_id=p.id, role="assistant", content=reply)
    session.add_all([u, a])
    await session.commit()
    return {"user": msg_dict(u), "reply": msg_dict(a), "remaining": max(
        await service.daily_limit(session) - await service.used_today(session, user.id), 0)}


@router.delete("/chat")
async def chat_clear(profile_id: int | None = None, user: User = Depends(current_user),
                     session: AsyncSession = Depends(get_session)):
    p = await _ctx(session, user, profile_id)
    await session.execute(delete(AiChatMessage).where(AiChatMessage.profile_id == p.id))
    await session.commit()
    return {"ok": True}
