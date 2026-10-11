import hashlib
import re
import secrets
from datetime import timedelta

from fastapi import APIRouter, Depends, Request
from pydantic import BaseModel
from sqlalchemy import select, func
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.db import get_session
from app.deps import api_error, current_user
from app.models import OtpCode, Profile, User
from app.security import create_token_pair, decode_token
from app.services import legal, ratelimit, referrals
from app.services.sms import send_sms
from app.timeutil import now_utc

router = APIRouter(prefix="/auth", tags=["auth"])

MAX_ATTEMPTS = 5


def normalize_phone(raw: str) -> str:
    """+7XXXXXXXXXX; принимаем 8XXXXXXXXXX, 7XXXXXXXXXX, +7 (777) 123-45-67."""
    digits = re.sub(r"\D", "", raw or "")
    if len(digits) == 11 and digits[0] in "78":
        digits = "7" + digits[1:]
    elif len(digits) == 10:
        digits = "7" + digits
    if len(digits) != 11 or digits[0] != "7":
        raise api_error(422, "phone_invalid", "Введите номер в формате +7XXXXXXXXXX")
    return "+" + digits


def _is_review(phone: str) -> bool:
    if not settings.review_account_on:
        return False
    try:
        return phone == normalize_phone(settings.review_phone)
    except Exception:
        return False


def _hash(phone: str, code: str) -> str:
    return hashlib.sha256(f"{phone}:{code}:{settings.jwt_secret}".encode()).hexdigest()


class OtpRequest(BaseModel):
    phone: str


class OtpVerify(BaseModel):
    phone: str
    code: str
    referral_code: str | None = None
    consent: bool = False  # согласие на обработку ПД и пользовательское соглашение (чекбокс на экране входа)
    consent_version: str | None = None


class RefreshBody(BaseModel):
    refresh_token: str


@router.post("/otp/request")
async def request_otp(body: OtpRequest, request: Request, session: AsyncSession = Depends(get_session)):
    phone = normalize_phone(body.phone)
    if settings.otp_limits_on:
        # SMS стоят денег и открывают перебор кода: 1/мин и 5/час на номер, 20/час с одного IP
        ip = request.client.host if request.client else "?"
        if not ratelimit.hit(f"otp-ip:{ip}", 20, 3600):
            raise api_error(429, "otp_too_often", "Слишком много запросов, попробуйте позже")
        recent = (await session.execute(select(func.count()).select_from(OtpCode).where(
            OtpCode.phone == phone, OtpCode.created_at > now_utc() - timedelta(minutes=1)))).scalar_one()
        hourly = (await session.execute(select(func.count()).select_from(OtpCode).where(
            OtpCode.phone == phone, OtpCode.created_at > now_utc() - timedelta(hours=1)))).scalar_one()
        if recent >= 1:
            raise api_error(429, "otp_too_often", "Код уже отправлен, повторите через минуту")
        if hourly >= 5:
            raise api_error(429, "otp_too_often", "Слишком много запросов кода, попробуйте через час")
    review = _is_review(phone)
    if review:
        code = settings.review_code  # ревьюер стора не получит SMS: код фиксированный, SMS не тратим
    else:
        code = settings.otp_dev_code if settings.is_dev else f"{secrets.randbelow(10000):04d}"
    session.add(OtpCode(phone=phone, code_hash=_hash(phone, code), expires_at=now_utc() + timedelta(minutes=5)))
    await session.commit()
    if not review:
        await send_sms(phone, f"Baibek Fighters: код {code}")
    return {"ok": True, "ttl_seconds": 300}


def _user_payload(user: User) -> dict:
    return {"id": user.id, "phone": user.phone, "lang": user.lang, "onboarded": user.onboarded,
            "referral_code": user.referral_code, "consent_ok": user.consent_version == legal.LEGAL_VERSION,
            "legal_version": legal.LEGAL_VERSION}


@router.post("/otp/verify", dependencies=[Depends(ratelimit.limiter("otp-verify", 60, 600))])
async def verify_otp(body: OtpVerify, session: AsyncSession = Depends(get_session)):
    phone = normalize_phone(body.phone)
    if settings.otp_limits_on:
        # перебор 4-значного кода: считаем неудачи за час по ВСЕМ кодам номера (новый запрос кода счётчик не обнуляет)
        fails = (await session.execute(select(func.coalesce(func.sum(OtpCode.attempts), 0)).where(
            OtpCode.phone == phone, OtpCode.created_at > now_utc() - timedelta(hours=1)))).scalar_one()
        if fails >= 10:
            raise api_error(429, "otp_too_often", "Слишком много неверных кодов, попробуйте через час")
    existing = (await session.execute(select(User).where(User.phone == phone))).scalar_one_or_none()
    if settings.consent_required and existing is None and not body.consent:
        # проверяем до списания кода: приложение покажет галочку, и тот же код ещё подойдёт
        raise api_error(422, "consent_required", "Нужно принять условия и дать согласие на обработку данных")
    row = (await session.execute(select(OtpCode).where(
        OtpCode.phone == phone, OtpCode.expires_at > now_utc()).order_by(OtpCode.id.desc()))).scalars().first()
    if row is None or row.attempts >= MAX_ATTEMPTS:
        raise api_error(400, "otp_invalid", "Код недействителен, запросите новый")
    if row.code_hash != _hash(phone, body.code.strip()):
        row.attempts += 1
        await session.commit()
        raise api_error(400, "otp_invalid", "Неверный код")
    await session.delete(row)

    user = (await session.execute(select(User).where(User.phone == phone))).scalar_one_or_none()
    is_new = user is None
    if user is not None and user.deleted_at is not None:
        raise api_error(403, "account_deleted", "Аккаунт удалён")
    if is_new:
        user = User(phone=phone, referral_code=await _unique_code(session))
        session.add(user)
        await session.flush()
        session.add(Profile(user_id=user.id, is_child=False, name=""))
        from app.services.tg_events import on_new_client
        await on_new_client(session, phone)
        if body.referral_code:
            await referrals.apply_code(session, user, body.referral_code)
    if body.consent:
        user.consent_at, user.consent_version = now_utc(), legal.LEGAL_VERSION
    await session.commit()
    return {**create_token_pair(user.id, user.token_version), "is_new": is_new, "user": _user_payload(user)}


async def _unique_code(session: AsyncSession) -> str:
    alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    while True:
        code = "BF" + "".join(secrets.choice(alphabet) for _ in range(5))
        if (await session.execute(select(User.id).where(User.referral_code == code))).first() is None:
            return code


@router.post("/refresh", dependencies=[Depends(ratelimit.limiter("refresh", 60, 60))])
async def refresh(body: RefreshBody, session: AsyncSession = Depends(get_session)):
    data = decode_token(body.refresh_token, "refresh")
    user = await session.get(User, int(data["sub"])) if data else None
    if user is None or user.deleted_at is not None or user.token_version != data.get("ver"):
        raise api_error(401, "token_invalid", "Сессия истекла, войдите снова")
    return create_token_pair(user.id, user.token_version)


@router.post("/logout")
async def logout(user: User = Depends(current_user), session: AsyncSession = Depends(get_session)):
    """Выход на всех устройствах: старые токены перестают действовать."""
    user.token_version += 1
    await session.commit()
    return {"ok": True}
