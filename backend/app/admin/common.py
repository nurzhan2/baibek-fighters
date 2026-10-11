"""Общее для веб-админки: шаблоны, сессии, CSRF, права по ролям."""
import secrets
from datetime import date, datetime
from pathlib import Path

from fastapi import Depends, HTTPException, Request
from fastapi.templating import Jinja2Templates
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.db import get_session
from app.models import Section, Staff
from app.services import app_settings
from app.services.app_config import brand_palette, section_slot
from app.timeutil import TZ, to_local

BASE = Path(__file__).parent
templates = Jinja2Templates(directory=str(BASE / "templates"))

ROLES = {"owner": "Владелец", "admin": "Администратор", "trainer": "Тренер"}
WEEKDAYS = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

STATUS_RU = {"active": "активен", "expired": "истёк", "exhausted": "посещения закончились",
             "closed": "закрыт"}
METHOD_RU = {"mock": "онлайн (демо)", "kaspi": "Kaspi Pay", "freedompay": "Freedom Pay", "cash": "наличные",
             "transfer": "перевод", "kaspi_manual": "Kaspi (вручную)", "kaspi_transfer": "Kaspi перевод",
             "kaspi_qr": "Kaspi QR", "apple_iap": "App Store (подписка ИИ)", "google_iap": "Google Play (подписка ИИ)"}


def money(v) -> str:
    """20000 → «20 000 ₸» (неразрывные пробелы, чтобы сумма не переносилась)."""
    return f"{int(v or 0):,}".replace(",", " ") + " ₸"


def fmt_dt(v) -> str:
    if v is None:
        return "—"
    if isinstance(v, datetime):
        return to_local(v).strftime("%d.%m.%Y %H:%M")
    if isinstance(v, date):
        return v.strftime("%d.%m.%Y")
    return str(v)


def fmt_date(v) -> str:
    if v is None:
        return "—"
    if isinstance(v, str):  # даты внутри JSON (планы ИИ) приходят строками ISO
        try:
            v = date.fromisoformat(v[:10])
        except ValueError:
            return v
    if isinstance(v, datetime):
        v = to_local(v).date()
    return v.strftime("%d.%m.%Y")


templates.env.filters.update(money=money, dt=fmt_dt, d=fmt_date,
                             status_ru=lambda s: STATUS_RU.get(s, s), method_ru=lambda s: METHOD_RU.get(s, s))
templates.env.globals.update(ROLES=ROLES, WEEKDAYS=WEEKDAYS, tz=TZ,
                             slot_for=lambda s: section_slot(s.name, s.is_kids))

# какие разделы доступны ролям (владелец — всё); (None, заголовок) — подзаголовок группы в меню
NAV = [
    (None, "Работа", None, None),
    ("dashboard", "Дашборд", "/admin/", ("owner", "admin", "trainer")),
    ("analytics", "Аналитика", "/admin/analytics", ("owner",)),
    ("scanner", "Сканер", "/admin/scanner", ("owner", "admin")),
    ("clients", "Клиенты", "/admin/clients", ("owner", "admin", "trainer")),
    ("import", "Импорт клиентов", "/admin/import", ("owner", "admin")),
    ("requests", "Заявки", "/admin/requests", ("owner", "admin")),
    ("schedule", "Расписание", "/admin/schedule", ("owner", "admin", "trainer")),
    ("journal", "Журнал", "/admin/journal", ("owner", "admin", "trainer")),
    ("broadcast", "Рассылка", "/admin/broadcast", ("owner", "admin")),
    (None, "Клиентам", None, None),
    ("tournaments", "Соревнования", "/admin/tournaments", ("owner", "admin", "trainer")),
    ("gifts", "Подарочные абонементы", "/admin/gifts", ("owner", "admin")),
    ("promos", "Промокоды", "/admin/promos", ("owner",)),
    (None, "Приложение", None, None),
    ("sections", "Секции", "/admin/sections", ("owner", "admin")),
    ("trainers", "Тренеры", "/admin/trainers", ("owner", "admin")),
    ("plans", "Тарифы", "/admin/plans", ("owner",)),
    ("news", "Новости и баннеры", "/admin/news", ("owner", "admin")),
    ("photos", "Фото приложения", "/admin/photos", ("owner", "admin")),
    ("texts", "Тексты приложения", "/admin/texts", ("owner", "admin")),
    ("equipment", "Тренажёры", "/admin/equipment", ("owner", "admin")),
    (None, "Зал", None, None),
    ("brand", "Бренд и контакты", "/admin/brand", ("owner",)),
    ("site", "Сайт", "/admin/site", ("owner", "admin")),
    ("gamification", "Ачивки", "/admin/gamification", ("owner",)),
    ("templates", "Шаблоны уведомлений", "/admin/templates", ("owner",)),
    (None, "Управление", None, None),
    ("payments", "Платежи", "/admin/payments", ("owner",)),
    ("staff", "Сотрудники и роли", "/admin/staff", ("owner",)),
    ("settings", "Настройки", "/admin/settings", ("owner",)),
    ("audit", "Журнал действий", "/admin/audit", ("owner",)),
    ("security", "Безопасность (2FA)", "/admin/security", ("owner", "admin", "trainer")),
]

