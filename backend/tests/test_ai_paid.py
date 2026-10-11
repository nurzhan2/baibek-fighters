"""Платный ИИ: доступ по подписке, пробный лимит, планы только из тренажёров зала, прогрессия, расходы, ретраи."""
import json
from datetime import timedelta

import httpx
import pytest
from sqlalchemy import select

from app.config import settings
from app.models import AiCostLog, AiPlan, Membership, User
from app.services import app_settings
from app.services.ai import cost, provider, workout
from app.timeutil import local_today
from tests.helpers import login, make_equipment, make_plan, make_section, make_slot, make_staff, make_user
from tests.test_ai import PHONE, FakeAI, enable, fake, full_profile  # noqa: F401  (fixture fake)

JPG = {"photo": ("a.jpg", b"\xff\xd8\xff fake", "image/jpeg")}


async def recognize(client, h):
    return await client.post("/api/v1/ai/food/recognize", headers=h, files=JPG)


# ---------- доступ и пробный лимит ----------
async def test_paid_actions_need_subscription(client, db, fake):
    await full_profile(db)
    await enable(db, subscribe=False)
    h = await login(client, PHONE)
    await make_equipment(db, "Скамья", "грудь")
    for method, path, body in (("post", "/ai/chat", {"message": "привет"}), ("post", "/ai/plans/nutrition", {}),
                               ("post", "/ai/plans/workout", {})):
        r = await getattr(client, method)("/api/v1" + path, json=body, headers=h)
        assert r.status_code == 402 and r.json()["error"]["code"] == "ai_subscription_required", path
    assert fake.calls == []  # до модели (и до расходов) дело не дошло
    # просмотр бесплатный: дневник, история, планы
    for path in ("/ai/food", "/ai/chat", "/ai/plans", "/ai/norm", "/ai/status"):
        assert (await client.get("/api/v1" + path, headers=h)).status_code == 200, path


async def test_free_food_photos_then_paywall(client, db, fake):
    await full_profile(db)
    await enable(db, subscribe=False)
    h = await login(client, PHONE)
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["access"] is False and st["free"] == {"food_photos_total": 3, "food_photos_left": 3}
    for left in (2, 1, 0):
        assert (await recognize(client, h)).status_code == 200
        assert (await client.get("/api/v1/ai/status", headers=h)).json()["free"]["food_photos_left"] == left
    r = await recognize(client, h)
    assert r.status_code == 402 and r.json()["error"]["code"] == "ai_subscription_required"
    assert len(fake.calls) == 3


async def test_free_limit_is_configurable_and_refunded_on_failure(client, db, fake):
    await full_profile(db)
    await enable(db, subscribe=False)
    await app_settings.set_value(db, "ai_free_food_photos", 1)
    await db.commit()
    h = await login(client, PHONE)
    fake.fail = True
    assert (await recognize(client, h)).status_code == 502
    assert (await client.get("/api/v1/ai/status", headers=h)).json()["free"]["food_photos_left"] == 1  # сбой не тратит пробный
    fake.fail = False
    assert (await recognize(client, h)).status_code == 200
    assert (await recognize(client, h)).status_code == 402
    # с подпиской фото доступны сверх пробного лимита
    from tests.helpers import subscribe_user
    u = (await db.execute(select(User))).scalars().one()
    await subscribe_user(db, u.id)
    assert (await recognize(client, h)).status_code == 200


async def test_expired_subscription_loses_access(client, db, fake):
    from tests.helpers import subscribe_user
    u, _ = await full_profile(db)
    await enable(db, subscribe=False)
    await subscribe_user(db, u.id, days=-1)  # статус active, но срок вышел — доступа нет
    h = await login(client, PHONE)
    r = await client.post("/api/v1/ai/chat", json={"message": "привет"}, headers=h)
    assert r.status_code == 402
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["access"] is False and st["subscription"]["status"] == "expired"


