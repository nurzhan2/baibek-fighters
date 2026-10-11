"""s16: публичный сайт зала — рендер с пустой и заполненной CMS, ru/kk, форма пробного (спам, лимиты, согласие),
SEO-файлы, 404, админка сайта (отзывы, фото, ссылки)."""
import io
import json
import re
import time
from datetime import time as dtime, timedelta

import pytest
from sqlalchemy import select

from app.config import settings
from app.models import News, Plan, Review, Room, ScheduleSlot, Section, SectionTrainer, SlotCancellation, Trainer, TrialRequest
from app.services import app_settings, ratelimit
from app.site import routes as site_routes
from app.timeutil import local_today
from tests.helpers import make_staff
from tests.test_admin import admin_login, hdr

NB = " "


@pytest.fixture(autouse=True)
def _limits():
    ratelimit.reset()
    yield
    ratelimit.reset()


def old_token(seconds: int = 30) -> str:
    """Токен формы, «отрисованной» N секунд назад (быстрее 2 с отправить форму может только бот)."""
    real = time.time
    try:
        time.time = lambda: real() - seconds
        return site_routes._form_token()
    finally:
        time.time = real


def jsonld(html: str) -> dict:
    m = re.search(r'<script type="application/ld\+json">(.*?)</script>', html, re.S)
    assert m, "нет JSON-LD"
    return json.loads(m.group(1))


async def fill_cms(db):
    """Заполненная CMS: секции, тренеры, расписание с отменой, тарифы, новость, отзывы, контакты."""
    coach = Trainer(name="Данияр Осланов", regalia="Чемпион Казахстана по ММА\nКМС по самбо", bio="Тренер ММА")
    hidden_coach = Trainer(name="Уволенный Тренер", active=False)
    db.add_all([coach, hidden_coach])
    await db.flush()
    mma = Section(name="ММА", name_kk="ММА-қазақша", description="Смешанные единоборства", age_min=16)
    kids = Section(name="Детские группы", name_kk="Балалар топтары", is_kids=True, age_min=6, age_max=12)
    off = Section(name="Закрытая секция", active=False)
    db.add_all([mma, kids, off])
    await db.flush()
    db.add(SectionTrainer(section_id=mma.id, trainer_id=coach.id))
    room = Room(name="Большой зал")
    db.add(room)
    await db.flush()
    today = local_today()
    s1 = ScheduleSlot(section_id=mma.id, trainer_id=coach.id, weekday=today.weekday(), start_time=dtime(18, 0),
                      end_time=dtime(19, 30), room_id=room.id, valid_from=today - timedelta(days=30))
    s2 = ScheduleSlot(section_id=kids.id, weekday=(today + timedelta(days=1)).weekday(), start_time=dtime(10, 0),
                      end_time=dtime(11, 0), valid_from=today - timedelta(days=30))
    s3 = ScheduleSlot(section_id=off.id, weekday=today.weekday(), start_time=dtime(7, 0), end_time=dtime(8, 0),
                      valid_from=today - timedelta(days=30))
    db.add_all([s1, s2, s3])
    await db.flush()
    db.add(SlotCancellation(slot_id=s2.id, date=today + timedelta(days=1), reason="ремонт"))
    db.add_all([
        Plan(name="ММА 12", name_kk="ММА 12 сабақ", section_ids=[mma.id], price=20000, visits=12, duration_days=30),
        Plan(name="Безлимит", section_ids=[mma.id, kids.id], price=38000, old_price=45000, visits=None,
             promo_label="−15 %", duration_days=30),
        Plan(name="Архивный", section_ids=[mma.id], price=1000, active=False),
        News(title="Открытый турнир", title_kk="Ашық турнир", body="Регистрация у администратора"),
        News(title="Баннер не для сайта", kind="banner"),
        Review(author="Айгерим", caption="мама Алихана", text="Сын ходит с радостью", rating=5),
        Review(author="Скрытый", text="Не показывать", active=False),
    ])
    for k, v in {"address": "г. Алматы, ул. Абая, 1", "address_kk": "Алматы қ., Абай к-сі, 1",
                 "phones": ["+7 701 111 22 33", "8 702 444 55 66"], "whatsapp": "+7 701 111 22 33",
                 "instagram": "@baibek.fighters", "telegram": "baibek_fighters", "geo_lat": "43.2389", "geo_lng": "76.8897",
                 "work_hours": ["07:00–22:00"] * 6 + [""], "legal_name": "Байбек Файтерс", "bin": "123456789012",
                 "site_google_play_url": "https://play.google.com/store/apps/details?id=kz.baibekfighters.app"}.items():
        await app_settings.set_value(db, k, v)
    await db.commit()
    return mma, kids


