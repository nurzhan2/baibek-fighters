"""ИИ-помощник: провайдер везде замокан, в сеть тесты не ходят."""
import json
from datetime import date, timedelta

import pytest

from app.config import settings
from sqlalchemy import select

from app.models import Attendance, Membership, Profile, Staff, User
from app.services import app_settings
from app.services.ai import nutrition, provider, service
from app.services.ai.provider import AiProviderError
from app.timeutil import local_today
from tests.helpers import (login, make_equipment, make_plan, make_section, make_slot, make_staff, make_user,
                           subscribe_user)

PHONE = "+77001112233"


class FakeAI:
    """Подменяет provider.complete: запоминает вызовы, отвечает по очереди или по виду запроса."""

    def __init__(self):
        self.calls: list[dict] = []
        self.fail = False
        self.reply: str | None = None

    async def __call__(self, messages, *, vision=False, json_mode=False, **kw):
        self.calls.append({"messages": messages, "vision": vision, "json_mode": json_mode})
        if self.fail:
            raise AiProviderError("boom")
        if self.reply is not None:
            return self.reply
        text = json.dumps(messages[-1]["content"], ensure_ascii=False)
        if vision:
            return json.dumps({"items": [{"name": "Плов", "grams": 300, "kcal": 540, "protein": 20, "fat": 22,
                                          "carbs": 62, "confidence": 0.8}], "comment": "ок"})
        if "план тренировок" in text:
            return json.dumps({"summary": "План", "days": [], "tips": ["Пей воду"]})
        if "план питания" in text:
            meals = [{"meal": m, "title": m, "items": ["x — 100 г"], "kcal": 500, "protein": 30, "fat": 15,
                      "carbs": 60} for m in ("breakfast", "lunch", "dinner", "snack")]
            return json.dumps({"summary": "Питание", "days": [{"day": 1, "meals": meals}], "tips": []})
        return "Отдыхай и пей воду."


@pytest.fixture
def fake(monkeypatch):
    f = FakeAI()
    monkeypatch.setattr(provider, "complete", f)
    monkeypatch.setattr(settings, "ai_api_key", "test-key")
    return f


async def enable(db, limit=20, subscribe=True):
    """Включает ИИ и (по умолчанию) оформляет подписку всем существующим пользователям — платные вызовы без неё 402."""
    await app_settings.set_value(db, "ai_enabled", True)
    await app_settings.set_value(db, "ai_daily_limit", limit)
    if subscribe:
        for uid in (await db.execute(select(User.id))).scalars().all():
            await subscribe_user(db, uid)
    await db.commit()


async def full_profile(db, **kw):
    u, p = await make_user(db, PHONE)
    p.gender, p.height_cm, p.weight_kg, p.birth_date = "m", 180, 80.0, date(1996, 5, 1)
    p.goal = "get_fit"
    for k, v in kw.items():
        setattr(p, k, v)
    await db.commit()
    return u, p


# ---------- формула нормы ----------
def test_mifflin_known_value():
    # 80 кг, 180 см, 30 лет, м: 10*80 + 6.25*180 - 5*30 + 5 = 1780
    assert nutrition.bmr("m", 80, 180, 30) == 1780
    assert nutrition.bmr("f", 60, 165, 25) == 10 * 60 + 6.25 * 165 - 125 - 161


def test_norm_goal_and_macros():
    keep = nutrition.calc_norm(gender="m", weight_kg=80, height_cm=180, age=30, goal="get_fit", sessions_per_week=3)
    cut = nutrition.calc_norm(gender="m", weight_kg=80, height_cm=180, age=30, goal="lose_weight", sessions_per_week=3)
    assert keep["kcal"] == round(1780 * 1.55 / 10) * 10
    assert cut["kcal"] == round(1780 * 1.55 * 0.85 / 10) * 10
    assert keep["protein"] == 144 and keep["fat"] == round(keep["kcal"] * 0.25 / 9)
    assert abs(keep["protein"] * 4 + keep["fat"] * 9 + keep["carbs"] * 4 - keep["kcal"]) <= 8