async def test_status_products_and_legal(client, db, fake):
    await full_profile(db)
    await enable(db, subscribe=False)
    h = await login(client, PHONE)
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["subscription"] == {"active": False, "status": "none", "product_id": None, "platform": None,
                                  "expires_at": None, "auto_renew": False}
    assert st["products"] == [{"id": "ai_monthly", "period": "month", "price": 2490},
                              {"id": "ai_yearly", "period": "year", "price": 19900, "save_percent": 33}]
    assert st["legal"]["terms_url"].endswith("/legal/offer") and st["legal"]["privacy_url"].endswith("/legal/privacy")
    for path, title in (("/legal/offer", "Публичная оферта"), ("/legal/privacy", "Политика конфиденциальности")):
        r = await client.get(path)
        assert r.status_code == 200 and title in r.text
    assert "Подписка ИИ-помощника" in (await client.get("/legal/offer")).text


# ---------- планы тренировок: только тренажёры зала ----------
def ex(name, eid, **kw):
    return {"name": name, "equipment_id": eid, "sets": 3, "reps": "10-12", "rest_sec": 90, **kw}


async def setup_gym(db):
    return (await make_equipment(db, "Скамья для жима", "грудь"), await make_equipment(db, "Хаммер", "грудь"),
            await make_equipment(db, "Гребной тренажёр", "кардио"), await make_equipment(db, "Старый станок", "спина",
                                                                                          active=False))


def week(start, days):
    return {"summary": "S", "tips": ["t"], "days": [
        {"date": (start + timedelta(days=i)).isoformat(), **days.get(i, {"type": "rest", "exercises": []})}
        for i in range(7)]}


async def test_workout_plan_uses_only_gym_equipment(client, db, fake):
    bench, hammer, rower, retired = await setup_gym(db)
    await full_profile(db)
    await enable(db)
    h = await login(client, PHONE)
    today = local_today()
    fake.reply = json.dumps(week(today, {
        0: {"type": "workout", "title": "Грудь", "exercises": [
            ex("Жим лёжа", bench.id, alternatives=[hammer.id, 9999]),       # выдуманный тренажёр в замене
            ex("Жим в смите", 777),                                          # тренажёра нет в зале → выкинуть
            ex("Жим на списанном", retired.id),                              # снят с учёта → выкинуть
            ex("Выдуманное", None),                                          # без тренажёра и без bodyweight → выкинуть
            ex("Отжимания", None, bodyweight=True),
            "Приседания 3×10"]},                                             # строка вместо объекта → выкинуть
        2: {"type": "workout", "title": "Кардио", "exercises": [ex("Гребля", rower.id, reps="10 мин")]}}))
    r = await client.post("/api/v1/ai/plans/workout", json={"trainings_per_week": 3, "limitations": "болит колено"},
                          headers=h)
    assert r.status_code == 201, r.text
    plan = r.json()
    gym_ids = {bench.id, hammer.id, rower.id}
    seen = 0
    for d in plan["content"]["days"]:
        for e in d["exercises"]:
            seen += 1
            assert e["equipment_id"] is None or e["equipment_id"] in gym_ids
            assert all(a["equipment_id"] in gym_ids for a in e["alternatives"])
    d0 = plan["content"]["days"][0]
    assert [e["name"] for e in d0["exercises"]] == ["Жим лёжа", "Отжимания"] and seen == 3
    assert d0["exercises"][0]["equipment_name"] == "Скамья для жима"
    assert [a["equipment_id"] for a in d0["exercises"][0]["alternatives"]] == [hammer.id]  # замена той же группы мышц
    assert d0["exercises"][1]["equipment_id"] is None and d0["exercises"][1]["alternatives"] == []
    assert plan["content"]["version"] == 2 and plan["week"] == 1 and plan["done_percent"] == 0
    assert plan["trainer_edited"] is False and plan["progress"] == {}
    prompt = fake.calls[0]["messages"][-1]["content"]
    assert "Скамья для жима" in prompt and "Хаммер" in prompt and "Старый станок" not in prompt  # снятый не в списке
    assert "болит колено" in prompt and "Только" in prompt or "ТОЛЬКО" in prompt
    # модель умнее для планов, чем для еды
    assert provider.model_for("plan") == settings.ai_plan_model and provider.model_for("food") == settings.ai_vision_model


