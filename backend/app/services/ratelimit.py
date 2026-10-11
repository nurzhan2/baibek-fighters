"""Мини-лимитер в памяти процесса (скользящее окно).

Почему в памяти, а не в БД: бэкенд крутится одним процессом uvicorn (см. docker-compose),
а лимиты нужны как «предохранитель» от перебора, не как биллинг. При перезапуске счётчики
обнуляются — для OTP это не страшно, там ещё есть лимиты по таблице otp_codes."""
import time
from collections import defaultdict, deque

_hits: dict[str, deque] = defaultdict(deque)


_PRUNE_AT = 5000


def _prune(now: float) -> None:
    """Ключи с давно протухшими окнами убираем, иначе словарь растёт от каждого нового IP/токена."""
    for k in [k for k, q in _hits.items() if not q or now - q[-1] > 3600]:
        del _hits[k]


def hit(key: str, limit: int, window_sec: int) -> bool:
    """Регистрирует попытку; False — лимит превышен (попытка не засчитывается)."""
    now = time.monotonic()
    if len(_hits) > _PRUNE_AT:
        _prune(now)
    q = _hits[key]
    while q and now - q[0] > window_sec:
        q.popleft()
    if len(q) >= limit:
        return False
    q.append(now)
    return True


def blocked(key: str, limit: int, window_sec: int) -> bool:
    """Проверка без регистрации (для счётчика неудачных входов)."""
    now = time.monotonic()
    q = _hits.get(key)
    if not q:
        return False
    while q and now - q[0] > window_sec:
        q.popleft()
    return len(q) >= limit


def reset(key: str | None = None) -> None:
    if key is None:
        _hits.clear()
    else:
        _hits.pop(key, None)


def limiter(name: str, limit: int, window_sec: int, per_token: bool = False):
    """Зависимость FastAPI: не больше `limit` запросов за окно с одного IP (или IP+токена — за NAT у зала
    много клиентов на одном адресе). Выключена вне прода (settings.rate_limit_on), в тестах включается явно."""
    from fastapi import Request
    from app.config import settings
    from app.deps import api_error
    import hashlib

    async def dep(request: Request) -> None:
        if not settings.rate_limit_on:
            return
        ip = request.client.host if request.client else "?"
        key = f"rl:{name}:{ip}"
        if per_token:
            auth = request.headers.get("authorization", "")
            key += ":" + hashlib.sha1(auth.encode()).hexdigest()[:12]
        if not hit(key, limit, window_sec):
            raise api_error(429, "rate_limited", "Слишком много запросов, подождите минуту")
    return dep
