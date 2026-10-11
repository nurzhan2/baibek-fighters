"""Конфиг приложения из админки (s9 CMS): бренд, контакты, фото-слоты, тексты, цены ИИ.

`GET /app/config` отдаёт всё одним документом; версия — хеш содержимого, поэтому ETag меняется ровно тогда,
когда в админке что-то поменяли, и приложение не качает конфиг повторно (304)."""
import hashlib
import json
import re
from typing import Any

from sqlalchemy.ext.asyncio import AsyncSession

from app.services import app_settings, legal
from app.services.ai import provider

DEFAULT_ACCENT = "#51D33A"  # лайм из STYLE_GUIDE; градиент CTA приложение строит от акцента само

# Фото-слоты приложения: ключ = имя встроенного файла в mobile/assets/photos. Нет загруженного — встроенное.
# (ключ, название, где в приложении, рекомендуемая пропорция)
SLOTS: list[tuple[str, str, str, str]] = [
    ("login_hero", "Экран входа", "Фото в верхней половине экрана входа", "3:4"),
    ("onb_welcome", "Онбординг: приветствие", "Первый шаг знакомства, над шитом «Добро пожаловать»", "3:4"),
    ("onb_goal", "Онбординг: цель", "Шаги «опыт» и «цель»", "3:4"),
    ("onb_sections", "Онбординг: секции", "Шаг выбора секций и финал", "3:4"),
    ("hero_inline", "Главная: фото-пилюля", "Вырезанный боец в заголовке «Готов к бою» (PNG с прозрачностью)", "1:1"),
    ("qr_bg", "Фон экрана QR", "Полупрозрачный фон за QR-кодом", "9:16"),
    ("news_tournament", "Новость без фото №1", "Подставляется новостям без картинки (нечётные)", "16:9"),
    ("news_camp", "Новость без фото №2", "Подставляется новостям без картинки (чётные)", "16:9"),
    ("sec_mma", "Секция: ММА", "Плитка и тарифы секции, если у секции нет своего фото", "3:2"),
    ("sec_boxing", "Секция: бокс", "То же для бокса", "3:2"),
    ("sec_wrestling", "Секция: борьба", "То же для вольной борьбы", "3:2"),
    ("sec_kickboxing", "Секция: кикбоксинг", "То же для кикбоксинга", "3:2"),
    ("sec_grappling", "Секция: грэпплинг", "То же для грэпплинга", "3:2"),
    ("sec_kids", "Секция: дети", "То же для детских групп", "3:2"),
]
SLOT_KEYS = {k for k, *_ in SLOTS}


def section_slot(name: str, is_kids: bool = False) -> str:
    """Встроенное фото секции по названию — та же логика, что sectionPhotoName() в приложении."""
    n = (name or "").lower()
    if is_kids or "дет" in n or "бала" in n:
        return "sec_kids"
    if "кик" in n:
        return "sec_kickboxing"
    if "грэп" in n or "грепл" in n or "grappl" in n:
        return "sec_grappling"
    if "борьб" in n or "күрес" in n or "wrest" in n:
        return "sec_wrestling"
    if "бокс" in n or "box" in n:
        return "sec_boxing"
    return "sec_mma"

# Переопределяемые тексты: ключ = ключ строки приложения (l10n), значения по умолчанию — как в сборке.
# (ключ, где, ru, kk)
TEXTS: list[tuple[str, str, str, str]] = [
    ("loginTitle", "Вход: крупный заголовок", "Вход", "Кіру"),
    ("loginSub", "Вход: подзаголовок", "Введите номер телефона — отправим код подтверждения",
     "Телефон нөміріңізді енгізіңіз — растау кодын жібереміз"),
    ("onbWelcomeTitle", "Онбординг: заголовок приветствия", "Добро пожаловать в зал!", "Залға қош келдіңіз!"),
    ("onbWelcomeSub", "Онбординг: текст приветствия",
     "Расскажите немного о себе — подберём тренировки и тарифы. Это займёт минуту.",
     "Өзіңіз туралы аздап айтыңыз — жаттығулар мен тарифтерді таңдаймыз. Бір минут алады."),
    ("onbFinishTitle", "Онбординг: финал, заголовок", "Всё готово!", "Бәрі дайын!"),
    ("onbFinishSub", "Онбординг: финал, текст", "Профиль создан. Покажите QR на входе — и вперёд на тренировку.",
     "Профиль жасалды. Кіреберісте QR көрсетіңіз — жаттығуға!"),
    ("homeHeroNamed", "Главная: заголовок (перед именем)", "Готов к бою,", "Жекпеге дайынсың,"),
    ("homeHeroAnon", "Главная: заголовок без имени (2-я строка)", "Готов к бою?", "Жекпеге дайынсың ба?"),
    ("helloNoName", "Приветствие без имени", "Привет!", "Сәлем!"),
    ("membershipCard", "Главная: плитка абонемента", "Абонемент", "Абонемент"),
    ("streak", "Главная: плитка стрика", "Стрик", "Стрик"),
    ("nextClass", "Главная: ближайшая тренировка", "Ближайшая тренировка", "Жақын жаттығу"),
    ("news", "Главная: заголовок новостей", "Новости зала", "Зал жаңалықтары"),
    ("plansTitle", "Тарифы: заголовок", "Тарифы", "Тарифтер"),
    ("trialTitle", "Пробное занятие: заголовок", "Пробное занятие", "Сынақ сабағы"),
    ("trialSub", "Пробное занятие: текст", "Оставьте заявку — администратор свяжется с вами и подберёт время",
     "Өтінім қалдырыңыз — әкімші сізбен байланысып, уақытты таңдайды"),
    ("aboutGym", "Раздел «О зале»", "О зале", "Зал туралы"),
]
TEXT_KEYS = {k for k, *_ in TEXTS}

