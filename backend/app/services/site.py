"""Данные публичного сайта (s16) — всё из CMS (s9): настройки зала, секции, тарифы, расписание, тренеры, новости,
ачивки, отзывы. Сайт ничего не хранит сам, кроме своих фото и ссылок на сторы.

Пустая CMS — нормальное состояние: блок без данных просто не выводится (никаких выдуманных тренеров и отзывов)."""
import re
from dataclasses import dataclass, field
from datetime import timedelta
from typing import Any
from urllib.parse import quote

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Achievement, News, Plan, Review, Section, Trainer
from app.services import app_config, app_settings
from app.services.achievements import CATALOG
from app.services.schedule import slots_for_range
from app.timeutil import local_today, now_utc

# Фото сайта: ключ → (название в админке, где на сайте, пропорция). Встроенные — app/site/static/img/<ключ>.webp
SITE_SLOTS: list[tuple[str, str, str, str]] = [
    ("site_hero", "Главное фото", "Первый экран сайта и картинка для соцсетей (боец на тёмном фоне)", "2:3"),
    *[(f"site_gallery_{i}", f"Атмосфера №{i}", "Галерея «Атмосфера зала»", "2:3") for i in range(1, 7)],
]
SITE_SLOT_KEYS = {k for k, *_ in SITE_SLOTS}
STATIC = "/static/site"

# удобное время в форме пробного: значение → (ru, kk). В заявку пишем русскую подпись — её читает администратор
TRIAL_TIMES: dict[str, tuple[str, str]] = {
    "morning": ("Утро (до 12:00)", "Таңертең (12:00-ге дейін)"),
    "day": ("День (12:00–17:00)", "Күндіз (12:00–17:00)"),
    "evening": ("Вечер (после 17:00)", "Кешке (17:00-ден кейін)"),
    "weekend": ("Выходные", "Демалыс күндері"),
}


def money(v: int | None) -> str:
    """20000 → «20 000 ₸» с неразрывными пробелами (как в приложении и админке)."""
    return f"{int(v or 0):,}".replace(",", " ") + " ₸"


def initials(name: str) -> str:
    parts = [p for p in re.split(r"\s+", name or "") if p]
    return "".join(p[0] for p in parts[:2]).upper() or "•"


def t(lang: str, ru: str | None, kk: str | None) -> str:
    """Казахский текст, если он есть, иначе русский — зал может не перевести всё сразу."""
    if lang == "kk" and (kk or "").strip():
        return kk
    return ru or ""


def digits(phone: str) -> str:
    return re.sub(r"\D", "", phone or "")


def instagram_url(v: str) -> str:
    v = (v or "").strip()
    if not v:
        return ""
    if v.lower().startswith(("http://", "https://")):
        return v
    return "https://instagram.com/" + quote(v.lstrip("@").strip("/"))


def instagram_handle(v: str) -> str:
    """«https://instagram.com/baibek.fighters/» / «baibek.fighters» → «@baibek.fighters» (для подписи ссылки)."""
    name = (v or "").strip().rstrip("/").split("/")[-1].lstrip("@")
    return "@" + name if name else ""


def telegram_url(v: str) -> str:
    v = (v or "").strip()
    if not v:
        return ""
    if v.lower().startswith(("http://", "https://")):
        return v
    return "https://t.me/" + quote(v.lstrip("@").strip("/"))


def map_link(cfg: dict) -> str:
    """Ссылка «Открыть в 2GIS»: своя из админки, иначе точка по координатам, иначе поиск по адресу."""
    if cfg.get("map_url"):
        return cfg["map_url"]
    lat, lng = str(cfg.get("geo_lat") or ""), str(cfg.get("geo_lng") or "")
    if lat and lng:
        return f"https://2gis.kz/geo/{lng},{lat}"
    if cfg.get("address"):
        return "https://2gis.kz/search/" + quote(cfg["address"])
    return ""


