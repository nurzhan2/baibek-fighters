import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import HTMLResponse, JSONResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy.exc import DBAPIError
from starlette.datastructures import MutableHeaders
from starlette.exceptions import HTTPException as StarletteHTTPException
from starlette.middleware.sessions import SessionMiddleware

from app.admin.common import BASE as ADMIN_BASE, templates as admin_templates
from app.admin.routes import router as admin_router
from app.config import settings
from app.routers import activity, ai, auth, billing, bookings, content, gifts, me, schedule, staff, tournaments, webhooks
from app.observability import setup_logging, setup_sentry
from app.scheduler import create_scheduler
from app.site import routes as site_routes
from app.services.app_config import brand_palette
from app.services.memberships import DomainError
from app.services.uploads import upload_root

setup_logging()
setup_sentry()

# в проде не стартуем с дефолтными секретами и dev-кодом OTP
if not settings.is_dev:
    _bad = settings.insecure_defaults()
    if _bad:
        raise RuntimeError(f"APP_ENV={settings.app_env}: задайте надёжные секреты в .env: {', '.join(_bad)} (>= 32 символов)")


if not settings.is_dev and settings.payment_provider == "mock":
    logging.getLogger("startup").warning(
        "PAYMENT_PROVIDER=mock в проде: онлайн-покупка в приложении будет БЕСПЛАТНОЙ. Задайте kaspi/freedompay")


@asynccontextmanager
async def lifespan(app: FastAPI):
    sched = create_scheduler() if settings.scheduler_enabled else None
    if sched:
        sched.start()
    yield
    if sched:
        sched.shutdown(wait=False)


# Swagger в проде закрыт: незачем показывать схему API посторонним
_docs = {} if settings.is_dev else {"docs_url": None, "redoc_url": None, "openapi_url": None}
app = FastAPI(title="Baibek Fighters API", version="1.0", lifespan=lifespan, **_docs)
# CORS нужен веб-сборке приложения (flutter web) в dev; в проде origins задаются через CORS_ORIGINS
app.add_middleware(CORSMiddleware, allow_origins=settings.cors_origin_list, allow_methods=["*"],
                   allow_headers=["*"], allow_credentials=False)
app.add_middleware(SessionMiddleware, secret_key=settings.admin_session_secret, session_cookie="bf_admin",
                   same_site="lax", https_only=not settings.is_dev, max_age=60 * 60 * 12)


# CSP админки: скрипты и стили только свои (+ inline: шаблоны используют небольшие встроенные блоки),
# камера нужна сканеру QR (getUserMedia), картинки — свои и data:/blob:
ADMIN_CSP = ("default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; "
             "img-src 'self' data: blob:; media-src 'self' blob:; connect-src 'self'; font-src 'self' data:; "
             "frame-ancestors 'none'; base-uri 'self'; form-action 'self'; object-src 'none'")


# CSP сайта: только свои скрипты (JSON-LD — данные, не исполняется), картинки — свои и с https (лого/фото по ссылке)
SITE_CSP = ("default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; "
            "font-src 'self'; connect-src 'self'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'; "
            "object-src 'none'")


class SecurityHeadersMiddleware:
    """Чистый ASGI-middleware (а не @app.middleware("http")): BaseHTTPMiddleware на каждый запрос создаёт отдельную задачу
    и заметно съедает CPU — на нагрузочном тесте (docs/LOADTEST.md) это был лишний десяток процентов."""

    def __init__(self, app):
        self.app = app

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            return await self.app(scope, receive, send)
        path = scope["path"]

        async def send_with_headers(message):
            if message["type"] == "http.response.start":
                h = MutableHeaders(scope=message)
                h.setdefault("X-Content-Type-Options", "nosniff")
                h.setdefault("Referrer-Policy", "same-origin")
                h.setdefault("Permissions-Policy", "camera=(self), microphone=(), geolocation=(), payment=()")
                if not settings.is_dev:
                    # HTTPS обеспечивает Caddy; HSTS запрещает браузеру возвращаться на http
                    h.setdefault("Strict-Transport-Security", "max-age=31536000; includeSubDomains")
                if path.startswith("/admin"):
                    h.setdefault("X-Frame-Options", "DENY")
                    h.setdefault("Content-Security-Policy", ADMIN_CSP)
                    h.setdefault("Cache-Control", "no-store")  # страницы админки с данными клиентов не кэшируем
                if path.startswith("/static/site/"):
                    # css/js адресуются с ?v=<хеш содержимого>, картинки и шрифты меняются только с релизом
                    h.setdefault("Cache-Control", "public, max-age=604800")
                elif not path.startswith(("/admin", "/api", "/uploads", "/webhooks", "/health")):
                    h.setdefault("Content-Security-Policy", SITE_CSP)
                    h.setdefault("X-Frame-Options", "DENY")
                if path.startswith("/uploads/"):
                    # загруженный SVG-лого, открытый напрямую, не должен исполнять ничего (плюс фильтр при загрузке)
                    h.setdefault("Content-Security-Policy",
                                 "default-src 'none'; img-src 'self' data:; style-src 'unsafe-inline'; sandbox")
            await send(message)

        await self.app(scope, receive, send_with_headers)


