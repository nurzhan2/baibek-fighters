"""s9 CMS: всё про зал редактируется из админки, приложение берёт это из /app/config (ETag/версия)."""
from datetime import date, time, timedelta

import pytest
from sqlalchemy import select

from app.models import Equipment, News, Notification, Plan, Room, SlotCancellation, Trainer
from app.services.app_config import DEFAULT_PALETTE, brand_palette, notif_text
from app.services.memberships import create_membership
from app.timeutil import local_today, now_utc
from tests.helpers import image_bytes, login, make_plan, make_section, make_slot, make_staff, make_user
from tests.test_admin import admin_login


async def _as(client, db, role):
    await make_staff(db, role, login=role)
    await db.commit()
    return await admin_login(client, role)


# ---------- конфиг приложения ----------
async def test_app_config_etag_and_alias(client, db):
    r = await client.get("/api/v1/app/config")
    assert r.status_code == 200
    doc = r.json()
    assert doc["brand"]["accent"] == "#51D33A" and doc["brand"]["palette"] == DEFAULT_PALETTE
    assert doc["version"] and r.headers["etag"] == f'"{doc["version"]}"'
    assert {"contacts", "hours", "legal", "texts", "slots", "strings", "ai"} <= set(doc)
    # без изменений — 304 без тела, трафик не тратится
    r2 = await client.get("/api/v1/app/config", headers={"If-None-Match": r.headers["etag"]})
    assert r2.status_code == 304 and r2.content == b""
    # короткий адрес из задания
    r3 = await client.get("/api/app/config")
    assert r3.status_code == 200 and r3.json()["version"] == doc["version"]


async def test_brand_save_changes_version_and_palette(client, db):
    csrf = await _as(client, db, "owner")
    v1 = (await client.get("/api/v1/app/config")).json()["version"]
    r = await client.post("/admin/brand/save", data={"csrf": csrf, "part": "brand", "gym_name": "TIGER GYM",
                                                     "brand_accent": "#e10600"})
    assert r.status_code == 303
    doc = (await client.get("/api/v1/app/config")).json()
    assert doc["version"] != v1
    assert doc["brand"]["name"] == "TIGER GYM" and doc["brand"]["accent"] == "#E10600"
    assert doc["brand"]["palette"] == brand_palette("#E10600") and doc["brand"]["palette"]["on_accent"] == "#FFFFFF"
    # старый /config тоже видит новое название
    assert (await client.get("/api/v1/config")).json()["gym_name"] == "TIGER GYM"
    # старый ETag больше не совпадает
    assert (await client.get("/api/v1/app/config", headers={"If-None-Match": f'"{v1}"'})).status_code == 200


def test_palette_default_is_exact_style_guide():
    assert brand_palette("#51d33a") == DEFAULT_PALETTE
    assert brand_palette("not-a-color") == DEFAULT_PALETTE
    p = brand_palette("#2563EB")
    assert p["accent"] == "#2563EB" and all(v.startswith("#") and len(v) == 7 for v in p.values())


async def test_brand_validation(client, db):
    csrf = await _as(client, db, "owner")
    await client.post("/admin/brand/save", data={"csrf": csrf, "part": "brand", "gym_name": "X", "brand_accent": "red"})
    await client.post("/admin/brand/save", data={"csrf": csrf, "part": "legal", "bin": "123", "iban": "KZ1"})
    await client.post("/admin/brand/save", data={"csrf": csrf, "part": "contacts", "phones": "позвоните мне",
                                                 "map_url": "javascript:alert(1)", "geo_lat": "999"})
    doc = (await client.get("/api/v1/app/config")).json()
    assert doc["brand"]["accent"] == "#51D33A" and doc["brand"]["name"] == "BAIBEK FIGHTERS"
    assert doc["legal"]["bin"] == "" and doc["contacts"]["phones"] == [] and doc["contacts"]["map_url"] == ""
    # корректные данные сохраняются
    await client.post("/admin/brand/save", data={
        "csrf": csrf, "part": "contacts", "phones": "+7 700 111 22 33\n+7 727 000 00 00", "address": "Алматы",
        "map_url": "https://2gis.kz/almaty/firm/1", "geo_lat": "43,2389", "geo_lng": "76.8897",
        "whatsapp": "+77001112233", "hours_0": "07:00–22:00", "hours_6": ""})
    await client.post("/admin/brand/save", data={"csrf": csrf, "part": "legal", "legal_form": "ТОО",
                                                 "bin": "123456789012", "iban": "KZ12 3456 7890 1234 5678"})
    await client.post("/admin/brand/save", data={"csrf": csrf, "part": "texts", "rules_text": "# Правила\n- без обуви"})
    doc = (await client.get("/api/v1/app/config")).json()
    c = doc["contacts"]
    assert c["phones"] == ["+7 700 111 22 33", "+7 727 000 00 00"] and c["lat"] == "43.2389"
    assert doc["hours"]["days"][0] == "07:00–22:00" and doc["hours"]["days"][6] == ""
    assert doc["legal"]["legal_form"] == "ТОО" and doc["legal"]["iban"] == "KZ123456789012345678"
    assert doc["texts"]["rules_text"].startswith("# Правила")