async def test_workout_plan_without_equipment_and_garbage(client, db, fake):
    await full_profile(db)
    await enable(db)
    h = await login(client, PHONE)
    r = await client.post("/api/v1/ai/plans/workout", json={}, headers=h)
    assert r.status_code == 422 and r.json()["error"]["code"] == "no_equipment" and fake.calls == []
    bench = await make_equipment(db, "Скамья", "грудь")
    # всё, что вернула модель, — вне списка зала: плана нет, лимит возвращён
    fake.reply = json.dumps(week(local_today(), {0: {"type": "workout", "exercises": [ex("Жим", 12345)]}}))
    r = await client.post("/api/v1/ai/plans/workout", json={}, headers=h)
    assert r.status_code == 502 and r.json()["error"]["code"] == "ai_provider_error"
    assert (await client.get("/api/v1/ai/status", headers=h)).json()["remaining"] == 20
    assert (await db.execute(select(AiPlan))).scalars().all() == []
    assert bench.id


async def test_workout_frequency_rest_day_and_schedule(client, db, fake):
    bench, hammer, rower, _ = await setup_gym(db)
    u, p = await full_profile(db)
    box = await make_section(db, "Бокс")
    today = local_today()
    gym_day = today + timedelta(days=2)
    await make_slot(db, box, gym_day.weekday(), "18:00", "19:30")
    plan = await make_plan(db, [box])
    db.add(Membership(profile_id=p.id, plan_id=plan.id, name="Бокс", section_ids=[box.id], visits_total=12,
                      visits_left=12, starts_on=today, ends_on=today + timedelta(days=30), status="active"))
    await enable(db)
    h = await login(client, PHONE)
    every = {i: {"type": "workout", "title": f"Д{i}", "exercises": [ex("Жим", bench.id)]} for i in range(7)}
    fake.reply = json.dumps(week(today, every))
    r = await client.post("/api/v1/ai/plans/workout", json={"trainings_per_week": 3}, headers=h)
    days = r.json()["content"]["days"]
    types = [d["type"] for d in days]
    assert days[2]["type"] == "gym" and days[2]["section"] == "Бокс" and days[2]["time"] == "18:00"
    assert types.count("gym") + types.count("workout") == 3  # желаемая частота в сумме с занятием по расписанию
    assert "rest" in types


async def test_weekly_plan_limit(client, db, fake):
    bench, *_ = await setup_gym(db)
    await full_profile(db)
    await enable(db)
    await app_settings.set_value(db, "ai_plans_per_week", 2)
    await db.commit()
    h = await login(client, PHONE)
    fake.reply = json.dumps(week(local_today(), {0: {"type": "workout", "exercises": [ex("Жим", bench.id)]}}))
    for _ in range(2):
        assert (await client.post("/api/v1/ai/plans/workout", json={}, headers=h)).status_code == 201
    r = await client.post("/api/v1/ai/plans/workout", json={}, headers=h)
    assert r.status_code == 429 and r.json()["error"]["code"] == "ai_plan_limit"
    # питание считается отдельно
    assert (await client.post("/api/v1/ai/plans/nutrition", json={}, headers=h)).status_code == 201


