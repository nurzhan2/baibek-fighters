"""Публичный сайт зала (s16): одна длинная страница ru/kk, юр. документы, заявка на пробное, SEO-файлы.

Рендер на сервере (Jinja) + ~4 КБ своего JS — без фреймворков: страница лёгкая и быстрая на телефоне.
Все данные — из CMS (s9) через services.site; сайт ничего не дублирует."""
import hashlib
import hmac
import io
import json
import logging
import time
from pathlib import Path

from fastapi import APIRouter, Depends, Request
from fastapi.responses import FileResponse, HTMLResponse, JSONResponse, PlainTextResponse, RedirectResponse, Response
from fastapi.templating import Jinja2Templates
from markupsafe import Markup
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.db import get_session
from app.deps import api_error
from app.models import Section
from app.services import app_settings, legal, ratelimit, site, trials
from app.site.i18n import MONTHS, WEEKDAYS_FULL, WEEKDAYS_SHORT, tr
from app.timeutil import local_today

log = logging.getLogger("site")
BASE = Path(__file__).resolve().parent
STATIC_DIR = BASE / "static"
router = APIRouter(include_in_schema=False)
templates = Jinja2Templates(directory=BASE / "templates")
templates.env.trim_blocks = templates.env.lstrip_blocks = True  # без пустых строк от {% %} — HTML легче

# версия статики для кэша браузера: меняется вместе с содержимым css/js (без ручного «?v=»)
_ASSET_VERSION = hashlib.sha1(b"".join((STATIC_DIR / f).read_bytes() for f in ("site.css", "site.js"))).hexdigest()[:10]

LEGAL_SLUGS = ("privacy", "terms", "offer")
TRIAL_MIN_SECONDS = 2  # быстрее человек форму не заполнит — это бот
TRIAL_IP_LIMIT = (5, 3600)  # заявок с одного IP в час
TRIAL_PHONE_LIMIT = (3, 86400)  # заявок на один номер в сутки


def _base_url(request: Request) -> str:
    """Абсолютный адрес сайта для OG, sitemap и canonical: в проде — PUBLIC_BASE_URL, в разработке — адрес запроса."""
    if settings.is_dev:
        return str(request.base_url).rstrip("/")
    return settings.public_base_url.rstrip("/")


def _abs(base: str, url: str) -> str:
    return url if url.startswith(("http://", "https://")) else base + url


def _form_token() -> str:
    ts = str(int(time.time()))
    sig = hmac.new(settings.admin_session_secret.encode(), ts.encode(), hashlib.sha256).hexdigest()[:16]
    return f"{ts}.{sig}"


def _form_age(token: str) -> float | None:
    """Сколько секунд назад отрисована форма; None — подпись не сошлась (форму не загружали с сайта)."""
    try:
        ts, sig = token.split(".", 1)
        good = hmac.new(settings.admin_session_secret.encode(), ts.encode(), hashlib.sha256).hexdigest()[:16]
        if not hmac.compare_digest(sig, good):
            return None
        return time.time() - int(ts)
    except (ValueError, AttributeError):
        return None


def _date_label(d, lang: str) -> str:
    return f"{d.day} {MONTHS[lang][d.month - 1]}"


def _common(request: Request, lang: str, cfg: dict, palette: dict) -> dict:
    other = "ru" if lang == "kk" else "kk"
    return {
        "request": request, "lang": lang, "other_lang": other, "_": tr(lang), "cfg": cfg, "palette": palette,
        "v": _ASSET_VERSION, "static": site.STATIC, "home": "/kk" if lang == "kk" else "/",
        "year": local_today().year, "base": _base_url(request),
    }