# Права ролей — показываются на странице сотрудников (источник — NAV + проверки require() в обработчиках).
ROLE_RIGHTS = {
    "owner": "Всё: цены, тарифы и промокоды, бренд, реквизиты, сотрудники, платежи, настройки, шаблоны уведомлений.",
    "admin": "Ресепшен и контент: сканер, клиенты, продажи, расписание и залы, секции, тренеры, новости, "
             "фото и тексты приложения, тренажёры, рассылки, сайт (фото, отзывы, ссылки на сторы), соревнования, подарочные абонементы. Не может менять цены и промокоды, бренд, сотрудников и настройки.",
    "trainer": "Только свои секции: расписание (просмотр), журнал посещений и свой средний балл (анонимно), карточки своих учеников, заметки, соревнования (кто едет, результаты).",
}


def redirect_exc(url: str) -> HTTPException:
    return HTTPException(status_code=303, detail="redirect", headers={"Location": url})


# страницы, доступные без включённой 2FA (иначе принудительное включение зациклилось бы)
NO_2FA_PATHS = ("/admin/security", "/admin/logout")


async def current_staff(request: Request, session: AsyncSession = Depends(get_session)) -> Staff:
    sid = request.session.get("staff_id")
    staff = await session.get(Staff, sid) if sid else None
    if staff is None or not staff.active:
        request.session.clear()
        if request.headers.get("x-requested-with") == "fetch" or request.url.path.endswith(
                ("/scan", "/manual", "/today", "/search")):
            raise HTTPException(status_code=401, detail={"code": "unauthorized", "message": "Войдите заново"})
        raise redirect_exc("/admin/login")
    if (settings.admin_2fa_on and staff.role in ("owner", "admin") and not staff.totp_enabled
            and not request.url.path.startswith(NO_2FA_PATHS)):
        # владелец и администратор в проде работают только со второй проверкой: сначала настройка
        if request.headers.get("x-requested-with") == "fetch" or request.method != "GET":
            raise HTTPException(status_code=403, detail={"code": "2fa_required", "message": "Включите двухфакторную защиту"})
        raise redirect_exc("/admin/security")
    return staff


def require(*roles: str):
    """Зависимость-фильтр по роли; владелец проходит везде."""
    async def dep(staff: Staff = Depends(current_staff)) -> Staff:
        if staff.role != "owner" and staff.role not in roles:
            raise HTTPException(status_code=403, detail={"code": "forbidden", "message": "Недостаточно прав"})
        return staff
    dep.roles = roles  # для теста-матрицы прав (tests/test_role_matrix.py): что требует каждый маршрут
    return dep


def csrf_token(request: Request) -> str:
    tok = request.session.get("csrf")
    if not tok:
        tok = request.session["csrf"] = secrets.token_urlsafe(24)
    return tok


async def verify_csrf(request: Request) -> None:
    """Все POST-запросы админки несут токен из сессии (форма или заголовок)."""
    if request.method != "POST" or request.url.path.endswith(("/login", "/login/2fa")):
        return
    expected = request.session.get("csrf")
    sent = request.headers.get("x-csrf-token")
    if sent is None:
        form = await request.form()
        sent = form.get("csrf")
    if not expected or not sent or not secrets.compare_digest(str(sent), expected):
        raise HTTPException(status_code=403, detail={"code": "csrf", "message": "Сессия устарела, обновите страницу"})


def flash(request: Request, message: str, kind: str = "ok") -> None:
    # присваиваем новый список, а не дописываем в старый: новый Starlette замечает только смену значения ключа сессии
    request.session["flash"] = [*request.session.get("flash", []), [kind, message]]


async def render(request: Request, name: str, staff: Staff | None, session: AsyncSession | None = None,
                 **ctx):
    cfg = await app_settings.get_all(session) if session is not None else {}
    nav, header = [], None
    for k, t, u, roles in NAV:
        if k is None:
            header = t
        elif staff and (staff.role == "owner" or staff.role in roles):
            if header:  # подзаголовок группы — только если в ней есть доступный раздел
                nav.append((None, header, None))
                header = None
            nav.append((k, t, u))
    messages = request.session.pop("flash", [])
    # админка в цветах зала: тот же акцент, что и в приложении
    palette = brand_palette(cfg.get("brand_accent", ""))
    return templates.TemplateResponse(request, name, {
        "staff": staff, "nav": nav, "cfg": cfg, "csrf": csrf_token(request), "messages": messages,
        "palette": palette, "active": ctx.pop("active", ""), **ctx})


async def allowed_section_ids(session: AsyncSession, staff: Staff) -> list[int] | None:
    """None = без ограничений; для тренера — только секции, где он ведёт занятия."""
    if staff.role != "trainer":
        return None
    if not staff.trainer_id:
        return []
    rows = (await session.execute(select(Section).where(Section.active.is_(True)))).scalars().all()
    return [s.id for s in rows if any(t.id == staff.trainer_id for t in s.trainers)]
