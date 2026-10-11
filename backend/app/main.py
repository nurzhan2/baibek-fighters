import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy.exc import DBAPIError
from starlette.middleware.sessions import SessionMiddleware

from app.admin.common import BASE as ADMIN_BASE
from app.admin.routes import router as admin_router
from app.config import settings
from app.routers import activity, ai, auth, billing, bookings, content, me, schedule, staff, webhooks
from app.scheduler import create_scheduler
from app.services.memberships import DomainError
from app.services.uploads import upload_root

logging.basicConfig(level=logging.INFO)

# в проде не стартуем с дефолтными секретами и dev-кодом OTP
if not settings.is_dev:
    _bad = settings.insecure_defaults()
    if _bad:
        raise RuntimeError(f"APP_ENV={settings.app_env}: задайте надёжные секреты в .env: {', '.join(_bad)} (>= 24 символов)")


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


@app.middleware("http")
async def security_headers(request: Request, call_next):
    resp = await call_next(request)
    resp.headers.setdefault("X-Content-Type-Options", "nosniff")
    if request.url.path.startswith("/admin"):
        resp.headers.setdefault("X-Frame-Options", "DENY")
        resp.headers.setdefault("Referrer-Policy", "same-origin")
    if request.url.path.startswith("/uploads/"):
        # загруженный SVG-лого, открытый напрямую, не должен исполнять ничего (плюс фильтр при загрузке)
        resp.headers.setdefault("Content-Security-Policy", "default-src 'none'; img-src 'self' data:; style-src 'unsafe-inline'; sandbox")
    return resp


def _err(status: int, code: str, message: str, extra: dict | None = None) -> JSONResponse:
    return JSONResponse(status_code=status, content={"error": {"code": code, "message": message, **(extra or {})}})


@app.exception_handler(HTTPException)
async def http_exc(request: Request, exc: HTTPException):
    if isinstance(exc.detail, dict) and "code" in exc.detail:
        return _err(exc.status_code, exc.detail["code"], exc.detail["message"])
    if request.url.path.startswith("/admin") and exc.status_code in (302, 303, 307):
        return RedirectResponse(exc.headers["Location"], status_code=303)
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
    request.session.setdefault("flash", []).append(["err", message])
    return RedirectResponse(_admin_back(request), status_code=303)


@app.exception_handler(RequestValidationError)
async def validation_exc(request: Request, exc: RequestValidationError):
    if request.url.path.startswith("/admin") and request.method == "POST" and "application/json" not in request.headers.get("content-type", ""):
        bad = ", ".join(sorted({str(e["loc"][-1]) for e in exc.errors()}))
        return _admin_form_error(request, f"Проверьте поля формы: {bad}")
    fields = [{"field": ".".join(str(x) for x in e["loc"][1:]), "message": e["msg"]} for e in exc.errors()]
    return _err(422, "validation_error", "Некорректные данные запроса", {"fields": fields})


@app.exception_handler(ValueError)
@app.exception_handler(OverflowError)
@app.exception_handler(DBAPIError)
async def bad_value_exc(request: Request, exc: Exception):
    """Невалидное значение, дошедшее до БД/парсера (слишком большое число, кривая дата и т.п.) — не 500."""
    logging.getLogger("app").warning("bad value on %s: %s", request.url.path, exc)
    if request.url.path.startswith("/admin") and request.method == "POST":
        return _admin_form_error(request, "Недопустимое значение в форме — проверьте числа и даты")
    return _err(400, "bad_request", "Некорректные данные запроса")


API = "/api/v1"
for r in (auth.router, me.router, schedule.router, billing.router, activity.router, bookings.router, content.router, ai.router,
          staff.router):
    app.include_router(r, prefix=API)
app.include_router(webhooks.router)  # /webhooks/* и /legal/* — без префикса API: адреса отдаём сторам и в пейволл
# короткий адрес конфига приложения (s9): тот же обработчик, что и /api/v1/app/config
app.add_api_route("/api/app/config", content.app_config_endpoint, methods=["GET"], include_in_schema=False)
app.mount("/admin/static", StaticFiles(directory=ADMIN_BASE / "static"), name="admin-static")
app.include_router(admin_router, prefix="/admin")
app.mount("/uploads", StaticFiles(directory=upload_root()), name="uploads")


@app.get("/", include_in_schema=False)
async def root():
    return RedirectResponse("/admin/")


@app.get("/health", include_in_schema=False)
async def health():
    return {"ok": True}