async def _render_home(request: Request, session: AsyncSession, lang: str) -> HTMLResponse:
    data = await site.build(session, lang)
    base = _base_url(request)
    ctx = _common(request, lang, data.cfg, data.palette)
    status = request.query_params.get("trial", "")
    ctx.update({
        "d": data, "wd_short": WEEKDAYS_SHORT[lang], "wd_full": WEEKDAYS_FULL[lang],
        "date_label": lambda d: _date_label(d, lang), "trial_times": site.TRIAL_TIMES, "form_token": _form_token(),
        "trial_status": status if status in ("ok", "err_name", "err_phone", "err_consent", "err_rate", "err_generic")
        else "",
        "description": site.description(data, lang), "og_image": _abs(base, data.hero if data.cfg.get("site_photos", {})
                                                                      .get("site_hero") else f"{site.STATIC}/img/og.jpg"),
        "canonical": base + ("/kk" if lang == "kk" else "/"),
        "jsonld": Markup(json.dumps(site.schema_org(data, base, lang), ensure_ascii=False).replace("</", "<\\/")),
    })
    return templates.TemplateResponse(request, "index.html", ctx, headers={"Cache-Control": "no-cache"})


@router.get("/")
async def home_ru(request: Request, session: AsyncSession = Depends(get_session)):
    return await _render_home(request, session, "ru")


@router.get("/kk")
async def home_kk(request: Request, session: AsyncSession = Depends(get_session)):
    return await _render_home(request, session, "kk")


# ---------- заявка на пробное ----------
def _trial_reply(request: Request, lang: str, code: str, status: int = 422):
    """fetch из site.js получает JSON; без JS — обычный POST, отвечаем редиректом обратно к форме."""
    if request.headers.get("x-requested-with") == "fetch":
        if code == "ok":  # и настоящая заявка, и отброшенный спам — одинаковый ответ, чтобы бот не отличил
            return JSONResponse({"ok": True}, status_code=201)
        return JSONResponse({"ok": False, "error": {"code": code, "message": tr(lang)(code)}}, status_code=status)
    home = "/kk" if lang == "kk" else "/"
    return RedirectResponse(f"{home}?trial={code}#trial", status_code=303)


@router.post("/trial")
async def trial_submit(request: Request, session: AsyncSession = Depends(get_session)):
    form = await request.form()
    get = lambda k, n=200: str(form.get(k, "") or "").strip()[:n]  # noqa: E731
    lang = "kk" if get("lang", 4) == "kk" else "ru"
    # ловушки для ботов: скрытое поле заполнено или форма отправлена мгновенно / не с нашей страницы.
    # Боту отвечаем «успехом», чтобы он не подбирал обход, но заявку не создаём
    age = _form_age(get("ts", 40))
    if get("website", 200) or age is None or age < TRIAL_MIN_SECONDS:
        log.info("заявка с сайта отброшена как спам (honeypot=%s, age=%s)", bool(get("website")), age)
        return _trial_reply(request, lang, "ok")
    name = " ".join(get("name", 120).split())
    if not name:
        return _trial_reply(request, lang, "err_name", 422)
    try:
        from app.routers.auth import normalize_phone
        phone = normalize_phone(get("phone", 32))
    except Exception:  # noqa: BLE001 — api_error 422 из нормализации
        return _trial_reply(request, lang, "err_phone", 422)
    if form.get("consent") not in ("on", "1", "true", "yes"):
        return _trial_reply(request, lang, "err_consent", 422)
    if settings.rate_limit_on:
        ip = request.client.host if request.client else "?"
        keys = ((f"site_trial:{ip}", TRIAL_IP_LIMIT), (f"site_trial_phone:{phone}", TRIAL_PHONE_LIMIT))
        # сначала проверяем оба лимита, потом засчитываем: отказ по номеру не съедает лимит адреса
        if any(ratelimit.blocked(k, *lim) for k, lim in keys):
            return _trial_reply(request, lang, "err_rate", 429)
        for k, lim in keys:
            ratelimit.hit(k, *lim)
    section_id = None
    raw_sec = get("section_id", 12)
    if raw_sec.isdigit():
        sec = (await session.execute(select(Section).where(Section.id == int(raw_sec), Section.active.is_(True))))\
            .scalar_one_or_none()
        section_id = sec.id if sec else None
    when = site.TRIAL_TIMES.get(get("time", 16), ("", ""))[0]
    await trials.create(session, name=name, phone=phone, section_id=section_id, source="site", preferred_time=when,
                        comment=get("comment", 300), lang=lang, consent=True)
    return _trial_reply(request, lang, "ok")