async def test_progress_marks_and_next_week(client, db, fake):
    bench, hammer, *_ = await setup_gym(db)
    await full_profile(db)
    await enable(db)
    h = await login(client, PHONE)
    today = local_today()
    fake.reply = json.dumps(week(today, {1: {"type": "workout", "title": "Грудь", "exercises": [
        ex("Жим", bench.id), ex("Разводка", hammer.id)]}}))
    plan = (await client.post("/api/v1/ai/plans/workout", json={"trainings_per_week": 3}, headers=h)).json()
    day = plan["content"]["days"][1]["date"]
    url = f"/api/v1/ai/plans/{plan['id']}/progress"
    r = await client.put(url, json={"date": day, "exercise": 0, "done": True}, headers=h)
    assert r.status_code == 200 and r.json()["progress"] == {day: [0]} and r.json()["done_percent"] == 50
    r = await client.put(url, json={"date": day, "exercise": 1, "done": True}, headers=h)
    assert r.json()["done_percent"] == 100
    r = await client.put(url, json={"date": day, "exercise": 0, "done": False}, headers=h)
    assert r.json()["progress"] == {day: [1]} and r.json()["done_percent"] == 50
    for bad in ({"date": day, "exercise": 5, "done": True}, {"date": today.isoformat(), "exercise": 0, "done": True}):
        assert (await client.put(url, json=bad, headers=h)).status_code == 422
    # отметка не требует подписки и недоступна чужому
    await make_user(db, "+77001112299", "Чужой")
    other = await login(client, "+77001112299")
    assert (await client.put(url, json={"date": day, "exercise": 0, "done": True}, headers=other)).status_code == 404

    # прогрессия: следующая неделя видит процент выполнения и прошлые упражнения
    fake.reply = json.dumps(week(today + timedelta(days=7), {1: {"type": "workout", "title": "Грудь+", "exercises": [
        ex("Жим", bench.id, sets=4)]}}))
    r = await client.post(f"/api/v1/ai/plans/workout/{plan['id']}/next", json={}, headers=h)
    assert r.status_code == 201, r.text
    nxt = r.json()
    assert nxt["week"] == 2 and nxt["content"]["week"] == 2 and nxt["progress"] == {}
    assert nxt["content"]["days"][0]["date"] == (today + timedelta(days=7)).isoformat()
    assert nxt["params"]["prev_done_percent"] == 50 and nxt["params"]["prev_plan_id"] == plan["id"]
    prompt = fake.calls[-1]["messages"][-1]["content"]
    assert "ПРОГРЕССИЯ" in prompt and "50 %" in prompt and "Разводка: 3 × 10-12" in prompt and "✓" in prompt
    assert (await client.post("/api/v1/ai/plans/workout/9999/next", json={}, headers=h)).status_code == 404
    assert (await client.get("/api/v1/ai/plans?kind=workout&limit=1", headers=h)).json()["items"][0]["id"] == nxt["id"]


async def test_next_week_requires_subscription(client, db, fake):
    from tests.helpers import subscribe_user
    bench, *_ = await setup_gym(db)
    u, p = await full_profile(db)
    await enable(db)
    h = await login(client, PHONE)
    fake.reply = json.dumps(week(local_today(), {0: {"type": "workout", "exercises": [ex("Жим", bench.id)]}}))
    plan = (await client.post("/api/v1/ai/plans/workout", json={}, headers=h)).json()
    await db.execute(__import__("sqlalchemy").delete(__import__("app.models", fromlist=["AiSubscription"]).AiSubscription))
    await db.commit()
    r = await client.post(f"/api/v1/ai/plans/workout/{plan['id']}/next", json={}, headers=h)
    assert r.status_code == 402
    # отметки выполнения и просмотр по-прежнему доступны
    day = plan["content"]["days"][0]["date"]
    assert (await client.put(f"/api/v1/ai/plans/{plan['id']}/progress", headers=h,
                             json={"date": day, "exercise": 0, "done": True})).status_code == 200
    assert subscribe_user


