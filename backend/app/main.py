import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from fastapi.middleware.cors import CORSMiddleware
from starlette.middleware.sessions import SessionMiddleware

from app.admin.common import BASE as ADMIN_BASE
from app.admin.routes import router as admin_router
from app.config import settings
from app.routers import activity, ai, auth, billing, bookings, content, me, schedule
from app.scheduler import create_scheduler
from app.services.memberships import DomainError
from app.services.uploads import upload_root

logging.basicConfig(level=logging.INFO)


@asynccontextmanager
async def lifespan(app: FastAPI):
    sched = create_scheduler() if settings.scheduler_enabled else None
    if sched:
        sched.start()
    yield
    if sched:
        sched.shutdown(wait=False)


app = FastAPI(title="Baibek Fighters API", version="1.0", lifespan=lifespan)
# CORS нужен веб-сборке приложения (flutter web) в dev; в проде origins задаются через CORS_ORIGINS
app.add_middleware(CORSMiddleware, allow_origins=settings.cors_origin_list, allow_methods=["*"],
                   allow_headers=["*"], allow_credentials=False)
app.add_middleware(SessionMiddleware, secret_key=settings.admin_session_secret, session_cookie="bf_admin",
                   same_site="lax", https_only=not settings.is_dev, max_age=60 * 60 * 12)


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


@app.exception_handler(RequestValidationError)
async def validation_exc(request: Request, exc: RequestValidationError):
    fields = [{"field": ".".join(str(x) for x in e["loc"][1:]), "message": e["msg"]} for e in exc.errors()]
    return _err(422, "validation_error", "Некорректные данные запроса", {"fields": fields})


API = "/api/v1"
for r in (auth.router, me.router, schedule.router, billing.router, activity.router, bookings.router, content.router, ai.router):
    app.include_router(r, prefix=API)
app.mount("/admin/static", StaticFiles(directory=ADMIN_BASE / "static"), name="admin-static")
app.include_router(admin_router, prefix="/admin")
app.mount("/uploads", StaticFiles(directory=upload_root()), name="uploads")


@app.get("/", include_in_schema=False)
async def root():
    return RedirectResponse("/admin/")


@app.get("/health", include_in_schema=False)
async def health():
    return {"ok": True}
