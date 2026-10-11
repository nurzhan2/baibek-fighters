"""TOTP (RFC 6238) на stdlib: Google Authenticator / Microsoft Authenticator / Authy и т.п. SHA-1, 6 цифр, шаг 30 с."""
import base64
import hashlib
import hmac
import secrets
import struct
import time
from urllib.parse import quote

STEP = 30
DIGITS = 6


def new_secret() -> str:
    return base64.b32encode(secrets.token_bytes(20)).decode().rstrip("=")


def _code(secret: str, step: int) -> str:
    key = base64.b32decode(secret + "=" * (-len(secret) % 8), casefold=True)
    digest = hmac.new(key, struct.pack(">Q", step), hashlib.sha1).digest()
    off = digest[-1] & 0x0F
    num = (struct.unpack(">I", digest[off:off + 4])[0] & 0x7FFFFFFF) % 10**DIGITS
    return f"{num:0{DIGITS}d}"


def verify(secret: str, code: str, last_step: int = 0, now: float | None = None, window: int = 1) -> int | None:
    """Возвращает номер шага, по которому код подошёл (его надо сохранить как last_step), иначе None.
    Допуск ±1 шаг на расхождение часов; шаг <= last_step не принимается — код одноразовый."""
    code = (code or "").replace(" ", "").strip()
    if len(code) != DIGITS or not code.isdigit():
        return None
    cur = int((now if now is not None else time.time()) // STEP)
    for step in range(cur - window, cur + window + 1):
        if step > last_step and hmac.compare_digest(_code(secret, step), code):
            return step
    return None


def provisioning_uri(secret: str, account: str, issuer: str) -> str:
    return f"otpauth://totp/{quote(issuer)}:{quote(account)}?secret={secret}&issuer={quote(issuer)}&digits={DIGITS}&period={STEP}"


def qr_svg(data: str) -> str:
    import io
    import segno
    buf = io.BytesIO()
    segno.make(data, error="m").save(buf, kind="svg", scale=5, border=2, dark="#000", light="#fff", xmldecl=False,
                                      svgns=True, nl=False)
    return buf.getvalue().decode()