# ---------- рендер ----------
async def test_home_renders_with_empty_cms(client):
    for path, lang in (("/", "ru"), ("/kk", "kk")):
        r = await client.get(path)
        assert r.status_code == 200, path
        html = r.text
        assert f'<html lang="{lang}"' in html
        assert "BAIBEK FIGHTERS" in html and "{{" not in html and "{%" not in html
        assert 'id="trial"' in html and 'name="website"' in html and 'name="consent"' in html
        # пустые блоки не выдумываются: нет тренеров, отзывов, новостей, а вместо расписания/цен/контактов — подсказки
        for absent in ('id="trainers"', 'id="reviews"', 'id="news"', 'id="sections"', "data-sched"):
            assert absent not in html, (path, absent)
        assert "makesOffer" not in html
        doc = jsonld(html)
        assert doc["@type"] == "SportsActivityLocation" and doc["name"] == "BAIBEK FIGHTERS"
    ru = (await client.get("/")).text
    assert "Расписание скоро появится" in ru and "Цены уточняйте у администратора" in ru and "Контакты зала скоро появятся" in ru
    assert "скоро" in ru  # кнопки сторов без ссылок
    assert "Кесте жақында шығады" in (await client.get("/kk")).text
    # ачивки — встроенный каталог приложения, а не данные зала
    assert "Первая тренировка" in ru


async def test_home_renders_with_filled_cms(client, db):
    mma, kids = await fill_cms(db)
    r = await client.get("/")
    assert r.status_code == 200
    html = r.text
    assert "Смешанные единоборства" in html and "с 16 лет" in html and "6–12 лет" in html
    assert "Закрытая секция" not in html and "Архивный" not in html and "Уволенный" not in html
    assert f"20{NB}000{NB}₸" in html and f"45{NB}000{NB}₸" in html and "−15 %" in html
    assert "ДО" in html and "Чемпион Казахстана по ММА" in html and "КМС по самбо" in html
    assert "18:00" in html and "Большой зал" in html and "Отменено" in html
    assert "Открытый турнир" in html and "Баннер не для сайта" not in html
    assert "Сын ходит с радостью" in html and "мама Алихана" in html and "Не показывать" not in html
    assert "г. Алматы, ул. Абая, 1" in html and 'href="tel:+77011112233"' in html and 'href="tel:+77024445566"' in html
    assert "https://wa.me/77011112233" in html and "https://instagram.com/baibek.fighters" in html
    assert "https://t.me/baibek_fighters" in html and "https://2gis.kz/geo/76.8897,43.2389" in html
    assert "play.google.com" in html
    assert "Байбек Файтерс" in html and "123456789012" in html
    assert f'data-section="{mma.id}"' in html and f'<option value="{kids.id}">' in html
    doc = jsonld(html)
    assert doc["address"]["streetAddress"] == "г. Алматы, ул. Абая, 1"
    assert doc["geo"] == {"@type": "GeoCoordinates", "latitude": 43.2389, "longitude": 76.8897}
    assert doc["telephone"] == "+7 701 111 22 33" and "https://instagram.com/baibek.fighters" in doc["sameAs"]
    assert len(doc["openingHoursSpecification"]) == 6 and doc["openingHoursSpecification"][0]["opens"] == "07:00"
    assert {o["price"] for o in doc["makesOffer"]} == {20000, 38000}
    # казахская версия берёт переводы из CMS, где они есть
    kk = (await client.get("/kk")).text
    assert "ММА-қазақша" in kk and "Балалар топтары" in kk and "ММА 12 сабақ" in kk and "Ашық турнир" in kk
    assert "Алматы қ., Абай к-сі, 1" in kk and "Безлимит" in kk  # перевода нет — русский


