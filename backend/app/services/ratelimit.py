"""Мини-лимитер в памяти процесса (скользящее окно).

Почему в памяти, а не в БД: бэкенд крутится одним процессом uvicorn (см. docker-compose),
а лимиты нужны как «предохранитель» от перебора, не как биллинг. При перезапуске счётчики
обнуляются — для OTP это не страшно, там ещё есть лимиты по таблице otp_codes."""
import time
from collections import defaultdict, deque

_hits: dict[str, deque] = defaultdict(deque)


def hit(key: str, limit: int, window_sec: int) -> bool:
    """Регистрирует попытку; False — лимит превышен (попытка не засчитывается)."""
    now = time.monotonic()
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