app.add_middleware(SecurityHeadersMiddleware)


def _err(status: int, code: str, message: str, extra: dict | None = None) -> JSONResponse:
    return JSONResponse(status_code=status, content={"error": {"code": code, "message": message, **(extra or {})}})


def _admin_page_request(request: Request) -> bool:
    """Запрос страницы админки из браузера (а не fetch/JSON и не статика) — ему нужна страница, а не JSON."""
    path = request.url.path
    if not path.startswith("/admin") or path.startswith("/admin/static"):
        return False
    if request.headers.get("x-requested-with") == "fetch":
        return False
    if "application/json" in request.headers.get("content-type", ""):
        return False
    accept = request.headers.get("accept", "")
    return not ("application/json" in accept and "text/html" not in accept)


ERROR_TEXTS = {
    400: ("Неверный адрес", "В адресе страницы неверные параметры. Вернитесь назад и попробуйте ещё раз."),
    403: ("Нет доступа", "Этот раздел недоступен для вашей роли. Если доступ нужен — обратитесь к владельцу."),
    404: ("Страница не найдена", "Такой страницы или записи нет: возможно, её удалили или ссылка устарела."),
    405: ("Страница не найдена", "Такой страницы нет: возможно, ссылка устарела."),
    500: ("Что-то пошло не так", "На сервере произошла ошибка. Мы уже записали её в журнал — "
                                 "обновите страницу или вернитесь назад."),
}


def _admin_error_page(request: Request, status: int, message: str | None = None) -> HTMLResponse:
    """Понятная страница ошибки в стиле админки вместо белого экрана / JSON (s14)."""
    title, default = ERROR_TEXTS.get(status, ERROR_TEXTS[500 if status >= 500 else 400])
    back = _admin_back(request) if request.headers.get("referer") else ""
    return admin_templates.TemplateResponse(request, "error.html", {
        "staff": None, "cfg": {}, "palette": brand_palette(""), "csrf": "", "messages": [], "active": "",
        "code": status, "title": title, "message": message or default,
        "back": back if back != request.url.path else ""}, status_code=status)


@app.exception_handler(StarletteHTTPException)
async def http_exc(request: Request, exc: StarletteHTTPException):
    if request.url.path.startswith("/admin") and exc.status_code in (302, 303, 307):
        return RedirectResponse(exc.headers["Location"], status_code=303)
    detail = exc.detail if isinstance(exc.detail, dict) and "code" in exc.detail else None
    if _admin_page_request(request) and exc.status_code != 401:
        return _admin_error_page(request, exc.status_code, detail["message"] if detail and exc.status_code != 403 else None)
    if exc.status_code in (404, 405) and site_routes.wants_site_page(request):
        return site_routes.not_found_page(request)
    if detail:
        return _err(exc.status_code, detail["code"], detail["message"])
    return _err(exc.status_code, "http_error", str(exc.detail))


@app.exception_handler(DomainError)
async def domain_exc(request: Request, exc: DomainError):
    return _err(exc.status, exc.code, exc.message)


def _admin_back(request: Request) -> str:
    """Куда вернуть пользователя админки после ошибки формы: на страницу, откуда пришёл POST."""
    ref = request.headers.get("referer", "")
    path = "/" + ref.split("://", 1)[-1].split("/", 1)[-1] if ref else ""
    return path if path.startswith("/admin") and not path.startswith("//") else "/admin/"