_HEX = re.compile(r"^#[0-9A-Fa-f]{6}$")


def valid_hex(v: str) -> bool:
    return bool(_HEX.match(v or ""))


def _clean_slots(raw: Any) -> dict[str, str]:
    if not isinstance(raw, dict):
        return {}
    return {k: v for k, v in raw.items() if k in SLOT_KEYS and isinstance(v, str) and v}


def _clean_strings(raw: Any) -> dict[str, dict[str, str]]:
    out: dict[str, dict[str, str]] = {}
    if not isinstance(raw, dict):
        return out
    for k, v in raw.items():
        if k in TEXT_KEYS and isinstance(v, dict):
            vals = {lang: str(v.get(lang) or "").strip() for lang in ("ru", "kk")}
            vals = {lang: t for lang, t in vals.items() if t}
            if vals:
                out[k] = vals
    return out


async def build(session: AsyncSession) -> dict[str, Any]:
    cfg = await app_settings.get_all(session)
    accent = cfg["brand_accent"] if valid_hex(cfg["brand_accent"]) else DEFAULT_ACCENT
    phones = [p for p in cfg["phones"] if p] if isinstance(cfg["phones"], list) else []
    hours = cfg["work_hours"] if isinstance(cfg["work_hours"], list) and len(cfg["work_hours"]) == 7 else [""] * 7
    doc: dict[str, Any] = {
        "brand": {"name": cfg["gym_name"], "logo_url": cfg["logo_url"] or None, "accent": accent.upper(),
                  "palette": brand_palette(accent)},
        "contacts": {
            "address": cfg["address"], "address_kk": cfg["address_kk"], "map_url": cfg["map_url"],
            "lat": cfg["geo_lat"], "lng": cfg["geo_lng"], "phones": phones, "whatsapp": cfg["whatsapp"],
            "instagram": cfg["instagram"], "telegram": cfg["telegram"],
        },
        "hours": {"days": hours, "note": cfg["work_hours_note"]},
        "legal": {k: cfg[k] for k in ("legal_form", "legal_name", "bin", "bank_name", "iban", "bik", "legal_address")},
        "texts": {k: cfg[k] for k in ("about_text", "about_text_kk", "rules_text", "rules_text_kk", "offer_text",
                                      "offer_text_kk", "privacy_text", "privacy_text_kk", "terms_text",
                                      "terms_text_kk")},
        "slots": _clean_slots(cfg["photo_slots"]),
        "strings": _clean_strings(cfg["app_strings"]),
        "ai": {"enabled": bool(cfg["ai_enabled"]) and provider.is_configured(),
               "price_monthly": int(cfg["ai_price_monthly"]), "price_yearly": int(cfg["ai_price_yearly"])},
        "app": {"min_version": str(cfg["min_app_version"] or ""), "min_staff_version": str(cfg["min_staff_version"] or ""),
                "update_url": {"android": str(cfg["update_url_android"] or ""), "ios": str(cfg["update_url_ios"] or "")},
                "legal_version": legal.LEGAL_VERSION},
        "booking_cancel_hours": cfg["booking_cancel_hours"], "weekly_streak_norm": cfg["weekly_streak_norm"],
        "refresh_minutes": int(cfg["config_refresh_minutes"]),
    }
    doc["version"] = version_of(doc)
    return doc


def version_of(doc: dict[str, Any]) -> str:
    raw = json.dumps({k: v for k, v in doc.items() if k != "version"}, sort_keys=True, ensure_ascii=False)
    return hashlib.sha256(raw.encode()).hexdigest()[:16]


