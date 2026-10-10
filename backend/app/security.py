import base64
import hashlib
import hmac
import secrets
import time
from datetime import datetime, timedelta, timezone

import jwt

from app.config import settings

QR_TTL_SECONDS = 60
QR_PREFIX = "bf1"


# ---------- пароли персонала (PBKDF2 из stdlib, без внешних зависимостей) ----------
def hash_password(password: str) -> str:
    salt = secrets.token_hex(16)
    digest = hashlib.pbkdf2_hmac("sha256", password.encode(), salt.encode(), 200_000).hex()
    return f"pbkdf2${salt}${digest}"


def verify_password(password: str, stored: str) -> bool:
    try:
        _, salt, digest = stored.split("$")
    except ValueError:
        return False
    check = hashlib.pbkdf2_hmac("sha256", password.encode(), salt.encode(), 200_000).hex()
    return hmac.compare_digest(check, digest)


# ---------- JWT клиентов ----------
def _make_token(user_id: int, version: int, kind: str, ttl: timedelta) -> str:
    now = datetime.now(timezone.utc)
    payload = {"sub": str(user_id), "ver": version, "typ": kind, "iat": now, "exp": now + ttl}
    return jwt.encode(payload, settings.jwt_secret, algorithm="HS256")


def create_token_pair(user_id: int, version: int) -> dict:
    return {
        "access_token": _make_token(user_id, version, "access", timedelta(minutes=settings.access_ttl_min)),
        "refresh_token": _make_token(user_id, version, "refresh", timedelta(days=settings.refresh_ttl_days)),
        "token_type": "bearer",
        "expires_in": settings.access_ttl_min * 60,
    }


# ---------- JWT сотрудников (приложение Baibek Staff) ----------
# Отдельные типы токенов: клиентский токен не пускает в staff-API и наоборот (sub — разные таблицы).
STAFF_ACCESS, STAFF_REFRESH = "staff_access", "staff_refresh"


def create_staff_tokens(staff_id: int, version: int) -> dict:
    return {
        "access_token": _make_token(staff_id, version, STAFF_ACCESS, timedelta(minutes=settings.access_ttl_min)),
        "refresh_token": _make_token(staff_id, version, STAFF_REFRESH, timedelta(days=settings.staff_refresh_ttl_days)),
        "token_type": "bearer",
        "expires_in": settings.access_ttl_min * 60,
    }


def decode_token(token: str, kind: str) -> dict | None:
    try:
        data = jwt.decode(token, settings.jwt_secret, algorithms=["HS256"])
    except jwt.PyJWTError:
        return None
    if data.get("typ") != kind:
        return None
    return data


# ---------- QR-токен: HMAC-SHA256(secret, profile_id + exp), base64url ----------
def _b64(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).rstrip(b"=").decode()


def _sign(profile_id: int, exp: int) -> str:
    msg = f"{profile_id}.{exp}".encode()
    return _b64(hmac.new(settings.qr_secret.encode(), msg, hashlib.sha256).digest())


def make_qr_token(profile_id: int, now: float | None = None) -> tuple[str, int]:
    exp = int((now if now is not None else time.time())) + QR_TTL_SECONDS
    return f"{QR_PREFIX}.{profile_id}.{exp}.{_sign(profile_id, exp)}", exp


def parse_qr_token(token: str, now: float | None = None) -> tuple[str, int | None]:
    """Возвращает (статус, profile_id): ok / invalid / expired."""
    parts = (token or "").strip().split(".")
    if len(parts) != 4 or parts[0] != QR_PREFIX:
        return "invalid", None
    try:
        profile_id, exp = int(parts[1]), int(parts[2])
    except ValueError:
        return "invalid", None
    if not hmac.compare_digest(parts[3], _sign(profile_id, exp)):
        return "invalid", None
    if (now if now is not None else time.time()) > exp:
        return "expired", profile_id
    return "ok", profile_id


# ---------- одноразовость QR ----------
# Токен живёт 60 с; без этого скриншот, пересланный другу, пускал бы на другую секцию, пока не истёк.
# Хранится в памяти процесса (достаточно: TTL минута, перезапуск сервера редок и безвреден).
_used_qr: dict[str, int] = {}


def qr_is_used(token: str) -> bool:
    return token.strip() in _used_qr


def mark_qr_used(token: str) -> None:
    now = int(time.time())
    for t in [t for t, exp in _used_qr.items() if exp < now]:
        del _used_qr[t]
    try:
        exp = int(token.split(".")[2])
    except (IndexError, ValueError):
        exp = now + QR_TTL_SECONDS
    _used_qr[token.strip()] = exp