def _admin_form_error(request: Request, message: str):
    """Ошибка формы админки: плашка-сообщение и возврат на страницу, а не белый экран с JSON/500."""
    request.session["flash"] = [*request.session.get("flash", []), ["err", message]]
    return RedirectResponse(_admin_back(request), status_code=303)


@app.exception_handler(RequestValidationError)
async def validation_exc(request: Request, exc: RequestValidationError):
    if request.url.path.startswith("/admin") and request.method == "POST" and "application/json" not in request.headers.get("content-type", ""):
        bad = ", ".join(sorted({str(e["loc"][-1]) for e in exc.errors()}))
        return _admin_form_error(request, f"Проверьте поля формы: {bad}")
    if _admin_page_request(request) and request.method == "GET":
        return _admin_error_page(request, 404 if any(e["loc"][0] == "path" for e in exc.errors()) else 400)
    fields = [{"field": ".".join(str(x) for x in e["loc"][1:]), "message": e["msg"]} for e in exc.errors()]
    return _err(422, "validation_error", "Некорректные данные запроса", {"fields": fields})


@app.exception_handler(ValueError)
@app.exception_handler(OverflowError)
@app.exception_handler(DBAPIError)
async def bad_value_exc(request: Request, exc: Exception):
    """Невалидное значение, дошедшее до БД/парсера (слишком большое число, кривая дата и т.п.) — не 500."""
    logging.getLogger("app").warning("bad value on %s: %s", request.url.path, exc)
    if _admin_page_request(request):
        if request.method == "POST":
            return _admin_form_error(request, "Недопустимое значение в форме — проверьте числа и даты")
        return _admin_error_page(request, 400)
    # fetch/JSON из админки (сканер, «обзвонен») и API получают JSON, а не редирект на HTML-страницу
    return _err(400, "bad_request", "Некорректные данные запроса")


@app.exception_handler(Exception)
async def server_error(request: Request, exc: Exception):
    """Непредвиденная ошибка: в журнал — с трассировкой, пользователю — понятная страница/JSON, не белый «Internal
    Server Error»."""
    logging.getLogger("app").exception("unhandled error on %s %s", request.method, request.url.path, exc_info=exc)
    if _admin_page_request(request):
        return _admin_error_page(request, 500)
    return _err(500, "server_error", "Ошибка на сервере, попробуйте ещё раз")


API = "/api/v1"
for r in (auth.router, me.router, schedule.router, billing.router, activity.router, bookings.router, content.router, ai.router,
          staff.router, gifts.router, tournaments.router):
    app.include_router(r, prefix=API)
app.include_router(webhooks.router)  # /webhooks/* и /legal/* — без префикса API: адреса отдаём сторам и в пейволл
# короткий адрес конфига приложения (s9): тот же обработчик, что и /api/v1/app/config
app.add_api_route("/api/app/config", content.app_config_endpoint, methods=["GET"], include_in_schema=False)
app.mount("/admin/static", StaticFiles(directory=ADMIN_BASE / "static"), name="admin-static")
app.include_router(admin_router, prefix="/admin")
app.mount("/uploads", StaticFiles(directory=upload_root()), name="uploads")
# публичный сайт зала (s16): «/», «/kk», документы, заявка на пробное, robots/sitemap/иконки
app.mount("/static/site", StaticFiles(directory=site_routes.STATIC_DIR), name="site-static")
app.include_router(site_routes.router)


@app.get("/health", include_in_schema=False)
async def health():
    """Жив ли процесс (для Docker healthcheck)."""
    return {"ok": True}


@app.get("/health/ready", include_in_schema=False)
async def health_ready():
    """Готов ли сервис работать: база отвечает. Сюда направляйте UptimeRobot — при падении БД вернёт 503."""
    from sqlalchemy import text
    from app.db import SessionLocal
    try:
        async with SessionLocal() as s:
            await s.execute(text("SELECT 1"))
    except Exception:
        logging.getLogger("health").exception("БД недоступна")
        return JSONResponse(status_code=503, content={"ok": False, "db": False})
    return {"ok": True, "db": True, "version": app.version}