async def test_home_seo_meta_and_accent(client, db):
    await app_settings.set_value(db, "site_description", "Лучший зал единоборств")
    await app_settings.set_value(db, "brand_accent", "#E10600")
    await db.commit()
    html = (await client.get("/")).text
    assert '<meta name="description" content="Лучший зал единоборств">' in html
    assert re.search(r'<meta property="og:image" content="http://test/static/site/img/og\.jpg">', html)
    assert '<link rel="canonical" href="http://test/">' in html and 'hreflang="kk" href="http://test/kk"' in html
    assert "--acc:#E10600" in html  # акцент зала из админки, как в приложении
    r = await client.get("/")
    assert "script-src 'self'" in r.headers["content-security-policy"]


# ---------- форма пробного ----------
async def _post(client, fetch=True, **data):
    body = {"name": "Алихан", "phone": "8 (701) 555-66-77", "consent": "on", "ts": old_token(), "lang": "ru",
            "time": "evening", **data}
    headers = {"x-requested-with": "fetch"} if fetch else {}
    return await client.post("/trial", data=body, headers=headers, follow_redirects=False)


async def test_trial_form_creates_request(client, db):
    mma, _ = await fill_cms(db)
    r = await _post(client, section_id=str(mma.id))
    assert r.status_code == 201 and r.json() == {"ok": True}
    t = (await db.execute(select(TrialRequest))).scalar_one()
    assert (t.name, t.phone, t.section_id, t.source) == ("Алихан", "+77015556677", mma.id, "site")
    assert t.preferred_time == "Вечер (после 17:00)" and t.consent_at is not None and t.user_id is None
    # без JS — обычный POST и редирект обратно к форме со статусом
    r = await _post(client, fetch=False, name="Без JS", phone="+77015550000", lang="kk", time="nope", section_id="999")
    assert r.status_code == 303 and r.headers["location"] == "/kk?trial=ok#trial"
    t2 = (await db.execute(select(TrialRequest).where(TrialRequest.name == "Без JS"))).scalar_one()
    assert t2.lang == "kk" and t2.preferred_time == "" and t2.section_id is None
    assert "Өтінім жіберілді!" in (await client.get("/kk?trial=ok")).text
    # заявка видна в админке с источником
    await make_staff(db, "admin")
    await db.commit()
    await admin_login(client)
    page = (await client.get("/admin/requests")).text
    assert "Алихан" in page and "сайт" in page and "Вечер (после 17:00)" in page


async def test_trial_form_validation(client, db):
    r = await _post(client, name="  ")
    assert r.status_code == 422 and r.json()["error"]["code"] == "err_name"
    r = await _post(client, phone="12345")
    assert r.status_code == 422 and r.json()["error"]["code"] == "err_phone"
    r = await _post(client, consent="")
    assert r.status_code == 422 and r.json()["error"]["code"] == "err_consent"
    assert "персональных данных" in r.json()["error"]["message"]
    r = await _post(client, fetch=False, phone="1")
    assert r.status_code == 303 and r.headers["location"] == "/?trial=err_phone#trial"
    assert (await db.execute(select(TrialRequest))).first() is None


