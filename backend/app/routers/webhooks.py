"""Серверные уведомления сторов о подписке ИИ + публичные страницы условий (ссылки нужны Apple/Google в карточке и пейволле).
Подписки не доверяют содержимому уведомлений: Google — только purchase token, состояние перечитываем из Play API;
Apple — подпись JWS проверяется цепочкой до корня Apple."""
import base64
import hmac
import json
import logging
from html import escape

from fastapi import APIRouter, Depends, Query, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.db import get_session
from app.deps import api_error
from app.services import app_settings, legal
from app.services.iap import subscription
from app.services.iap.types import IapError

log = logging.getLogger("iap")
router = APIRouter(tags=["webhooks"])


def _fail(e: IapError):
    return api_error(e.status, e.code, e.message)


@router.post("/webhooks/google-play")
async def google_play(request: Request, token: str = Query(""), session: AsyncSession = Depends(get_session)):
    """Pub/Sub push (RTDN). Секрет в URL: `?token=IAP_WEBHOOK_TOKEN` — чужие запросы отбрасываем."""
    if not settings.iap_webhook_token or not hmac.compare_digest(token.encode(), settings.iap_webhook_token.encode()):
        raise api_error(401, "unauthorized", "Неверный токен")
    try:
        envelope = await request.json()
        message = envelope["message"]
        payload = json.loads(base64.b64decode(message["data"]))
    except (ValueError, KeyError, TypeError) as e:
        raise api_error(400, "bad_request", "Некорректное уведомление") from e
    if not isinstance(payload, dict) or payload.get("packageName", settings.google_play_package) != settings.google_play_package:
        return {"ok": True, "result": "ignored"}
    try:
        result = await subscription.handle_google(session, str(message.get("messageId") or ""), payload)
    except IapError as e:
        # 5xx заставляет Pub/Sub повторить доставку (стор временно недоступен); остальное — не повторяем
        if e.status >= 500:
            raise _fail(e)
        log.warning("google webhook rejected: %s", e.code)
        return {"ok": True, "result": e.code}
    return {"ok": True, "result": result}


@router.post("/webhooks/app-store")
async def app_store(request: Request, session: AsyncSession = Depends(get_session)):
    """App Store Server Notifications v2: `{"signedPayload": "<JWS>"}`. Подпись проверяет сам обработчик."""
    try:
        signed = (await request.json())["signedPayload"]
    except (ValueError, KeyError, TypeError) as e:
        raise api_error(400, "bad_request", "Некорректное уведомление") from e
    try:
        result = await subscription.handle_apple(session, signed)
    except IapError as e:
        if e.status >= 500:
            raise _fail(e)
        raise api_error(401 if e.code == "iap_invalid" else e.status, e.code, e.message)
    return {"ok": True, "result": result}


# ---------- публичные условия (ссылки нужны Apple/Google в карточке и пейволле) ----------
PAGE = """<!doctype html><html lang="{lang}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title} — {gym}</title><style>body{{background:#0b0b0b;color:#eee;font:16px/1.55 system-ui,sans-serif;max-width:720px;margin:0 auto;padding:24px}}
h1{{font-size:22px;text-transform:uppercase;letter-spacing:.04em}}h2{{font-size:18px;margin-top:24px}}a{{color:#51d33a}}
.lang{{float:right;font-size:14px}}</style></head>
<body><div class="lang"><a href="?lang=ru">RU</a> · <a href="?lang=kk">KK</a></div><h1>{title}</h1>{body}<p style="color:#888;margin-top:32px">{gym}</p></body></html>"""

SUBSCRIPTION_TERMS = {
    "ru": """<h2>Подписка ИИ-помощника</h2>
<p>Подписка оформляется через App Store или Google Play: ежемесячная ({m} ₸) или годовая ({y} ₸). Оплата списывается с вашей
учётной записи стора при подтверждении покупки. Подписка продлевается автоматически, если не отключить автопродление
минимум за 24 часа до конца периода. Управлять подпиской и отменить её можно в настройках аккаунта App Store / Google Play.
Возврат средств — по правилам магазина.</p>""",
    "kk": """<h2>ЖИ-көмекшіге жазылым</h2>
<p>Жазылым App Store немесе Google Play арқылы рәсімделеді: айлық ({m} ₸) немесе жылдық ({y} ₸). Төлем сатып алуды растаған кезде
сіздің дүкен тіркелгіңізден алынады. Кезең аяқталғанға дейін кемінде 24 сағат бұрын автоұзартуды өшірмесеңіз, жазылым автоматты
түрде ұзартылады. Жазылымды App Store / Google Play тіркелгі параметрлерінен басқаруға және бас тартуға болады.
Қаражатты қайтару — дүкен ережелері бойынша.</p>""",
}


async def legal_page(session: AsyncSession, slug: str, request: Request) -> HTMLResponse:
    cfg = await app_settings.get_all(session)
    lang = "kk" if request.query_params.get("lang") == "kk" else "ru"
    title = legal.DOCS[slug][3 if lang == "kk" else 2]
    body = legal.to_html(legal.render_text(slug, cfg, lang))
    if slug == "offer":
        fmt = lambda v: f"{int(v):,}".replace(",", " ")
        body += SUBSCRIPTION_TERMS[lang].format(m=fmt(cfg["ai_price_monthly"]), y=fmt(cfg["ai_price_yearly"]))
    return HTMLResponse(PAGE.format(lang=lang, title=title, body=body, gym=escape(cfg.get("gym_name") or "")))


@router.get("/legal/{slug}", include_in_schema=False)
async def legal_doc(slug: str, request: Request, session: AsyncSession = Depends(get_session)):
    if slug not in legal.DOCS:
        raise api_error(404, "not_found", "Документ не найден")
    return await legal_page(session, slug, request)


# короткие адреса для карточек в сторах и сайта
def _short_redirect(slug: str):
    async def go(request: Request):
        lang = "?lang=kk" if request.query_params.get("lang") == "kk" else ""
        return RedirectResponse(f"/legal/{slug}{lang}", status_code=307)
    return go


for _slug in ("privacy", "terms", "offer"):
    router.add_api_route(f"/{_slug}", _short_redirect(_slug), methods=["GET"], include_in_schema=False)
