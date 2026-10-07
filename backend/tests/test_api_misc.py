from datetime import timedelta

from app.models import Attendance, News, Trainer
from app.services.attendance import check_in
from app.timeutil import local_today
from tests.helpers import login, make_plan, make_section, make_slot, make_user


async def test_onboarding_children_and_qr_ownership(client, db):
    h = await login(client)
    r = await client.post("/api/v1/me/onboarding", headers=h, json={
        "name": "Ерлан", "birth_date": "1995-05-01", "gender": "m", "height_cm": 180, "weight_kg": 82.5,
        "experience": "newbie", "goal": "get_fit"})
    assert r.status_code == 200 and r.json()["user"]["onboarded"] and r.json()["profile"]["name"] == "Ерлан"
    # онбординг можно пропустить
    h2 = await login(client, "+77000000055")
    assert (await client.post("/api/v1/me/onboarding", headers=h2, json={})).json()["user"]["onboarded"]

    child = (await client.post("/api/v1/profiles", headers=h, json={
        "name": "Алихан", "birth_date": "2016-03-01"})).json()
    assert child["is_child"]
    me = (await client.get("/api/v1/me", headers=h)).json()
    assert len(me["profiles"]) == 2
    qr_child = (await client.get(f"/api/v1/me/qr?profile_id={child['id']}", headers=h)).json()
    qr_self = (await client.get("/api/v1/me/qr", headers=h)).json()
    assert qr_child["token"] != qr_self["token"] and qr_child["profile_id"] == child["id"]
    # чужой профиль недоступен
    assert (await client.get(f"/api/v1/me/qr?profile_id={child['id']}", headers=h2)).status_code == 404
    assert (await client.delete(f"/api/v1/profiles/{child['id']}", headers=h)).status_code == 200
    assert len((await client.get("/api/v1/me", headers=h)).json()["profiles"]) == 1


async def test_home_schedule_sections_trainers_news_config(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    t = Trainer(name="Сериков")
    db.add(t)
    await db.flush()
    await make_slot(db, box, (local_today() + timedelta(days=1)).weekday(), "12:00", "13:00", trainer=t)
    db.add(News(title="Турнир", body="Приходите"))
    await db.commit()
    h = await login(client)
    await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)

    home = (await client.get("/api/v1/home", headers=h)).json()
    assert home["membership"]["name"] == plan.name and len(home["week"]) == 7
    assert home["next_class"]["section"]["name"] == "Бокс" and home["next_class"]["minutes_until"] > 0
    assert home["news"][0]["title"] == "Турнир" and home["level"]["code"] == "white"

    secs = (await client.get("/api/v1/sections", headers=h)).json()["items"]
    assert secs[0]["name"] == "Бокс"
    sched = (await client.get(f"/api/v1/schedule?from={local_today()}&to={local_today() + timedelta(days=7)}"
                              f"&trainer_id={t.id}", headers=h)).json()["items"]
    assert sched and sched[0]["trainer"]["name"] == "Сериков"
    assert (await client.get("/api/v1/trainers", headers=h)).json()["items"][0]["name"] == "Сериков"
    assert len((await client.get("/api/v1/news", headers=h)).json()["items"]) == 1
    cfg = (await client.get("/api/v1/config")).json()  # без авторизации
    assert cfg["gym_name"] == "BAIBEK FIGHTERS" and cfg["color_primary"] == "#E10600"


async def test_progress_rating_leaderboard_trial_and_level(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await db.commit()
    h = await login(client)
    await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)
    pid = (await client.get("/api/v1/me", headers=h)).json()["profiles"][0]["id"]
    await client.post("/api/v1/me/onboarding", headers=h, json={"name": "Арман Беков"})

    res = await check_in(db, profile_id=pid)
    await db.commit()
    assert res["ok"]
    att = (await client.get("/api/v1/attendances", headers=h)).json()
    assert att["total"] == 1
    aid = att["items"][0]["id"]
    assert (await client.post(f"/api/v1/attendances/{aid}/rating", headers=h, json={"stars": 5, "comment": "Круто"})).status_code == 201
    assert (await client.post(f"/api/v1/attendances/{aid}/rating", headers=h, json={"stars": 4})).status_code == 409
    assert (await client.post(f"/api/v1/attendances/{aid}/rating", headers=h, json={"stars": 9})).status_code == 422

    lb = (await client.get(f"/api/v1/leaderboard?section_id={box.id}", headers=h)).json()
    assert lb["items"][0]["name"] == "Арман Б." and lb["items"][0]["me"] and lb["me"]["rank"] == 1
    await client.patch("/api/v1/me", headers=h, json={"hide_from_leaderboard": True})
    lb = (await client.get(f"/api/v1/leaderboard?section_id={box.id}", headers=h)).json()
    assert lb["me"]["rank"] == 1  # скрыт из списка, но свой ранг видит

    r = await client.post("/api/v1/progress/weight", headers=h, json={"weight_kg": 80.5, "measurements": {"waist": 82}})
    assert r.status_code == 201
    w = (await client.get("/api/v1/progress/weight", headers=h)).json()
    assert w["items"][0]["weight_kg"] == 80.5 and w["items"][0]["measurements"]["waist"] == 82
    tgt = (await client.put("/api/v1/progress/target", headers=h, json={
        "target_weight_kg": 70, "target_date": (local_today() + timedelta(days=14)).isoformat()})).json()
    assert tgt["warning"]  # слишком быстрое снижение — предупреждение
    tgt = (await client.put("/api/v1/progress/target", headers=h, json={
        "target_weight_kg": 78, "target_date": (local_today() + timedelta(days=90)).isoformat()})).json()
    assert tgt["warning"] is None

    trial = await client.post("/api/v1/trial-requests", headers=h, json={"name": "Друг", "section_id": box.id})
    assert trial.status_code == 201
    lvl = (await client.get("/api/v1/level", headers=h)).json()
    assert lvl["code"] == "white" and lvl["next"]["code"] == "yellow"
    ach = (await client.get("/api/v1/achievements", headers=h)).json()["items"]
    assert next(a for a in ach if a["code"] == "first_visit")["earned"]
    streak = (await client.get("/api/v1/streak", headers=h)).json()
    assert streak["current"] == 1 and streak["freezes_per_month"] == 2


async def test_belt_levels_by_total_visits(client, db):
    box = await make_section(db, "Бокс")
    _, p = await make_user(db)
    today = local_today()
    for i in range(35):
        db.add(Attendance(profile_id=p.id, section_id=box.id, date=today - timedelta(days=i + 1)))
    await db.commit()
    from app.services.achievements import belt_for
    assert (await belt_for(db, 35))["code"] == "orange"
    assert (await belt_for(db, 300))["code"] == "black" and (await belt_for(db, 300))["next"] is None


async def test_validation_error_format(client):
    r = await client.post("/api/v1/auth/otp/request", json={})
    assert r.status_code == 422 and r.json()["error"]["code"] == "validation_error"