async def test_trial_form_spam_protection(client, db, monkeypatch):
    # honeypot заполнен, форма отправлена мгновенно или токен подделан: «успех» для бота, но заявки нет
    assert (await _post(client, website="http://spam")).json() == {"ok": True}
    assert (await _post(client, ts=site_routes._form_token())).json() == {"ok": True}
    assert (await _post(client, ts="123.deadbeef")).json() == {"ok": True}
    assert (await _post(client, ts="")).json() == {"ok": True}
    assert (await db.execute(select(TrialRequest))).first() is None
    # лимит: 5 заявок с IP в час, 3 на номер в сутки
    monkeypatch.setattr(settings, "rate_limit", True)
    for i in range(3):
        assert (await _post(client)).status_code == 201
    r = await _post(client)
    assert r.status_code == 429 and r.json()["error"]["code"] == "err_rate"
    assert (await _post(client, phone="+77015550001")).status_code == 201
    assert (await _post(client, phone="+77015550002")).status_code == 201
    assert (await _post(client, phone="+77015550003")).status_code == 429  # 6-я с IP
    rows = (await db.execute(select(TrialRequest))).scalars().all()
    assert len(rows) == 5


async def test_trial_listener_failure_keeps_request(client, db):
    from app.services import trials
    called = []

    async def boom(t):
        called.append(t.id)
        raise RuntimeError("telegram down")
    trials._listeners.append(boom)
    try:
        assert (await _post(client)).status_code == 201
    finally:
        trials._listeners.remove(boom)
    assert called and (await db.execute(select(TrialRequest))).scalar_one().id == called[0]


async def test_app_trial_request_still_works_and_marked_app(client, db):
    from tests.helpers import login
    h = await login(client)
    r = await client.post("/api/v1/trial-requests", headers=h, json={"name": "Друг"})
    assert r.status_code == 201
    t = (await db.execute(select(TrialRequest))).scalar_one()
    assert t.source == "app" and t.phone == "+77001112233"


# ---------- SEO, иконки, документы, 404 ----------
async def test_robots_sitemap_icons(client):
    r = await client.get("/robots.txt")
    assert r.status_code == 200 and "Disallow: /admin" in r.text and "Sitemap: http://test/sitemap.xml" in r.text
    r = await client.get("/sitemap.xml")
    assert r.status_code == 200 and r.headers["content-type"].startswith("application/xml")
    for loc in ("http://test/", "http://test/kk", "http://test/legal/privacy", "http://test/legal/offer?lang=kk"):
        assert f"<loc>{loc.replace('&', '&amp;')}</loc>" in r.text, loc
    r = await client.get("/favicon.ico")
    assert r.status_code == 200 and r.content[:4] == b"\x00\x00\x01\x00"
    r = await client.get("/apple-touch-icon.png")
    assert r.status_code == 200 and r.content[:8] == b"\x89PNG\r\n\x1a\n"
    r = await client.get("/static/site/site.css")
    assert r.status_code == 200 and "max-age" in r.headers["cache-control"]