# ---------- юридические документы (s15) в оформлении сайта ----------
SUBSCRIPTION_TERMS = {
    "ru": """<h2>Подписка ИИ-помощника</h2>
<p>Подписка оформляется через App Store или Google Play: ежемесячная ({m}) или годовая ({y}). Оплата списывается с вашей
учётной записи стора при подтверждении покупки. Подписка продлевается автоматически, если не отключить автопродление
минимум за 24 часа до конца периода. Управлять подпиской и отменить её можно в настройках аккаунта App Store / Google Play.
Возврат средств — по правилам магазина.</p>""",
    "kk": """<h2>ЖИ-көмекшіге жазылым</h2>
<p>Жазылым App Store немесе Google Play арқылы рәсімделеді: айлық ({m}) немесе жылдық ({y}). Төлем сатып алуды растаған кезде
сіздің дүкен тіркелгіңізден алынады. Кезең аяқталғанға дейін кемінде 24 сағат бұрын автоұзартуды өшірмесеңіз, жазылым автоматты
түрде ұзартылады. Жазылымды App Store / Google Play тіркелгі параметрлерінен басқаруға және бас тартуға болады.
Қаражатты қайтару — дүкен ережелері бойынша.</p>""",
}


@router.get("/legal/{slug}")
async def legal_doc(slug: str, request: Request, session: AsyncSession = Depends(get_session)):
    if slug not in legal.DOCS:
        raise api_error(404, "not_found", "Документ не найден")
    cfg = await app_settings.get_all(session)
    lang = "kk" if request.query_params.get("lang") == "kk" else "ru"
    title = legal.DOCS[slug][3 if lang == "kk" else 2]
    body = legal.to_html(legal.render_text(slug, cfg, lang))
    if slug == "offer":
        body += SUBSCRIPTION_TERMS[lang].format(m=site.money(cfg["ai_price_monthly"]), y=site.money(cfg["ai_price_yearly"]))
    from app.services.app_config import brand_palette
    ctx = _common(request, lang, cfg, brand_palette(cfg.get("brand_accent") or ""))
    base = _base_url(request)
    ctx.update({"title": title, "body": Markup(body), "slug": slug, "legal_date": legal.LEGAL_DATE,
                "canonical": f"{base}/legal/{slug}" + ("?lang=kk" if lang == "kk" else ""),
                "lang_href": f"/legal/{slug}" + ("" if lang == "kk" else "?lang=kk"),
                "alt_ru": f"{base}/legal/{slug}", "alt_kk": f"{base}/legal/{slug}?lang=kk",
                "og_image": _abs(base, f"{site.STATIC}/img/og.jpg"), "description": title + " — " + (cfg.get("gym_name") or "")})
    return templates.TemplateResponse(request, "doc.html", ctx)


GIFT_TEXT = {
    "ru": {"title": "Вам подарок!", "from": "От", "plan": "Абонемент", "code": "Код подарка",
           "how": "Установите приложение зала, войдите по номеру телефона и откройте «Тарифы → Активировать подарок». "
                  "Введите код — абонемент начнётся со дня активации.",
           "until": "Активировать до", "redeemed": "Этот подарок уже активирован.",
           "expired": "Срок активации подарка истёк — обратитесь в зал.", "missing": "Подарок не найден"},
    "kk": {"title": "Сізге сыйлық!", "from": "Кімнен", "plan": "Абонемент", "code": "Сыйлық коды",
           "how": "Зал қосымшасын орнатып, телефон нөмірі арқылы кіріңіз де, «Тарифтер → Сыйлықты белсендіру» бөлімін ашыңыз. "
                  "Кодты енгізіңіз — абонемент белсендірілген күннен басталады.",
           "until": "Белсендіру мерзімі", "redeemed": "Бұл сыйлық белсендірілген.",
           "expired": "Сыйлықты белсендіру мерзімі өтті — залға хабарласыңыз.", "missing": "Сыйлық табылмады"},
}