def photo(cfg: dict, key: str) -> str:
    own = (cfg.get("site_photos") or {}).get(key) if isinstance(cfg.get("site_photos"), dict) else None
    return own or f"{STATIC}/img/{key}.webp"


def age_label(s: Section, lang: str) -> str:
    kk = lang == "kk"
    if s.age_min and s.age_max:
        return f"{s.age_min}–{s.age_max} {'жас' if kk else 'лет'}"
    if s.age_min:
        return f"{s.age_min} жастан" if kk else f"с {s.age_min} лет"
    if s.age_max:
        return f"{s.age_max} жасқа дейін" if kk else f"до {s.age_max} лет"
    return ""


def tel(phone: str) -> str:
    """Номер для ссылки tel:/wa.me — 8 777… и 7 777… → +7777…"""
    d = digits(phone)
    if len(d) == 11 and d[0] == "8":
        d = "7" + d[1:]
    return "+" + d if d else ""


def parse_hours(v: str) -> tuple[str, str] | None:
    """«07:00–22:00» / «7:00-22:00» → ("07:00", "22:00") для schema.org; не разобрали — None."""
    m = re.match(r"^\s*(\d{1,2})[:.](\d{2})\s*[–—\-]\s*(\d{1,2})[:.](\d{2})\s*$", v or "")
    if not m:
        return None
    h1, m1, h2, m2 = m.groups()
    return f"{int(h1):02d}:{m1}", f"{int(h2):02d}:{m2}"


@dataclass
class SiteData:
    cfg: dict[str, Any]
    palette: dict[str, str]
    sections: list[dict] = field(default_factory=list)
    plans: list[dict] = field(default_factory=list)
    days: list[dict] = field(default_factory=list)
    classes: list[dict] = field(default_factory=list)
    trainers: list[dict] = field(default_factory=list)
    news: list[dict] = field(default_factory=list)
    achievements: list[dict] = field(default_factory=list)
    reviews: list[dict] = field(default_factory=list)
    gallery: list[str] = field(default_factory=list)
    contacts: dict[str, Any] = field(default_factory=dict)
    stores: dict[str, str] = field(default_factory=dict)
    hero: str = ""
    weekly_classes: int = 0