def legacy_config(doc: dict[str, Any]) -> dict[str, Any]:
    """Старый `GET /config` (до s9) — для уже установленных сборок; поля берутся из нового документа."""
    c = doc["contacts"]
    return {
        "gym_name": doc["brand"]["name"], "logo_url": doc["brand"]["logo_url"] or "",
        "color_primary": doc["brand"]["accent"], "color_accent": doc["brand"]["accent"], "color_bg": "#000000",
        "contact_phone": c["phones"][0] if c["phones"] else "", "contact_address": c["address"],
        "contact_instagram": c["instagram"], "about_text": doc["texts"]["about_text"],
        "booking_cancel_hours": doc["booking_cancel_hours"], "ai_enabled": doc["ai"]["enabled"],
        "weekly_streak_norm": doc["weekly_streak_norm"], "version": doc["version"],
    }


# ---------- шаблоны уведомлений ----------
# (kind, где, заголовок по умолчанию, текст по умолчанию, доступные подстановки)
NOTIF_TEMPLATES: list[tuple[str, str, str, str, str]] = [
    ("low_visits", "Осталось мало посещений", "Осталось мало посещений", "По абонементу «{plan}» осталось {left} посещ.",
     "{plan} {left}"),
    ("ending", "Абонемент скоро закончится", "Абонемент скоро закончится", "«{plan}»: осталось дней — {days}",
     "{plan} {days}"),
    ("expired", "Абонемент закончился", "Абонемент закончился",
     "«{plan}» закончился. Продлите, чтобы продолжить тренировки", "{plan}"),
    ("class", "За N часов до записанной тренировки", "Скоро тренировка", "Начало в {time}", "{time} {section}"),
    ("inactive", "«Давно не был»", "Мы скучаем!", "Ты не был в зале уже {days} дн. Самое время вернуться", "{days}"),
    ("cancellation", "Занятие отменено", "Занятие отменено", "{section}, {date} в {time} — занятие отменено{reason}",
     "{section} {date} {time} {reason}"),
    ("schedule_change", "Занятие изменено на дату", "Изменение в расписании",
     "{section}, {date}: {change}", "{section} {date} {change}"),
    ("schedule", "Изменение недельного расписания", "Изменение расписания", "{section}: {slot}", "{section} {slot}"),
    # s18: поздравление (только поздравление, без скидки — решение заказчика 11.10) и посещения детей
    ("birthday", "День рождения клиента (утром, пуш и карточка на главной)", "С днём рождения, {name}! 🎉",
     "Команда {gym} поздравляет тебя! Здоровья, сил и новых побед — на ринге и в жизни.", "{name} {age} {gym}"),
    ("birthday_child", "День рождения ребёнка (родителю)", "Сегодня день рождения у {name}! 🎉",
     "Команда {gym} поздравляет {name} и желает здоровья, смелости и новых побед. Ждём на тренировке!",
     "{name} {age} {gym}"),
    ("child_visit", "Ребёнок отметился на тренировке (родителю)", "{name} на тренировке",
     "{section}, отметка в {time}. Осталось посещений: {left}", "{name} {section} {time} {left}"),
]
NOTIF_KINDS = {k for k, *_ in NOTIF_TEMPLATES}
# казахские тексты по умолчанию (пусто — русский); зал может задать свои в «Шаблонах уведомлений»
NOTIF_KK: dict[str, tuple[str, str]] = {
    "low_visits": ("Сабақ аз қалды", "«{plan}» абонементі бойынша {left} сабақ қалды"),
    "ending": ("Абонемент жақында бітеді", "«{plan}»: қалған күн — {days}"),
    "expired": ("Абонемент бітті", "«{plan}» бітті. Жаттығуды жалғастыру үшін ұзартыңыз"),
    "class": ("Жаттығу жақында", "Басталуы {time}"),
    "inactive": ("Сені сағындық!", "Залда {days} күн болмадың. Қайту уақыты келді"),
    "birthday": ("Туған күніңмен, {name}! 🎉",
                 "{gym} командасы құттықтайды! Денсаулық, күш және рингте де, өмірде де жаңа жеңістер."),
    "birthday_child": ("Бүгін {name} туған күні! 🎉",
                       "{gym} командасы {name} құттықтап, денсаулық, батылдық және жаңа жеңістер тілейді. Жаттығуда күтеміз!"),
    "child_visit": ("{name} жаттығуда", "{section}, белгі {time}. Қалған сабақ: {left}"),
}