@router.get("/gift/{code}")
async def gift_page(code: str, request: Request, session: AsyncSession = Depends(get_session)):
    """Ссылка из «Подарить абонемент» (s18): открытка для получателя — что подарили и как активировать в приложении.
    Телефон получателя и сумму не показываем; страница не индексируется."""
    from html import escape

    from app.models import Gift
    from app.services import gifts as gifts_svc
    from app.services.app_config import brand_palette
    lang = "kk" if request.query_params.get("lang") == "kk" else "ru"
    t = GIFT_TEXT[lang]
    g = (await session.execute(select(Gift).where(Gift.code == gifts_svc.normalize(code)))).scalar_one_or_none()
    if g is None or g.status in ("pending", "cancelled"):
        return not_found_page(request)
    cfg = await app_settings.get_all(session)
    status = gifts_svc.effective_status(g)
    who = await gifts_svc.buyer_name(session, g)
    parts = [f"<p><b>{t['plan']}:</b> {escape(g.plan_name)}</p>"]
    if who:
        parts.append(f"<p><b>{t['from']}:</b> {escape(who)}</p>")
    if g.message:
        parts.append(f"<blockquote>{escape(g.message)}</blockquote>")
    if status == "active":
        parts.append(f"<p>{t['code']}:</p><p class=\"display h2\" style=\"letter-spacing:2px\">{escape(g.code)}</p>")
        parts.append(f"<p>{t['how']}</p><p class=\"sub small\">{t['until']} {g.expires_on:%d.%m.%Y}</p>")
        stores = [(u, n) for u, n in ((cfg.get("site_app_store_url") or cfg.get("update_url_ios"), "App Store"),
                                      (cfg.get("site_google_play_url") or cfg.get("update_url_android"), "Google Play")) if u]
        if stores:
            parts.append("<p>" + " ".join(f'<a class="btn cta" href="{escape(u)}" rel="noopener">{n}</a>' for u, n in stores) + "</p>")
    else:
        parts.append(f"<p>{t['redeemed'] if status == 'redeemed' else t['expired']}</p>")
    ctx = _common(request, lang, cfg, brand_palette(cfg.get("brand_accent") or ""))
    ctx.update({"title": t["title"], "body": Markup("".join(parts)), "slug": "", "legal_date": "", "canonical": "",
                "lang_href": f"/gift/{g.code}" + ("" if lang == "kk" else "?lang=kk"), "alt_ru": "", "alt_kk": "",
                "og_image": "", "description": t["title"], "is_404": False})
    return templates.TemplateResponse(request, "doc.html", ctx, headers={"X-Robots-Tag": "noindex", "Cache-Control": "no-store"})


def _short_redirect(slug: str):
    async def go(request: Request):
        lang = "?lang=kk" if request.query_params.get("lang") == "kk" else ""
        return RedirectResponse(f"/legal/{slug}{lang}", status_code=307)
    return go


# короткие адреса для карточек в сторах и подвала сайта
for _slug in LEGAL_SLUGS:
    router.add_api_route(f"/{_slug}", _short_redirect(_slug), methods=["GET"])


# ---------- SEO и иконки ----------
@router.get("/robots.txt")
async def robots(request: Request):
    base = _base_url(request)
    body = ("User-agent: *\nAllow: /\nDisallow: /admin\nDisallow: /api/\nDisallow: /trial\nDisallow: /webhooks/\n"
            f"\nSitemap: {base}/sitemap.xml\n")
    return PlainTextResponse(body, headers={"Cache-Control": "public, max-age=3600"})