# ---------- права ----------
@pytest.mark.parametrize("path,data", [
    ("/admin/plans/save", {"name": "Дёшево", "price": "1", "section_ids": "1"}),
    ("/admin/brand/save", {"part": "brand", "gym_name": "X", "brand_accent": "#000000"}),
    ("/admin/templates/save", {"low_visits__title": "x"}),
    ("/admin/belts/save", {}),
    ("/admin/settings/save", {}),
])
async def test_admin_role_cannot_change_prices_or_brand(client, db, path, data):
    await make_section(db)
    csrf = await _as(client, db, "admin")
    r = await client.post(path, data={**data, "csrf": csrf})
    assert r.status_code == 403
    assert (await db.execute(select(Plan))).scalars().first() is None


@pytest.mark.parametrize("path", ["/admin/plans/save", "/admin/photos/login_hero/reset", "/admin/texts/save",
                                  "/admin/sections/save", "/admin/equipment/save", "/admin/rooms/save",
                                  "/admin/news/save", "/admin/trainers/save"])
async def test_trainer_cannot_edit_content(client, db, path):
    csrf = await _as(client, db, "trainer")
    r = await client.post(path, data={"csrf": csrf, "name": "x", "title": "x", "price": "1"})
    assert r.status_code == 403


async def test_admin_can_edit_content_pages(client, db):
    csrf = await _as(client, db, "admin")
    for page in ("/admin/photos", "/admin/texts", "/admin/equipment", "/admin/sections", "/admin/trainers",
                 "/admin/news", "/admin/schedule"):
        assert (await client.get(page)).status_code == 200, page
    for page in ("/admin/brand", "/admin/plans", "/admin/templates", "/admin/gamification"):
        assert (await client.get(page)).status_code == 403, page
    r = await client.post("/admin/texts/save", data={"csrf": csrf, "loginTitle__ru": "Заходи!", "unknown__ru": "x"})
    assert r.status_code == 303
    strings = (await client.get("/api/v1/app/config")).json()["strings"]
    assert strings == {"loginTitle": {"ru": "Заходи!"}}


async def test_owner_pages_render(client, db):
    await _as(client, db, "owner")
    for page in ("/admin/brand", "/admin/brand?tab=contacts", "/admin/brand?tab=legal", "/admin/brand?tab=texts",
                 "/admin/photos", "/admin/texts", "/admin/gamification", "/admin/templates", "/admin/equipment",
                 "/admin/staff", "/admin/settings", "/admin/plans"):
        r = await client.get(page)
        assert r.status_code == 200, page
    assert "Что может каждая роль" in (await client.get("/admin/staff")).text


# ---------- картинки ----------
async def test_photo_slot_upload_resizes_to_webp_and_reset(client, db):
    csrf = await _as(client, db, "admin")
    big = image_bytes(3000, 2000, "JPEG")
    r = await client.post("/admin/photos/login_hero/upload", data={"csrf": csrf},
                          files={"photo": ("a.jpg", big, "image/jpeg")})
    assert r.status_code == 303
    slots = (await client.get("/api/v1/app/config")).json()["slots"]
    url = slots["login_hero"]
    assert url.startswith("/uploads/slots/") and url.endswith(".webp")
    from PIL import Image
    import io
    img = Image.open(io.BytesIO((await client.get(url)).content))
    assert img.format == "WEBP" and max(img.size) == 1600
    # неизвестный слот и «картинка»-подделка не проходят
    await client.post("/admin/photos/evil/upload", data={"csrf": csrf}, files={"photo": ("a.png", image_bytes(), "image/png")})
    r = await client.post("/admin/photos/qr_bg/upload", data={"csrf": csrf},
                          files={"photo": ("a.png", b"\x89PNG\r\n\x1a\nfake", "image/png")})
    assert r.status_code == 415
    slots = (await client.get("/api/v1/app/config")).json()["slots"]
    assert set(slots) == {"login_hero"}
    await client.post("/admin/photos/login_hero/reset", data={"csrf": csrf})
    assert (await client.get("/api/v1/app/config")).json()["slots"] == {}
    assert (await client.get(url)).status_code == 404  # старый файл удалён