async def build(session: AsyncSession, lang: str) -> SiteData:
    cfg = await app_settings.get_all(session)
    accent = cfg["brand_accent"] if app_config.valid_hex(cfg["brand_accent"]) else app_config.DEFAULT_ACCENT
    data = SiteData(cfg=cfg, palette=app_config.brand_palette(accent))
    today = local_today()

    sections = (await session.execute(select(Section).where(Section.active.is_(True))
                .order_by(Section.sort, Section.id))).scalars().all()
    sec_by_id = {s.id: s for s in sections}
    for s in sections:
        data.sections.append({
            "id": s.id, "name": t(lang, s.name, s.name_kk), "description": t(lang, s.description, s.description_kk),
            "photo": s.photo_url or f"{STATIC}/img/{app_config.section_slot(s.name, s.is_kids)}.webp",
            "age": age_label(s, lang), "kids": s.is_kids, "booking": s.requires_booking,
            "trainers": [tr.name for tr in s.trainers if tr.active],
        })

    plans = (await session.execute(select(Plan).where(Plan.active.is_(True))
             .order_by(Plan.sort, Plan.price, Plan.id))).scalars().all()
    for p in plans:
        promo = bool(p.promo_label) and (p.promo_until is None or p.promo_until >= today)
        data.plans.append({
            "name": t(lang, p.name, p.name_kk), "description": t(lang, p.description, p.description_kk),
            "price": money(p.price), "old_price": money(p.old_price) if promo and p.old_price and p.old_price > p.price
            else "", "promo": t(lang, p.promo_label, p.promo_label_kk) if promo else "", "visits": p.visits,
            "days": p.duration_days, "audience": p.audience, "first_visit": p.start_on_first_visit,
            "sections": [t(lang, sec_by_id[i].name, sec_by_id[i].name_kk) for i in p.section_ids or [] if i in sec_by_id],
        })

    # расписание: ближайшие 7 дней с отменами и заменами на дату — то же, что видит приложение
    end = today + timedelta(days=6)
    for slot, d, cancelled in await slots_for_range(session, today, end):
        sec = sec_by_id.get(slot.section_id)
        if sec is None:
            continue
        trainer = slot.trainer if slot.trainer is not None and slot.trainer.active else None
        room = slot.room_ref.name if slot.room_ref is not None else (slot.room or "")
        data.classes.append({
            "day": (d - today).days, "section_id": sec.id, "section": t(lang, sec.name, sec.name_kk),
            "start": slot.start_time.strftime("%H:%M"), "end": slot.end_time.strftime("%H:%M"),
            "trainer": trainer.name if trainer else "", "trainer_initials": initials(trainer.name) if trainer else "",
            "room": room, "cancelled": cancelled, "kids": sec.is_kids,
            "mins": (slot.end_time.hour * 60 + slot.end_time.minute) - (slot.start_time.hour * 60 + slot.start_time.minute),
        })
    data.weekly_classes = sum(1 for c in data.classes if not c["cancelled"])
    for i in range(7):
        d = today + timedelta(days=i)
        data.days.append({"i": i, "date": d, "count": sum(1 for c in data.classes if c["day"] == i)})

    trainers = (await session.execute(select(Trainer).where(Trainer.active.is_(True))
                .order_by(Trainer.sort, Trainer.id))).scalars().all()
    for tr in trainers:
        data.trainers.append({
            "name": tr.name, "initials": initials(tr.name), "photo": tr.photo_url or "",
            "regalia": [r.strip(" -•\t") for r in (tr.regalia or "").splitlines() if r.strip(" -•\t")],
            "bio": tr.bio or "",
            "sections": [t(lang, s.name, s.name_kk) for s in sections if any(x.id == tr.id for x in s.trainers)],
        })

    now = now_utc()
    news = (await session.execute(select(News).where(
        News.active.is_(True), News.kind == "news", (News.starts_at.is_(None)) | (News.starts_at <= now),
        (News.ends_at.is_(None)) | (News.ends_at >= now)).order_by(News.sort, News.id.desc()).limit(6))).scalars().all()
    for i, n in enumerate(news):
        data.news.append({
            "title": t(lang, n.title, n.title_kk), "body": t(lang, n.body, n.body_kk),
            "image": n.image_url or f"{STATIC}/img/{'news_tournament' if i % 2 == 0 else 'news_camp'}.webp",
            "date": (n.starts_at or n.created_at), "link": n.link_url or "",
            "button": t(lang, n.button_label, n.button_label_kk),
        })

    ach = (await session.execute(select(Achievement).order_by(Achievement.sort, Achievement.id))).scalars().all()
    if ach:
        data.achievements = [{"title": t(lang, a.title, a.title_kk), "description": t(lang, a.description, a.description_kk),
                              "icon": a.icon} for a in ach]
    else:  # каталог ачивок — часть приложения, а не данные зала: показываем встроенный
        data.achievements = [{"title": kk if lang == "kk" else ru, "description": desc, "icon": icon}
                             for _, ru, kk, desc, icon in CATALOG]

    reviews = (await session.execute(select(Review).where(Review.active.is_(True))
               .order_by(Review.sort, Review.id.desc()).limit(12))).scalars().all()
    data.reviews = [{"author": r.author, "caption": r.caption, "text": t(lang, r.text, r.text_kk),
                     "rating": r.rating if r.rating and 1 <= r.rating <= 5 else None, "url": r.source_url or ""}
                    for r in reviews]

    data.hero = photo(cfg, "site_hero")
    data.gallery = [photo(cfg, f"site_gallery_{i}") for i in range(1, 7)]

    phones = [p for p in cfg["phones"] if p] if isinstance(cfg["phones"], list) else []
    hours = cfg["work_hours"] if isinstance(cfg["work_hours"], list) and len(cfg["work_hours"]) == 7 else [""] * 7
    data.contacts = {
        "address": t(lang, cfg["address"], cfg["address_kk"]), "map": map_link(cfg),
        "phones": [{"label": p, "tel": tel(p)} for p in phones],
        "whatsapp": f"https://wa.me/{tel(cfg['whatsapp']).lstrip('+')}" if digits(cfg["whatsapp"]) else "",
        "instagram": instagram_url(cfg["instagram"]), "instagram_label": instagram_handle(cfg["instagram"]),
        "telegram": telegram_url(cfg["telegram"]), "email": cfg.get("email") or "",
        "hours": hours, "hours_note": cfg["work_hours_note"], "today": today.weekday(),
        "has_hours": any(hours),
    }
    data.stores = {"ios": cfg["site_app_store_url"] or cfg["update_url_ios"] or "",
                   "android": cfg["site_google_play_url"] or cfg["update_url_android"] or ""}
    return data