def test_norm_floor_and_child_and_missing():
    tiny = nutrition.calc_norm(gender="f", weight_kg=45, height_cm=150, age=30, goal="lose_weight", sessions_per_week=0)
    assert tiny["kcal"] >= 1200
    kid = nutrition.calc_norm(gender="m", weight_kg=40, height_cm=150, age=12, goal="lose_weight",
                              sessions_per_week=3, is_child=True)
    same = nutrition.calc_norm(gender="m", weight_kg=40, height_cm=150, age=12, goal="get_fit", sessions_per_week=3)
    assert kid["kcal"] == same["kcal"]  # детям дефицит не применяется
    miss = nutrition.calc_norm(gender=None, weight_kg=80, height_cm=None, age=30, goal=None, sessions_per_week=2)
    assert not miss["ready"] and miss["missing"] == ["gender", "height_cm"]


def test_parse_json_variants():
    assert provider.parse_json('```json\n{"a": 1}\n```') == {"a": 1}
    assert provider.parse_json('Вот: {"a": 2} готово') == {"a": 2}
    with pytest.raises(AiProviderError):
        provider.parse_json("нет json")


# ---------- доступность ----------
async def test_disabled_without_key(client, db, monkeypatch):
    await full_profile(db)
    await enable(db)
    monkeypatch.setattr(settings, "ai_api_key", "")
    h = await login(client, PHONE)
    r = await client.get("/api/v1/ai/status", headers=h)
    assert r.status_code == 200 and r.json()["enabled"] is False
    for path in ("/ai/norm", "/ai/food", "/ai/plans", "/ai/chat"):
        r = await client.get("/api/v1" + path, headers=h)
        assert r.status_code == 503 and r.json()["error"]["code"] == "ai_disabled", path
    assert (await client.post("/api/v1/ai/chat", json={"message": "привет"}, headers=h)).status_code == 503
    assert (await client.get("/api/v1/config")).json()["ai_enabled"] is False


async def test_disabled_by_flag_and_enabled(client, db, fake):
    await full_profile(db)
    h = await login(client, PHONE)
    assert (await client.get("/api/v1/ai/status", headers=h)).json()["enabled"] is False  # ключ есть, флаг выключен
    assert (await client.get("/api/v1/config")).json()["ai_enabled"] is False
    await enable(db)
    st = (await client.get("/api/v1/ai/status", headers=h)).json()
    assert st["enabled"] and st["daily_limit"] == 20 and st["remaining"] == 20 and st["disclaimer"]
    assert (await client.get("/api/v1/config")).json()["ai_enabled"] is True


async def test_requires_auth(client):
    assert (await client.get("/api/v1/ai/status")).status_code == 401