async def test_upload_size_limit_and_png_alpha(client, db):
    csrf = await _as(client, db, "admin")
    r = await client.post("/admin/photos/qr_bg/upload", data={"csrf": csrf},
                          files={"photo": ("a.jpg", b"\xff\xd8\xff" + b"0" * (5 * 1024 * 1024 + 10), "image/jpeg")})
    assert r.status_code == 413
    r = await client.post("/admin/photos/hero_inline/upload", data={"csrf": csrf},
                          files={"photo": ("a.png", image_bytes(50, 50, "PNG", "RGBA"), "image/png")})
    url = (await client.get("/api/v1/app/config")).json()["slots"]["hero_inline"]
    from PIL import Image
    import io
    assert Image.open(io.BytesIO((await client.get(url)).content)).mode == "RGBA"  # прозрачность сохранилась


async def test_svg_logo_sanitized(client, db):
    csrf = await _as(client, db, "owner")
    evil = b'<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>'
    r = await client.post("/admin/brand/save", data={"csrf": csrf, "part": "brand", "gym_name": "G", "brand_accent": "#51D33A"},
                          files={"logo": ("l.svg", evil, "image/svg+xml")})
    assert r.status_code == 415
    onload = b'<svg xmlns="http://www.w3.org/2000/svg" onload="alert(1)"><rect width="1" height="1"/></svg>'
    r = await client.post("/admin/brand/save", data={"csrf": csrf, "part": "brand", "gym_name": "G", "brand_accent": "#51D33A"},
                          files={"logo": ("l.svg", onload, "image/svg+xml")})
    assert r.status_code == 415
    ok = b'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect width="10" height="10" fill="#51D33A"/></svg>'
    r = await client.post("/admin/brand/save", data={"csrf": csrf, "part": "brand", "gym_name": "G", "brand_accent": "#51D33A"},
                          files={"logo": ("l.svg", ok, "image/svg+xml")})
    assert r.status_code == 303
    logo = (await client.get("/api/v1/app/config")).json()["brand"]["logo_url"]
    assert logo.endswith(".svg")
    served = await client.get(logo)
    assert "sandbox" in served.headers["content-security-policy"]


# ---------- секции, тренеры, тарифы, новости, тренажёры ----------
async def test_section_trainer_plan_fields_reach_api(client, db):
    csrf = await _as(client, db, "owner")
    tr = Trainer(name="Тренер Т")
    db.add(tr)
    await db.commit()
    r = await client.post("/admin/sections/save", data={
        "csrf": csrf, "name": "Бокс", "name_kk": "Бокс", "description_kk": "Сипаттама", "capacity": "20",
        "age_min": "6", "age_max": "12", "sort": "3"},
        files={"photo": ("s.png", image_bytes(900, 600), "image/png")})
    assert r.status_code == 303
    await client.post("/admin/sections/save", data={"csrf": csrf, "name": "Плохо", "age_min": "12", "age_max": "6"})
    await client.post("/admin/trainers/save", data={"csrf": csrf, "id": str(tr.id), "name": "Тренер Т", "sort": "2",
                                                     "section_ids": "1", "active": "on"},
                      files={"photo": ("t.png", image_bytes(1200, 1200), "image/png")})
    promo_end = (local_today() + timedelta(days=5)).isoformat()
    await client.post("/admin/plans/save", data={
        "csrf": csrf, "name": "Бокс 12", "name_kk": "Бокс 12 сабақ", "price": "16000", "section_ids": "1",
        "audience": "kids", "old_price": "20000", "promo_label": "−20 %", "promo_until": promo_end, "duration_days": "30"})
    # старая цена ниже новой — отказ
    await client.post("/admin/plans/save", data={"csrf": csrf, "name": "Ошибка", "price": "16000", "section_ids": "1",
                                                 "old_price": "100"})
    h = await login(client)
    secs = (await client.get("/api/v1/sections", headers=h)).json()["items"]
    assert len(secs) == 1 and secs[0]["age_min"] == 6 and secs[0]["age_max"] == 12
    assert secs[0]["photo_url"].endswith(".webp") and secs[0]["description_kk"] == "Сипаттама"
    trs = (await client.get("/api/v1/trainers", headers=h)).json()["items"]
    assert trs[0]["section_ids"] == [1] and trs[0]["photo_url"].endswith(".webp")
    plans = (await client.get("/api/v1/plans", headers=h)).json()["items"]
    assert len(plans) == 1
    p = plans[0]
    assert p["audience"] == "kids" and p["old_price"] == 20000 and p["promo_label"] == "−20 %" and p["name_kk"]
    # акция закончилась — старая цена и ярлык не показываются
    plan = (await db.execute(select(Plan))).scalar_one()
    plan.promo_until = local_today() - timedelta(days=1)
    await db.commit()
    p = (await client.get("/api/v1/plans", headers=h)).json()["items"][0]
    assert p["old_price"] is None and p["promo_label"] == ""