async def test_favicon_from_uploaded_logo(client, db):
    from PIL import Image
    from app.services.uploads import upload_root
    folder = upload_root() / "branding"
    folder.mkdir(parents=True, exist_ok=True)
    Image.new("RGBA", (64, 32), (255, 0, 0, 255)).save(folder / "logo_test.webp", "WEBP")
    await app_settings.set_value(db, "logo_url", "/uploads/branding/logo_test.webp")
    await db.commit()
    r = await client.get("/favicon.ico")
    assert r.status_code == 200
    img = Image.open(io.BytesIO(r.content))
    assert img.format == "ICO" and img.convert("RGB").getpixel((img.width // 2, img.height // 2))[0] > 200
    assert 'src="/uploads/branding/logo_test.webp"' in (await client.get("/")).text


async def test_legal_pages_in_site_design(client):
    r = await client.get("/legal/terms?lang=kk")
    assert r.status_code == 200 and 'lang="kk"' in r.text and "Пайдаланушы келісімі" in r.text
    assert 'href="/legal/terms"' in r.text  # переключатель на русский
    assert "/static/site/site.css" in r.text
    r = await client.get("/legal/offer")
    assert f"2{NB}490{NB}₸" in r.text  # цена подписки ИИ из настроек


async def test_not_found_is_site_page_for_browsers_json_for_api(client):
    r = await client.get("/nope", headers={"accept": "text/html"})
    assert r.status_code == 404 and "Страница не найдена" in r.text and "noindex" in r.text
    r = await client.get("/nope")
    assert r.status_code == 404 and r.json()["error"]
    r = await client.get("/api/v1/nope", headers={"accept": "text/html"})
    assert r.status_code == 404 and r.headers["content-type"].startswith("application/json")


# ---------- админка сайта ----------
async def test_admin_site_settings_reviews_and_photos(client, db):
    await make_staff(db, "admin")
    await db.commit()
    csrf = await admin_login(client)
    assert (await client.get("/admin/site")).status_code == 200
    r = await client.post("/admin/site/save", data={"csrf": csrf, "site_app_store_url": "http://bad",
                                                    "site_google_play_url": ""})
    assert r.status_code == 303
    assert await app_settings.get(db, "site_app_store_url") == ""
    await client.post("/admin/site/save", data={"csrf": csrf, "site_app_store_url": "https://apps.apple.com/kz/app/x",
                                               "site_google_play_url": "", "site_description": "Описание зала",
                                               "site_description_kk": ""})
    html = (await client.get("/")).text
    assert "https://apps.apple.com/kz/app/x" in html and "Описание зала" in html
    # отзывы: только из админки, скрытый не виден
    r = await client.post("/admin/reviews/save", data={"csrf": csrf, "author": "Ерлан", "text": "Отличные тренеры",
                                                       "rating": "5", "active": "on", "sort": "0"})
    assert r.status_code == 303
    assert "Отличные тренеры" in (await client.get("/")).text
    rid = (await db.execute(select(Review.id))).scalar_one()
    await client.post("/admin/reviews/save", data={"csrf": csrf, "id": rid, "author": "Ерлан", "text": "Отличные тренеры",
                                                  "rating": "9", "sort": "0"})
    assert 'id="reviews"' not in (await client.get("/")).text
    assert "Ерлан" in (await client.get("/admin/site?tab=reviews")).text
    await client.post(f"/admin/reviews/{rid}/delete", data={"csrf": csrf})
    assert (await db.execute(select(Review))).first() is None
    # фото сайта: загрузка в слот и сброс
    from PIL import Image
    buf = io.BytesIO()
    Image.new("RGB", (400, 600), (200, 50, 50)).save(buf, "JPEG")
    r = await client.post("/admin/site/photos/site_gallery_2/upload", data={"csrf": csrf},
                          files={"photo": ("g.jpg", buf.getvalue(), "image/jpeg")})
    assert r.status_code == 303
    url = (await app_settings.get(db, "site_photos"))["site_gallery_2"]
    assert url.startswith("/uploads/site/") and url in (await client.get("/")).text
    await client.post("/admin/site/photos/site_gallery_2/reset", data={"csrf": csrf})
    db.expire_all()
    assert "site_gallery_2" not in (await app_settings.get(db, "site_photos"))
    r = await client.post("/admin/site/photos/hack/upload", data={"csrf": csrf},
                          files={"photo": ("g.jpg", buf.getvalue(), "image/jpeg")})
    assert r.status_code == 303 and not (await app_settings.get(db, "site_photos"))
    # тренер не видит раздел сайта
    await make_staff(db, "trainer")
    await db.commit()
    await client.post("/admin/logout", data={"csrf": csrf})
    await admin_login(client, "trainer")
    assert (await client.get("/admin/site", headers=hdr(""))).status_code == 403