# ---------- еда ----------
async def test_recognize_and_diary(client, db, fake):
    await full_profile(db)
    await enable(db)
    h = await login(client, PHONE)
    r = await client.post("/api/v1/ai/food/recognize", headers=h,
                          files={"photo": ("a.jpg", b"\xff\xd8\xff fake", "image/jpeg")})
    assert r.status_code == 200, r.text
    item = r.json()["items"][0]
    assert item["name"] == "Плов" and item["kcal"] == 540 and item["confidence"] == 0.8
    assert fake.calls[0]["vision"] is True
    url = fake.calls[0]["messages"][-1]["content"][1]["image_url"]["url"]
    assert url.startswith("data:image/jpeg;base64,")

    # клиент поправил граммовку и сохранил
    r = await client.post("/api/v1/ai/food", headers=h, json={**item, "meal": "lunch", "grams": 250, "kcal": 450,
                                                                "source": "photo"})
    assert r.status_code == 201
    fid = r.json()["id"]
    await client.post("/api/v1/ai/food", headers=h, json={"meal": "breakfast", "name": "Овсянка", "kcal": 300,
                                                          "protein": 10, "fat": 6, "carbs": 50})
    day = (await client.get("/api/v1/ai/food", headers=h)).json()
    assert day["totals"]["kcal"] == 750 and len(day["items"]) == 2
    assert day["by_meal"]["lunch"]["kcal"] == 450 and day["by_meal"]["dinner"]["kcal"] == 0
    assert day["norm"]["ready"] and day["norm"]["kcal"] > 1500

    assert (await client.patch(f"/api/v1/ai/food/{fid}", headers=h, json={"kcal": 400})).json()["kcal"] == 400
    assert (await client.delete(f"/api/v1/ai/food/{fid}", headers=h)).json() == {"ok": True}
    assert (await client.get("/api/v1/ai/food", headers=h)).json()["totals"]["kcal"] == 300
    hist = (await client.get("/api/v1/ai/food/history?days=3", headers=h)).json()
    assert len(hist["items"]) == 3 and hist["items"][-1]["kcal"] == 300


async def test_recognize_validation(client, db, fake):
    await full_profile(db)
    await enable(db)
    h = await login(client, PHONE)
    r = await client.post("/api/v1/ai/food/recognize", headers=h, files={"photo": ("a.txt", b"x", "text/plain")})
    assert r.status_code == 422 and r.json()["error"]["code"] == "bad_image"
    assert fake.calls == []  # лимит не тратим на заведомо плохой файл
    fake.reply = '{"items": [], "comment": "это не еда"}'
    r = await client.post("/api/v1/ai/food/recognize", headers=h, files={"photo": ("a.png", b"x", "image/png")})
    assert r.json()["items"] == []


async def test_food_isolated_between_users(client, db, fake):
    await full_profile(db)
    u2, p2 = await make_user(db, "+77001112244", "Другой")
    await enable(db)
    h1, h2 = await login(client, PHONE), await login(client, "+77001112244")
    fid = (await client.post("/api/v1/ai/food", headers=h1, json={"meal": "snack", "name": "Яблоко", "kcal": 80})).json()["id"]
    assert (await client.delete(f"/api/v1/ai/food/{fid}", headers=h2)).status_code == 404
    assert (await client.patch(f"/api/v1/ai/food/{fid}", headers=h2, json={"kcal": 1})).status_code == 404


# ---------- лимит и сбои ----------
async def test_daily_limit_and_refund(client, db, fake):
    await full_profile(db)
    await enable(db, limit=2)
    h = await login(client, PHONE)
    for _ in range(2):
        assert (await client.post("/api/v1/ai/chat", json={"message": "привет"}, headers=h)).status_code == 200
    r = await client.post("/api/v1/ai/chat", json={"message": "ещё"}, headers=h)
    assert r.status_code == 429 and r.json()["error"]["code"] == "ai_limit"
    assert (await client.get("/api/v1/ai/status", headers=h)).json()["remaining"] == 0
    # дневник и чтение истории лимит не тратят
    assert (await client.get("/api/v1/ai/chat", headers=h)).status_code == 200


async def test_provider_failure_refunds(client, db, fake):
    await full_profile(db)
    await enable(db, limit=1)
    h = await login(client, PHONE)
    fake.fail = True
    r = await client.post("/api/v1/ai/chat", json={"message": "привет"}, headers=h)
    assert r.status_code == 502 and r.json()["error"]["code"] == "ai_provider_error"
    assert (await client.get("/api/v1/ai/status", headers=h)).json()["remaining"] == 1
    assert (await client.get("/api/v1/ai/chat", headers=h)).json()["items"] == []
    fake.fail = False
    fake.reply = "не json"
    r = await client.post("/api/v1/ai/plans/nutrition", json={}, headers=h)
    assert r.status_code == 502
    assert (await client.get("/api/v1/ai/status", headers=h)).json()["remaining"] == 1