async def test_legacy_plan_is_upgraded(client, db, fake):
    u, p = await full_profile(db)
    await enable(db)
    db.add(AiPlan(profile_id=p.id, kind="workout", params={}, content={
        "summary": "Старый", "tips": [], "days": [
            {"date": "2026-10-05", "weekday": 0, "type": "home", "title": "ОФП", "exercises": ["Отжимания 3×15"]},
            {"date": "2026-10-06", "weekday": 1, "type": "rest", "title": "Отдых", "exercises": []}]}))
    await db.commit()
    h = await login(client, PHONE)
    pl = (await client.get("/api/v1/ai/plans?kind=workout", headers=h)).json()["items"][0]
    d0 = pl["content"]["days"][0]
    assert d0["type"] == "workout" and d0["exercises"][0] == {
        "name": "Отжимания 3×15", "equipment_id": None, "equipment_name": "", "sets": None, "reps": "",
        "rest_sec": None, "note": "", "alternatives": []}
    assert pl["week"] == 1 and pl["done_percent"] == 0


# ---------- расходы ИИ ----------
async def test_cost_logged_per_call_with_provider_usage(client, db, monkeypatch):
    await full_profile(db)
    await enable(db)
    monkeypatch.setattr(settings, "ai_api_key", "k")

    async def fake_complete(messages, *, tier=None, **kw):
        provider.LAST_USAGE.set(provider.Usage(provider.model_for(tier or "chat"), 1000, 500))
        return "ок"
    monkeypatch.setattr(provider, "complete", fake_complete)
    h = await login(client, PHONE)
    assert (await client.post("/api/v1/ai/chat", json={"message": "привет"}, headers=h)).status_code == 200
    row = (await db.execute(select(AiCostLog))).scalars().one()
    assert row.kind == "chat" and row.model == settings.ai_model and row.ok and not row.free
    assert (row.prompt_tokens, row.completion_tokens) == (1000, 500)
    assert row.cost_micro_usd == cost.cost_micro_usd(settings.ai_model, 1000, 500) > 0


async def test_cost_logged_with_estimate_free_flag_and_failures(client, db, fake):
    await full_profile(db)
    await enable(db, subscribe=False)
    h = await login(client, PHONE)
    assert (await recognize(client, h)).status_code == 200  # пробный анализ
    fake.fail = True
    assert (await recognize(client, h)).status_code == 502
    rows = (await db.execute(select(AiCostLog).order_by(AiCostLog.id))).scalars().all()
    assert [(r.kind, r.ok, r.free) for r in rows] == [("food", True, True), ("food", False, True)]
    assert rows[0].prompt_tokens > 0 and rows[0].cost_micro_usd > 0  # провайдер usage не прислал — оценка по тексту
    assert rows[1].cost_micro_usd == 0  # сбой стоит 0


def test_cost_math():
    assert cost.cost_micro_usd("gpt-4o-mini", 1_000_000, 1_000_000) == 750_000  # 0.15 + 0.60 USD
    assert cost.cost_micro_usd("gpt-4o-2024-08-06", 1000, 1000) == 12_500        # 2.5 + 10 за млн → 0.0125 USD
    assert cost.cost_micro_usd("unknown-model", 1_000_000, 0) == round(settings.ai_price_in_per_m * 1_000_000)
    assert cost.micro_usd_to_kzt(1_000_000, 500) == 500


# ---------- провайдер: ретраи и таймауты ----------
async def test_provider_retries_on_5xx_then_succeeds(monkeypatch):
    calls = []

    def handler(request: httpx.Request) -> httpx.Response:
        calls.append(json.loads(request.content)["model"])
        if len(calls) < 3:
            return httpx.Response(503 if len(calls) == 1 else 429, json={})
        return httpx.Response(200, json={"choices": [{"message": {"content": "готово"}}],
                                         "usage": {"prompt_tokens": 10, "completion_tokens": 5}})
    monkeypatch.setattr(provider, "_transport", httpx.MockTransport(handler))
    monkeypatch.setattr(settings, "ai_retry_backoff_sec", 0)
    monkeypatch.setattr(settings, "ai_api_key", "k")
    assert await provider.complete([{"role": "user", "content": "x"}], tier="plan") == "готово"
    assert calls == [settings.ai_plan_model] * 3
    u = provider.take_usage()
    assert (u.prompt_tokens, u.completion_tokens, u.model) == (10, 5, settings.ai_plan_model)
    assert provider.take_usage() is None