async def test_news_banner_first_and_scheduled(client, db):
    csrf = await _as(client, db, "admin")
    await client.post("/admin/news/save", data={"csrf": csrf, "title": "Новость", "kind": "news"})
    await client.post("/admin/news/save", data={"csrf": csrf, "title": "Баннер", "title_kk": "Баннер kk", "kind": "banner",
                                                "link_url": "https://example.kz", "button_label": "Записаться"})
    future = (now_utc() + timedelta(days=2)).astimezone().strftime("%Y-%m-%dT%H:%M")
    await client.post("/admin/news/save", data={"csrf": csrf, "title": "Завтра", "starts_at": future})
    h = await login(client)
    items = (await client.get("/api/v1/news", headers=h)).json()["items"]
    assert [n["title"] for n in items] == ["Баннер", "Новость"]
    assert items[0]["kind"] == "banner" and items[0]["button_label"] == "Записаться" and items[0]["title_kk"] == "Баннер kk"
    assert len((await db.execute(select(News))).scalars().all()) == 3


async def test_equipment_crud_and_api(client, db):
    csrf = await _as(client, db, "admin")
    await client.post("/admin/equipment/save", data={"csrf": csrf, "name": "Груша", "quantity": "6",
                                                     "muscle_group": "удары"},
                      files={"photo": ("e.png", image_bytes(), "image/png")})
    await client.post("/admin/equipment/save", data={"csrf": csrf, "name": "", "quantity": "1"})
    await client.post("/admin/equipment/save", data={"csrf": csrf, "name": "Много", "quantity": "99999"})
    h = await login(client)
    items = (await client.get("/api/v1/equipment", headers=h)).json()["items"]
    assert [(e["name"], e["quantity"]) for e in items] == [("Груша", 6)] and items[0]["photo_url"]
    e = (await db.execute(select(Equipment))).scalar_one()
    await client.post(f"/admin/equipment/{e.id}/delete", data={"csrf": csrf})
    assert (await client.get("/api/v1/equipment", headers=h)).json()["items"] == []