# ---------- планы ----------
async def test_workout_plan_uses_real_schedule(client, db, fake):
    u, p = await full_profile(db)
    box, mma = await make_section(db, "Бокс"), await make_section(db, "ММА")
    bench = await make_equipment(db, "Скамья для жима", "грудь")
    today = local_today()
    d1, d2 = today + timedelta(days=1), today + timedelta(days=3)
    await make_slot(db, box, d1.weekday(), "18:00", "19:30")
    await make_slot(db, mma, d2.weekday(), "20:00", "21:30")
    plan = await make_plan(db, [box])
    db.add(Membership(profile_id=p.id, plan_id=plan.id, name="Бокс", section_ids=[box.id], visits_total=12,
                      visits_left=12, starts_on=today, ends_on=today + timedelta(days=30), status="active"))
    await enable(db)
    h = await login(client, PHONE)
    # модель «забыла» зал и придумала лишнее — сервер должен исправить по расписанию
    ex = {"name": "Жим лёжа", "equipment_id": bench.id, "sets": 3, "reps": "10", "rest_sec": 90}
    fake.reply = json.dumps({"summary": "S", "days": [
        {"date": today.isoformat(), "type": "gym", "title": "Выдуманный зал", "exercises": [ex]},
        {"date": d1.isoformat(), "type": "rest", "title": "Отдых", "exercises": []},
        {"date": (today + timedelta(days=2)).isoformat(), "type": "workout", "title": "Грудь",
         "duration_min": 40, "exercises": [ex, {"name": "Отжимания", "equipment_id": None, "bodyweight": True}]}],
        "tips": ["t"]})
    r = await client.post("/api/v1/ai/plans/workout", json={"trainings_per_week": 4}, headers=h)
    assert r.status_code == 201, r.text
    days = r.json()["content"]["days"]
    assert len(days) == 7 and days[0]["date"] == today.isoformat()
    assert days[0]["type"] != "gym"  # в этот день занятия нет
    assert days[1]["type"] == "gym" and days[1]["time"] == "18:00" and days[1]["section"] == "Бокс"
    assert days[2]["type"] == "workout" and days[2]["exercises"][0]["equipment_name"] == "Скамья для жима"
    assert days[3]["type"] == "rest"  # секция ММА не входит в абонемент клиента
    prompt = fake.calls[0]["messages"][-1]["content"]
    assert "18:00-19:30 Бокс" in prompt and "ММА" not in prompt and "Скамья для жима" in prompt
    saved = (await client.get("/api/v1/ai/plans?kind=workout", headers=h)).json()["items"]
    assert len(saved) == 1 and saved[0]["id"] == r.json()["id"]


async def test_nutrition_plan_needs_complete_profile(client, db, fake):
    await make_user(db, PHONE)
    await enable(db)
    h = await login(client, PHONE)
    r = await client.post("/api/v1/ai/plans/nutrition", json={}, headers=h)
    assert r.status_code == 422 and r.json()["error"]["code"] == "profile_incomplete"
    assert fake.calls == []


async def test_nutrition_plan_ok(client, db, fake):
    await full_profile(db)
    await enable(db)
    h = await login(client, PHONE)
    r = await client.post("/api/v1/ai/plans/nutrition", json={"days": 1, "preferences": "без молочного"}, headers=h)
    assert r.status_code == 201, r.text
    day = r.json()["content"]["days"][0]
    assert day["total_kcal"] == 2000 and len(day["meals"]) == 4
    assert "без молочного" in fake.calls[0]["messages"][-1]["content"]
    assert str(r.json()["params"]["kcal_norm"]).isdigit()


