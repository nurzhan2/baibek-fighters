"""s15: ревью прав на КАЖДОМ эндпоинте — тест-матрица.
Маршруты берутся из самого приложения, поэтому новый эндпоинт без защиты ломает тест, а не остаётся незамеченным.

1. API клиента: всё, кроме явного списка публичных, без токена → 401.
2. API Staff: без токена / с клиентским токеном → 401; права ролей (scan/checkin/sell/…) → 403 там, где их нет.
3. Админка: без входа → редирект на логин (или 401 для fetch); для каждой роли — 403 ровно там, где маршрут требует
   другую роль (требуемые роли читаются из зависимости require(...) самого маршрута)."""
import re
from types import SimpleNamespace

import pytest
from fastapi.routing import APIRoute

from app.main import app
from app.services import ratelimit
from tests.helpers import login, make_staff
from tests.test_admin import admin_login

# публичные маршруты API клиента: вход, публичный конфиг, вебхуки (защищены подписью/токеном, см. test_s15_prod)
PUBLIC_API = {
    ("POST", "/api/v1/auth/otp/request"), ("POST", "/api/v1/auth/otp/verify"), ("POST", "/api/v1/auth/refresh"),
    ("GET", "/api/v1/config"), ("GET", "/api/v1/app/config"), ("GET", "/api/app/config"),
    ("POST", "/api/v1/staff/auth/login"), ("POST", "/api/v1/staff/auth/refresh"),
    ("POST", "/api/v1/payments/webhook/{provider}"),
}
# публичный сайт зала (s16) — точные адреса: новый публичный маршрут сайта нужно добавить сюда осознанно
PUBLIC_SITE = {"/", "/kk", "/trial", "/robots.txt", "/sitemap.xml", "/favicon.ico", "/apple-touch-icon.png"}
# публичные страницы без API-префикса
PUBLIC_OTHER_PREFIXES = ("/legal", "/gift/", "/webhooks", "/health", "/privacy", "/terms", "/offer", "/uploads", "/admin", "/docs",
                         "/openapi", "/redoc")


@pytest.fixture(autouse=True)
def _reset_limits():
    ratelimit.reset()
    yield
    ratelimit.reset()


def _flatten(routes, prefix=""):
    """Все APIRoute приложения с полным путём. Новый FastAPI хранит include_router лениво (_IncludedRouter),
    старый — уже развёрнутым списком; обрабатываем оба варианта."""
    for r in routes:
        if isinstance(r, APIRoute):
            yield SimpleNamespace(path=prefix + r.path, methods=r.methods, dependant=r.dependant)
        elif hasattr(r, "original_router"):
            yield from _flatten(r.original_router.routes, prefix + r.include_context.prefix)


def _routes(prefix: str):
    for r in _flatten(app.routes):
        if r.path.startswith(prefix):
            for m in sorted(r.methods - {"HEAD", "OPTIONS"}):
                yield m, r


def _fill(path: str) -> str:
    return re.sub(r"\{[^}]+\}", "1", path)


def _required_roles(route: APIRoute):
    """None — маршрут не требует роли (любой вошедший сотрудник); иначе набор допустимых ролей (+ владелец)."""
    def walk(dep):
        for d in dep.dependencies:
            roles = getattr(d.call, "roles", None)
            if roles is not None:
                return set(roles) | {"owner"}
            found = walk(d)
            if found is not None:
                return found
        return None
    return walk(route.dependant)


# ---------- 1. API клиента ----------
async def test_every_client_api_route_requires_token(client):
    checked = 0
    for method, r in _routes("/api/"):
        if (method, r.path) in PUBLIC_API:
            continue
        if r.path.startswith("/api/v1/staff/"):
            continue  # staff-API проверяется ниже
        resp = await client.request(method, _fill(r.path), json={})
        assert resp.status_code == 401, f"{method} {r.path} открыт без токена: {resp.status_code}"
        checked += 1
    assert checked > 60  # матрица не пустая


async def test_public_allowlist_has_no_dead_entries():
    existing = {(m, r.path) for m, r in _routes("/api/")}
    assert PUBLIC_API <= existing, PUBLIC_API - existing


async def test_no_unexpected_public_routes_outside_api():
    for r in _flatten(app.routes):
        if r.path.startswith("/api/") or r.path in PUBLIC_SITE or r.path == "/openapi.json":
            continue
        assert r.path.startswith(PUBLIC_OTHER_PREFIXES), f"неожиданный публичный маршрут {r.path}"


async def test_client_token_cannot_use_other_user_resources(client, db):
    from tests.helpers import make_user
    await make_user(db, "+77001110001", "A")
    await make_user(db, "+77001110002", "B")
    ha, hb = await login(client, "+77001110001"), await login(client, "+77001110002")
    pb = (await client.get("/api/v1/me", headers=hb)).json()["profiles"][0]["id"]
    for method, path in (("GET", f"/api/v1/home?profile_id={pb}"), ("GET", f"/api/v1/me/qr?profile_id={pb}"),
                         ("PATCH", f"/api/v1/profiles/{pb}"), ("DELETE", f"/api/v1/profiles/{pb}")):
        r = await client.request(method, path, headers=ha, json={} if method == "PATCH" else None)
        assert r.status_code in (404, 403), f"{method} {path}: {r.status_code}"