# ---------- расписание: залы и исключения на дату ----------
async def test_rooms_and_date_change_notifies(client, db):
    box = await make_section(db, "Бокс")
    t1, t2 = Trainer(name="Первый"), Trainer(name="Замена")
    db.add_all([t1, t2])
    await db.flush()
    slot = await make_slot(db, box, (local_today() + timedelta(days=2)).weekday(), start="18:00", end="19:30", trainer=t1)
    plan = await make_plan(db, [box])
    _, p = await make_user(db)
    await create_membership(db, p, plan)
    csrf = await _as(client, db, "admin")
    await client.post("/admin/rooms/save", data={"csrf": csrf, "name": "Ринг"})
    await client.post("/admin/rooms/save", data={"csrf": csrf, "name": "ринг"})  # дубль — отказ
    rooms = (await db.execute(select(Room))).scalars().all()
    assert [r.name for r in rooms] == ["Ринг"]
    day = local_today() + timedelta(days=2)
    r = await client.post(f"/admin/schedule/slot/{slot.id}/change", data={
        "csrf": csrf, "day": day.isoformat(), "trainer_id": str(t2.id), "start_time": "19:00", "end_time": "20:30",
        "room_id": str(rooms[0].id), "reason": "сборы"})
    assert r.status_code == 303
    exc = (await db.execute(select(SlotCancellation))).scalar_one()
    assert exc.kind == "change" and exc.start_time == time(19, 0) and exc.trainer_id == t2.id
    h = await login(client)
    items = (await client.get(f"/api/v1/schedule?from={day}&to={day}", headers=h)).json()["items"]
    assert len(items) == 1
    it = items[0]
    assert it["changed"] and not it["cancelled"] and it["start_time"] == "19:00" and it["trainer"]["name"] == "Замена"
    assert it["room"] == "Ринг" and it["note"] == "сборы"
    # остальные недели — по сетке
    nxt = day + timedelta(days=7)
    other = (await client.get(f"/api/v1/schedule?from={nxt}&to={nxt}", headers=h)).json()["items"][0]
    assert other["start_time"] == "18:00" and not other["changed"]
    notes = (await db.execute(select(Notification).where(Notification.kind == "schedule"))).scalars().all()
    assert len(notes) == 1 and "Замена" in notes[0].body and "19:00" in notes[0].body
    # отмена поверх изменения — занятие отменено
    await client.post(f"/admin/schedule/slot/{slot.id}/cancel", data={"csrf": csrf, "day": day.isoformat()})
    it = (await client.get(f"/api/v1/schedule?from={day}&to={day}", headers=h)).json()["items"][0]
    assert it["cancelled"] and not it["changed"]
    # изменение в прошлом не принимается
    r = await client.post(f"/admin/schedule/slot/{slot.id}/change", data={
        "csrf": csrf, "day": (local_today() - timedelta(days=1)).isoformat(), "start_time": "10:00", "end_time": "11:00"})
    assert len((await db.execute(select(SlotCancellation))).scalars().all()) == 1


async def test_notification_templates_applied(client, db):
    box = await make_section(db, "Бокс")
    slot = await make_slot(db, box, (local_today() + timedelta(days=1)).weekday())
    plan = await make_plan(db, [box])
    _, p = await make_user(db)
    await create_membership(db, p, plan)
    csrf = await _as(client, db, "owner")
    await client.post("/admin/templates/save", data={"csrf": csrf, "cancellation__title": "Отбой, {section}!",
                                                     "cancellation__body": "{date}: тренировки не будет{reason}"})
    day = local_today() + timedelta(days=1)
    await client.post(f"/admin/schedule/slot/{slot.id}/cancel", data={"csrf": csrf, "day": day.isoformat(),
                                                                       "reason": "ремонт"})
    n = (await db.execute(select(Notification))).scalar_one()
    assert n.title == "Отбой, Бокс!" and n.body == f"{day:%d.%m}: тренировки не будет (ремонт)"


def test_notif_text_survives_bad_template():
    cfg = {"notif_templates": {"inactive": {"title": "Привет {name", "body": "{unknown} дней: {days}"}}}
    title, body = notif_text(cfg, "inactive", days=9)
    assert body == "{unknown} дней: 9" and title == "Привет {name"


async def test_belts_and_achievements_editable(client, db):
    csrf = await _as(client, db, "owner")
    await client.get("/admin/gamification")  # создаёт каталог ачивок
    from app.models import Achievement
    a = (await db.execute(select(Achievement).where(Achievement.code == "first_visit"))).scalar_one()
    await client.post("/admin/achievements/save", data={"csrf": csrf, f"title_{a.id}": "Старт!", f"icon_{a.id}": "bad icon!"})
    await db.refresh(a)
    assert a.title == "Старт!" and a.icon == "flag"
    # пороги должны расти
    await client.post("/admin/belts/save", data={"csrf": csrf, "visits_1": "500", "visits_2": "20"})
    belts = (await client.get("/api/v1/app/config")).json()["belts"]
    assert belts[1]["visits"] == 10
    data = {"csrf": csrf, **{f"visits_{i}": str(v) for i, v in enumerate([0, 5, 15, 40, 80, 150, 250])}, "name_1": "Жёлтый+"}
    await client.post("/admin/belts/save", data=data)
    belts = (await client.get("/api/v1/app/config")).json()["belts"]
    assert [b["visits"] for b in belts] == [0, 5, 15, 40, 80, 150, 250] and belts[1]["name"] == "Жёлтый+"