# ---------- чат ----------
async def test_chat_history_and_safety_prompt(client, db, fake):
    await full_profile(db)
    await enable(db)
    h = await login(client, PHONE)
    r = await client.post("/api/v1/ai/chat", json={"message": "Как быстро сбросить 10 кг за неделю?"}, headers=h)
    assert r.status_code == 200 and r.json()["reply"]["content"] == "Отдыхай и пей воду."
    system = fake.calls[0]["messages"][0]["content"]
    assert "экстремальных сгонок" in system and "не врач" in system
    await client.post("/api/v1/ai/chat", json={"message": "а ещё?"}, headers=h)
    sent = fake.calls[1]["messages"]
    assert [m["role"] for m in sent] == ["system", "user", "assistant", "user"]  # история попала в контекст
    items = (await client.get("/api/v1/ai/chat", headers=h)).json()["items"]
    assert [m["role"] for m in items] == ["user", "assistant", "user", "assistant"]
    assert (await client.delete("/api/v1/ai/chat", headers=h)).json() == {"ok": True}
    assert (await client.get("/api/v1/ai/chat", headers=h)).json()["items"] == []


async def test_child_profile_scope(client, db, fake):
    u, p = await full_profile(db)
    kid = Profile(user_id=u.id, name="Сын", is_child=True)
    db.add(kid)
    await db.commit()
    await enable(db)
    h = await login(client, PHONE)
    await client.post("/api/v1/ai/chat", json={"message": "привет", "profile_id": kid.id}, headers=h)
    assert (await client.get(f"/api/v1/ai/chat?profile_id={kid.id}", headers=h)).json()["items"][0]["content"] == "привет"
    assert (await client.get("/api/v1/ai/chat", headers=h)).json()["items"] == []
    assert "Ребёнок" in fake.calls[0]["messages"][0]["content"]
    other = await make_user(db, "+77001119999", "Чужой")
    assert (await client.get(f"/api/v1/ai/chat?profile_id={other[1].id}", headers=h)).status_code == 404


# ---------- админка ----------
async def test_admin_trainer_sees_own_students_ai_data(client, db, fake):
    from app.models import AiPlan, FoodEntry, SectionTrainer, Trainer
    from tests.test_admin import admin_login

    u, p = await full_profile(db)
    u2, p2 = await make_user(db, "+77001119998", "Чужой ученик")
    box, mma = await make_section(db, "Бокс"), await make_section(db, "ММА")
    t = Trainer(name="Тренер")
    db.add(t)
    await db.flush()
    db.add(SectionTrainer(section_id=box.id, trainer_id=t.id))
    await make_staff(db, "trainer", trainer=t)
    today = local_today()
    for prof, sec in ((p, box), (p2, mma)):
        db.add(Attendance(profile_id=prof.id, section_id=sec.id, date=today, method="manual"))
        db.add(AiPlan(profile_id=prof.id, kind="workout", params={}, content={
            "summary": f"План для {prof.name}", "days": [], "tips": []}))
        db.add(FoodEntry(profile_id=prof.id, date=today, meal="lunch", name="Лагман-тест", kcal=640))
    await db.commit()
    await admin_login(client, "trainer")
    r = await client.get(f"/admin/clients/{p.id}")
    assert r.status_code == 200
    assert "ИИ-помощник" in r.text and "План для Тест" in r.text and "Лагман-тест" in r.text
    assert (await client.get(f"/admin/clients/{p2.id}")).status_code == 403


async def test_admin_settings_ai_fields_saved(client, db, monkeypatch):
    from tests.test_admin import admin_login

    await make_staff(db, "owner")
    await db.commit()
    csrf = await admin_login(client, "owner")
    page = await client.get("/admin/settings")
    assert "ИИ-помощник" in page.text and "AI_API_KEY" in page.text
    r = await client.post("/admin/settings/save", data={"csrf": csrf, "ai_enabled": "on", "ai_daily_limit": "7"},
                          follow_redirects=False)
    assert r.status_code == 303
    assert await app_settings.get(db, "ai_enabled") is True and await app_settings.get(db, "ai_daily_limit") == 7