@router.get("/sitemap.xml")
async def sitemap(request: Request):
    base = _base_url(request)
    today = local_today().isoformat()
    urls = [("/", "/kk", "1.0")] + [(f"/legal/{s}", f"/legal/{s}?lang=kk", "0.3") for s in LEGAL_SLUGS]
    items = []
    for ru, kk, prio in urls:
        for loc in (ru, kk):
            items.append(
                f"<url><loc>{base}{loc}</loc><lastmod>{today}</lastmod><priority>{prio}</priority>"
                f'<xhtml:link rel="alternate" hreflang="ru" href="{base}{ru}"/>'
                f'<xhtml:link rel="alternate" hreflang="kk" href="{base}{kk}"/></url>'.replace("&", "&amp;"))
    xml = ('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" '
           'xmlns:xhtml="http://www.w3.org/1999/xhtml">\n' + "\n".join(items) + "\n</urlset>\n")
    return Response(xml, media_type="application/xml", headers={"Cache-Control": "public, max-age=3600"})


_icon_cache: dict[tuple[str, str], bytes] = {}


def _logo_icon(logo_url: str, kind: str) -> bytes | None:
    """Иконка из загруженного лого (растровое WebP в /uploads/branding). SVG-лого браузеры берут напрямую."""
    from PIL import Image
    from app.services.uploads import upload_root
    if not logo_url.startswith("/uploads/") or logo_url.lower().endswith(".svg"):
        return None
    key = (logo_url, kind)
    if key in _icon_cache:
        return _icon_cache[key]
    path = upload_root() / logo_url.removeprefix("/uploads/")
    try:
        img = Image.open(path).convert("RGBA")
    except OSError:
        return None
    # лого на прозрачном фоне кладём на фон приложения, иначе на iOS вокруг будет белое
    side = max(img.size)
    square = Image.new("RGBA", (side, side), (10, 10, 10, 255))
    square.alpha_composite(img, ((side - img.width) // 2, (side - img.height) // 2))
    out = io.BytesIO()
    if kind == "ico":
        square.save(out, "ICO", sizes=[(16, 16), (32, 32), (48, 48)])
    else:
        square.resize((180, 180), Image.LANCZOS).save(out, "PNG", optimize=True)
    if len(_icon_cache) > 20:
        _icon_cache.clear()
    _icon_cache[key] = out.getvalue()
    return _icon_cache[key]


async def _icon(session: AsyncSession, kind: str, fallback: str, media: str):
    logo = (await app_settings.get(session, "logo_url")) or ""
    data = _logo_icon(logo, kind) if logo else None
    headers = {"Cache-Control": "public, max-age=86400"}
    if data:
        return Response(data, media_type=media, headers=headers)
    return FileResponse(STATIC_DIR / "img" / fallback, media_type=media, headers=headers)


@router.get("/favicon.ico")
async def favicon(session: AsyncSession = Depends(get_session)):
    return await _icon(session, "ico", "favicon.ico", "image/x-icon")


@router.get("/apple-touch-icon.png")
async def apple_touch_icon(session: AsyncSession = Depends(get_session)):
    return await _icon(session, "png", "apple-touch-icon.png", "image/png")


def not_found_page(request: Request) -> HTMLResponse:
    """404 для браузера на публичных адресах — страница сайта, а не JSON."""
    lang = "kk" if request.url.path.startswith("/kk") or request.query_params.get("lang") == "kk" else "ru"
    from app.services.app_config import DEFAULT_PALETTE
    ctx = _common(request, lang, {"gym_name": "BAIBEK FIGHTERS", "logo_url": ""}, dict(DEFAULT_PALETTE))
    ctx.update({"title": tr(lang)("not_found"), "body": "", "slug": "", "legal_date": "", "canonical": "",
                "lang_href": "", "alt_ru": "", "alt_kk": "", "og_image": "", "description": "", "is_404": True})
    return templates.TemplateResponse(request, "doc.html", ctx, status_code=404)


def wants_site_page(request: Request) -> bool:
    path = request.url.path
    if path.startswith(("/api", "/admin", "/webhooks", "/uploads", "/static", "/health")):
        return False
    return request.method == "GET" and "text/html" in request.headers.get("accept", "")