async def test_provider_gives_up_and_does_not_retry_4xx(monkeypatch):
    n = {"c": 0}

    def always(request):
        n["c"] += 1
        return httpx.Response(500, json={})
    monkeypatch.setattr(provider, "_transport", httpx.MockTransport(always))
    monkeypatch.setattr(settings, "ai_retry_backoff_sec", 0)
    monkeypatch.setattr(settings, "ai_retries", 2)
    with pytest.raises(provider.AiProviderError):
        await provider.complete([{"role": "user", "content": "x"}])
    assert n["c"] == 3

    n["c"] = 0

    def bad_request(request):
        n["c"] += 1
        return httpx.Response(400, json={})
    monkeypatch.setattr(provider, "_transport", httpx.MockTransport(bad_request))
    with pytest.raises(provider.AiProviderError):
        await provider.complete([{"role": "user", "content": "x"}])
    assert n["c"] == 1

    def timeout(request):
        n["c"] += 1
        raise httpx.ConnectTimeout("slow")
    n["c"] = 0
    monkeypatch.setattr(provider, "_transport", httpx.MockTransport(timeout))
    with pytest.raises(provider.AiProviderError):
        await provider.complete([{"role": "user", "content": "x"}])
    assert n["c"] == 3


# ---------- админка: тренер правит план ----------
async def test_trainer_edits_clients_plan(client, db, fake):
    from app.models import Attendance, SectionTrainer, Trainer
    from tests.test_admin import admin_login

    bench, hammer, rower, _ = await setup_gym(db)
    u, p = await full_profile(db)
    box, mma = await make_section(db, "Бокс"), await make_section(db, "ММА")
    t = Trainer(name="Тренер")
    db.add(t)
    await db.flush()
    db.add(SectionTrainer(section_id=box.id, trainer_id=t.id))
    st = await make_staff(db, "trainer", trainer=t)
    u2, p2 = await make_user(db, "+77001119998", "Чужой ученик")
    today = local_today()
    db.add(Attendance(profile_id=p.id, section_id=box.id, date=today, method="manual"))
    db.add(Attendance(profile_id=p2.id, section_id=mma.id, date=today, method="manual"))
    day = {"date": today.isoformat(), "weekday": today.weekday(), "type": "workout", "title": "Грудь", "time": None,
           "end": None, "section": None, "trainer": None, "duration_min": 60, "exercises": [
               {**ex("Жим", bench.id), "equipment_name": "Скамья для жима", "note": "", "alternatives": []},
               {**ex("Разводка", hammer.id), "equipment_name": "Хаммер", "note": "", "alternatives": []}]}
    plans = {}
    for prof in (p, p2):
        pl = AiPlan(profile_id=prof.id, kind="workout", params={}, progress={today.isoformat(): [1]},
                    content={"version": 2, "week": 1, "summary": "S", "tips": [], "days": [day]})
        db.add(pl)
        plans[prof.id] = pl
    await db.commit()
    c = await admin_login(client, st.login)
    r = await client.get(f"/admin/clients/{p.id}/ai-plan")
    assert r.status_code == 200 and "Скамья для жима" in r.text and "Жим" in r.text
    assert (await client.get(f"/admin/clients/{p2.id}/ai-plan")).status_code == 403  # чужая секция
    form = {"csrf": c, "ex_0_0_name": "Жим узким хватом", "ex_0_0_eq": str(bench.id), "ex_0_0_sets": "4",
            "ex_0_0_reps": "8", "ex_0_0_rest": "120", "ex_0_0_note": "без отбива",
            "ex_0_1_name": "Разводка", "ex_0_1_eq": str(hammer.id), "ex_0_1_del": "on",   # убрали
            "ex_0_2_name": "Тяга выдуманная", "ex_0_2_eq": "9999",                           # нет такого тренажёра
            "ex_0_3_name": "Планка", "ex_0_3_eq": "", "ex_0_3_reps": "40 сек"}
    r = await client.post(f"/admin/clients/{p.id}/ai-plan", data=form)
    assert r.status_code in (200, 303), r.text
    await db.refresh(plans[p.id])
    saved = plans[p.id]
    names = [e["name"] for e in saved.content["days"][0]["exercises"]]
    assert names == ["Жим узким хватом", "Планка"]
    e0 = saved.content["days"][0]["exercises"][0]
    assert (e0["sets"], e0["reps"], e0["rest_sec"], e0["equipment_name"]) == (4, "8", 120, "Скамья для жима")
    assert saved.edited_by == st.id and saved.edited_at is not None
    assert saved.progress == {}  # выполненным было удалённое упражнение
    # клиент видит пометку
    await enable(db)
    h = await login(client, PHONE)
    plan = (await client.get("/api/v1/ai/plans?kind=workout", headers=h)).json()["items"][0]
    assert plan["trainer_edited"] is True and plan["trainer_edited_at"]
    # чужого ученика тренер править не может
    r = await client.post(f"/admin/clients/{p2.id}/ai-plan", data={"csrf": c})
    assert r.status_code == 403
    assert workout.validate_edit([{"name": "x", "equipment_id": 9999}], []) == []


