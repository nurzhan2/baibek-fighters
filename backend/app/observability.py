"""Логи без персональных данных, ротация файла логов и Sentry (DSN из env; пусто = выключен)."""
import logging
import logging.handlers
import os
import re

from app.config import settings

# +77011234567, 87011234567, 7 701 123 45 67 → +7701***4567 (последние 4 цифры оставляем для разбора обращений)
_PHONE = re.compile(r"(?<![\d])(\+?[78])[\s\-(]*(\d{3})[\s\-)]*(\d{3})[\s\-]*(\d{2})[\s\-]*(\d{2})(?![\d])")


def mask_phones(text: str) -> str:
    return _PHONE.sub(lambda m: f"{m.group(1)}{m.group(2)}***{m.group(4)}{m.group(5)}", text)


class MaskPhonesFilter(logging.Filter):
    def filter(self, record: logging.LogRecord) -> bool:
        try:
            msg = record.getMessage()
        except Exception:  # кривой формат не должен ронять логирование
            return True
        masked = mask_phones(msg)
        if masked != msg:
            record.msg, record.args = masked, None
        return True


def setup_logging() -> None:
    root = logging.getLogger()
    if not root.handlers:
        logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    log_file = os.environ.get("LOG_FILE", "")
    if log_file and not any(isinstance(h, logging.handlers.RotatingFileHandler) for h in root.handlers):
        # ротация: 10 МБ × 5 файлов; в Docker вместо этого работает json-file с лимитами (см. docker-compose.prod.yml)
        fh = logging.handlers.RotatingFileHandler(log_file, maxBytes=10 * 1024 * 1024, backupCount=5, encoding="utf-8")
        fh.setFormatter(logging.Formatter("%(asctime)s %(levelname)s %(name)s: %(message)s"))
        root.addHandler(fh)
    f = MaskPhonesFilter()
    for h in root.handlers:
        if not any(isinstance(x, MaskPhonesFilter) for x in h.filters):
            h.addFilter(f)
    # у uvicorn свои обработчики (access-лог с путями) — маскируем и их
    for name in ("uvicorn", "uvicorn.access", "uvicorn.error"):
        for h in logging.getLogger(name).handlers:
            if not any(isinstance(x, MaskPhonesFilter) for x in h.filters):
                h.addFilter(f)


def _scrub_event(event, hint):
    """Телефоны, токены и тела запросов в Sentry не отправляем."""
    req = event.get("request") or {}
    for k in ("data", "cookies", "query_string"):
        req.pop(k, None)
    headers = req.get("headers")
    if isinstance(headers, dict):
        for h in list(headers):
            if h.lower() in ("authorization", "cookie", "x-csrf-token"):
                headers[h] = "[скрыто]"
    event["request"] = req
    event.pop("user", None)
    if isinstance(event.get("message"), str):
        event["message"] = mask_phones(event["message"])
    for ex in (event.get("exception") or {}).get("values", []) or []:
        if isinstance(ex.get("value"), str):
            ex["value"] = mask_phones(ex["value"])
    return event


def setup_sentry() -> bool:
    if not settings.sentry_dsn:
        return False
    try:
        import sentry_sdk
    except ImportError:  # зависимость необязательна для dev
        logging.getLogger("startup").warning("SENTRY_DSN задан, но sentry-sdk не установлен")
        return False
    sentry_sdk.init(dsn=settings.sentry_dsn, environment=settings.sentry_env or settings.app_env,
                    send_default_pii=False, traces_sample_rate=0.0, before_send=_scrub_event)
    return True