def schema_org(data: SiteData, base: str, lang: str) -> dict[str, Any]:
    """JSON-LD SportsActivityLocation: название, адрес, координаты, телефоны, часы, соцсети, тарифы."""
    cfg, c = data.cfg, data.contacts
    hero = data.hero if data.hero.startswith("http") else base + data.hero
    doc: dict[str, Any] = {
        "@context": "https://schema.org", "@type": "SportsActivityLocation", "name": cfg["gym_name"],
        "url": base + ("/kk" if lang == "kk" else "/"), "image": [hero],
        "description": description(data, lang),
    }
    if cfg.get("logo_url"):
        doc["logo"] = base + cfg["logo_url"] if cfg["logo_url"].startswith("/") else cfg["logo_url"]
    if c["phones"]:
        doc["telephone"] = c["phones"][0]["label"]
    if c["address"]:
        doc["address"] = {"@type": "PostalAddress", "streetAddress": c["address"], "addressCountry": "KZ"}
    try:
        lat, lng = float(cfg.get("geo_lat") or ""), float(cfg.get("geo_lng") or "")
        doc["geo"] = {"@type": "GeoCoordinates", "latitude": lat, "longitude": lng}
    except ValueError:
        pass
    if c["map"]:
        doc["hasMap"] = c["map"]
    days = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    spec = []
    for i, h in enumerate(c["hours"]):
        parsed = parse_hours(h)
        if parsed:
            spec.append({"@type": "OpeningHoursSpecification", "dayOfWeek": days[i], "opens": parsed[0],
                         "closes": parsed[1]})
    if spec:
        doc["openingHoursSpecification"] = spec
    same = [u for u in (c["instagram"], c["telegram"]) if u]
    if same:
        doc["sameAs"] = same
    if data.plans:
        doc["makesOffer"] = [{"@type": "Offer", "name": p["name"], "priceCurrency": "KZT",
                              "price": int(re.sub(r"\D", "", p["price"]) or 0)} for p in data.plans[:20]]
    return doc


def description(data: SiteData, lang: str) -> str:
    """Описание для поисковиков: своё из админки или собранное из секций и адреса."""
    cfg = data.cfg
    own = t(lang, cfg.get("site_description"), cfg.get("site_description_kk")).strip()
    if own:
        return own[:300]
    names = ", ".join(s["name"] for s in data.sections[:6])
    if lang == "kk":
        text = f"{cfg['gym_name']} — жекпе-жек залы"
        if names:
            text += f": {names}"
        text += ". Кесте, бағалар, жаттықтырушылар, сынақ сабағына жазылу."
    else:
        text = f"{cfg['gym_name']} — зал единоборств"
        if names:
            text += f": {names}"
        text += ". Расписание, цены, тренеры, запись на пробное занятие."
    if data.contacts.get("address"):
        text += f" {data.contacts['address']}."
    return text[:300]