# ---------- аналитика: доход подписки vs расход ИИ ----------
async def test_analytics_ai_income_vs_cost(client, db):
    from datetime import datetime, timezone
    from app.models import AiSubscription, Payment
    from app.services import analytics as an
    from tests.test_admin import admin_login

    u, _ = await make_user(db, PHONE)
    await make_staff(db, "owner")
    now = datetime.now(timezone.utc)
    db.add_all([
        Payment(user_id=u.id, amount=2490, method="google_iap", status="paid", paid_at=now, external_id="google:1"),
        Payment(user_id=u.id, amount=19900, method="apple_iap", status="paid", paid_at=now, external_id="apple:1"),
        Payment(user_id=u.id, amount=2490, method="google_iap", status="refunded", paid_at=now, external_id="google:2"),
        AiSubscription(user_id=u.id, platform="google", store_ref="t", product_id="ai_monthly", status="active",
                       expires_at=now + timedelta(days=5)),
        # 1 000 000 токенов входа gpt-4o-mini = 0.15 USD = 75 ₸ при курсе 500
        AiCostLog(user_id=u.id, kind="chat", model="gpt-4o-mini", prompt_tokens=1_000_000, completion_tokens=0,
                  cost_micro_usd=150_000),
        AiCostLog(user_id=u.id, kind="food", model="gpt-4o-mini", prompt_tokens=0, completion_tokens=1_000_000,
                  cost_micro_usd=600_000, free=True),
        AiCostLog(user_id=u.id, kind="chat", ok=False)])
    await db.commit()
    d = await an.money(db, await an.make_filters(db, "month"))
    assert d["ai"] == 22390  # возврат не в доходе
    e = d["ai_econ"]
    assert e["revenue"] == 22390 and e["net"] == round(22390 * 0.85)
    assert e["cost"] == 375 and e["calls"] == 3 and e["cost_per_call"] == 125  # (75 + 300) ₸ / 3 запроса
    assert e["margin"] == e["net"] - 375 and e["active"] == 1 and e["new"] == 1
    assert e["free_calls"] == 1 and e["free_cost"] == 300
    rows = {r[0]: r for r in d["tables"][5].rows}
    assert rows["Чат-тренер"][1:3] == [2, 1] and rows["Фото еды"][4] == 300
    # страница и выгрузка открываются у владельца
    await admin_login(client, "owner")
    page = await client.get("/admin/analytics/money")
    assert page.status_code == 200 and "Расход на ИИ" in page.text and "Маржа ИИ" in page.text
    assert (await client.get("/admin/analytics/money/export?table=ai_costs")).status_code == 200