# ---------- 2. API Staff ----------
STAFF_PERM = {
    ("POST", "/api/v1/staff/scan"): "scan", ("POST", "/api/v1/staff/checkin"): "checkin",
    ("POST", "/api/v1/staff/clients"): "clients_create", ("POST", "/api/v1/staff/clients/{pid}/children"): "clients_create",
    ("GET", "/api/v1/staff/plans"): "sell", ("POST", "/api/v1/staff/sales"): "sell",
    ("POST", "/api/v1/staff/classes/{slot_id}/mark"): "checkin",
    ("POST", "/api/v1/staff/promo/check"): "sell",
}
# корректные тела: проверка права идёт внутри обработчика, после разбора тела, — с невалидным телом получили бы 422, а не 403
STAFF_BODY = {
    "/api/v1/staff/scan": {"token": "x"}, "/api/v1/staff/checkin": {"profile_id": 1},
    "/api/v1/staff/clients": {"phone": "+77001230000", "name": "Тест"},
    "/api/v1/staff/clients/{pid}/children": {"name": "Тест"},
    "/api/v1/staff/sales": {"profile_id": 1, "plan_id": 1, "method": "cash", "request_id": "req-00000001"},
    "/api/v1/staff/classes/{slot_id}/mark": {"profile_ids": [1]},
    "/api/v1/staff/promo/check": {"code": "TEST10", "plan_id": 1},
}


async def test_staff_api_requires_staff_token(client, db):
    await make_staff(db, "admin")
    await db.commit()
    client_h = await login(client, "+77003330000")
    for method, r in _routes("/api/v1/staff/"):
        if (method, r.path) in PUBLIC_API:
            continue
        for headers in ({}, client_h):
            resp = await client.request(method, _fill(r.path), json={}, headers=headers)
            assert resp.status_code == 401, f"{method} {r.path}: {resp.status_code}"


async def test_staff_permissions_matrix(client, db):
    from app.services.staff_app import PERMISSIONS
    await make_staff(db, "admin")
    await make_staff(db, "trainer")
    await make_staff(db, "owner")
    await db.commit()
    for role in ("admin", "trainer", "owner"):
        r = await client.post("/api/v1/staff/auth/login", json={"login": role, "password": "pass1234"})
        h = {"Authorization": "Bearer " + r.json()["access_token"]}
        for (method, path), perm in STAFF_PERM.items():
            resp = await client.request(method, _fill(path), json=STAFF_BODY.get(path, {}), headers=h)
            denied_by_perm = resp.status_code == 403 and resp.json()["error"]["message"] == "Недостаточно прав"
            if perm in PERMISSIONS[role]:
                # 403 «Это клиент/группа другого тренера» — не про право, а про область видимости тренера
                assert not denied_by_perm, f"{role} должен мочь {method} {path}"
            else:
                assert resp.status_code == 403, f"{role} не должен мочь {method} {path}: {resp.status_code}"
    # все права-ограничители покрыты матрицей: любой маршрут с need() обязан быть в STAFF_PERM
    import inspect
    from app.routers import staff as staff_mod
    src = inspect.getsource(staff_mod)
    assert len(re.findall(r'need\(staff, "', src)) == len(STAFF_PERM), "новая проверка права — добавьте маршрут в STAFF_PERM"


# ---------- 3. Админка ----------
ADMIN_OPEN = {"/admin/login", "/admin/login/2fa", "/admin/logout"}


async def test_admin_routes_need_login(client):
    checked = 0
    for method, r in _routes("/admin"):
        if r.path in ADMIN_OPEN or r.path.startswith("/admin/static"):
            continue
        h = {"x-csrf-token": "x"} if method == "POST" else {}
        resp = await client.request(method, _fill(r.path), headers=h, follow_redirects=False,
                                    **({"data": {"csrf": "x"}} if method == "POST" else {}))
        ok = resp.status_code in (303, 401, 403) and (resp.status_code != 303 or "/admin/login" in resp.headers["location"])
        assert ok, f"{method} {r.path} доступен без входа: {resp.status_code}"
        checked += 1
    assert checked > 50


async def test_admin_role_matrix(client, db):
    for role in ("owner", "admin", "trainer"):
        await make_staff(db, role)
    await db.commit()
    seen_restricted = 0
    for role in ("trainer", "admin", "owner"):
        await client.post("/admin/logout", data={"csrf": "x"})
        csrf = await admin_login(client, role)
        for method, r in _routes("/admin"):
            if r.path in ADMIN_OPEN or r.path.startswith("/admin/static"):
                continue
            if method == "GET" and "{" in r.path:
                continue  # страницы записей без данных дают 404 — права проверены на POST и списках
            allowed = _required_roles(r)
            h = {"x-csrf-token": csrf, "x-requested-with": "fetch"}
            if method == "GET":
                resp = await client.get(_fill(r.path), headers={"x-requested-with": "fetch"}, follow_redirects=False)
            else:
                resp = await client.request(method, _fill(r.path), headers=h, data={"csrf": csrf}, follow_redirects=False)
            if allowed is not None and role not in allowed:
                assert resp.status_code == 403, f"{role}: {method} {r.path} должен быть закрыт, а дал {resp.status_code}"
                seen_restricted += 1
            else:
                assert resp.status_code != 403, f"{role}: {method} {r.path} закрыт, хотя роль разрешена"
                if method == "GET":
                    assert resp.status_code < 500, f"{role}: GET {r.path} → {resp.status_code}"
    assert seen_restricted > 30  # матрица реально проверила закрытые разделы