class _SafeDict(dict):
    def __missing__(self, key):  # опечатка в шаблоне не должна ронять рассылку
        return "{" + key + "}"


def notif_text(cfg: dict[str, Any], kind: str, *, lang: str = "ru", **values: Any) -> tuple[str, str]:
    """Заголовок и текст уведомления по шаблону из админки (или по умолчанию). lang=kk — казахский шаблон,
    если он есть (свой из админки → встроенный казахский → русский)."""
    default = next((t for t in NOTIF_TEMPLATES if t[0] == kind), None)
    title, body = (default[2], default[3]) if default else ("", "")
    custom = (cfg.get("notif_templates") or {}).get(kind) or {}
    title = (custom.get("title") or "").strip() or title
    body = (custom.get("body") or "").strip() or body
    if lang == "kk":
        kk_t, kk_b = NOTIF_KK.get(kind, ("", ""))
        title = (custom.get("title_kk") or "").strip() or kk_t or title
        body = (custom.get("body_kk") or "").strip() or kk_b or body
    values.setdefault("gym", cfg.get("gym_name") or "")
    vals = _SafeDict({k: "" if v is None else str(v) for k, v in values.items()})

    def fmt(t: str) -> str:
        try:
            return t.format_map(vals)
        except (ValueError, IndexError):  # «{» без пары в тексте из админки — этот текст отдаём как есть
            return t
    return fmt(title), fmt(body)


# ---------- палитра от фирменного акцента ----------
# Для лайма по умолчанию — ровно утверждённый набор (STYLE_GUIDE §1). Для любого другого акцента — мягкий
# аналоговый градиент: светлее и чуть «теплее» слева, глубже справа (сдвиги лайма ±30° по тону для красного
# или синего дают кислотные пары, поэтому тон сдвигаем меньше). Шапка главной — тот же тон, очень тёмный.
# Палитру считает только сервер и отдаёт в /app/config (brand.palette): приложение не дублирует формулу.
DEFAULT_PALETTE = {"accent": "#51D33A", "grad_a": "#98DE1E", "grad_b": "#05C754", "stroke": "#87A04D",
                   "on_accent": "#001D00", "hero_top": "#1A4210", "hero_mid": "#0C220C"}


def _hsl(hex_: str) -> tuple[float, float, float]:
    r, g, b = (int(hex_[i:i + 2], 16) / 255 for i in (1, 3, 5))
    mx, mn = max(r, g, b), min(r, g, b)
    light = (mx + mn) / 2
    if mx == mn:
        return 0.0, 0.0, light * 100
    d = mx - mn
    sat = d / (2 - mx - mn) if light > 0.5 else d / (mx + mn)
    if mx == r:
        hue = ((g - b) / d) % 6
    elif mx == g:
        hue = (b - r) / d + 2
    else:
        hue = (r - g) / d + 4
    return hue * 60, sat * 100, light * 100


def _hex(h: float, s: float, l: float) -> str:  # noqa: E741
    h, s, l = h % 360, max(0.0, min(100.0, s)) / 100, max(0.0, min(100.0, l)) / 100  # noqa: E741
    c = (1 - abs(2 * l - 1)) * s
    x = c * (1 - abs((h / 60) % 2 - 1))
    m = l - c / 2
    r, g, b = [(c, x, 0), (x, c, 0), (0, c, x), (0, x, c), (x, 0, c), (c, 0, x)][int(h // 60) % 6]
    # floor(v + .5): одинаковое округление в Python и Dart (у round() в Python «банковское»)
    return "#" + "".join(f"{int((v + m) * 255 + 0.5):02X}" for v in (r, g, b))


def _luminance(hex_: str) -> float:
    def ch(v: float) -> float:
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(int(hex_[i:i + 2], 16) / 255) for i in (1, 3, 5))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def brand_palette(accent: str) -> dict[str, str]:
    accent = accent.upper() if valid_hex(accent) else DEFAULT_ACCENT
    if accent == DEFAULT_ACCENT:
        return dict(DEFAULT_PALETTE)
    h, s, l = _hsl(accent)  # noqa: E741
    return {
        "accent": accent,
        "grad_a": _hex(h - 12, s + 10, l + 6),
        "grad_b": _hex(h + 14, s + 15, l - 10),
        "stroke": _hex(h - 10, s - 25, l - 4),
        # тёмный акцент → белый текст на кнопке, иначе почти чёрный в тон акцента
        "on_accent": "#FFFFFF" if _luminance(accent) < 0.18 else _hex(h + 9, 100, 5.7),
        "hero_top": _hex(h - 3, s * 0.96, 16.1),
        "hero_mid": _hex(h + 9, s * 0.75, 9.0),
    }
