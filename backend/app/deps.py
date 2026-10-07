from fastapi import Depends, Header, HTTPException
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db import get_session
from app.models import Profile, User
from app.security import decode_token
from app.services.memberships import DomainError


def api_error(status: int, code: str, message: str) -> HTTPException:
    return HTTPException(status_code=status, detail={"code": code, "message": message})


async def current_user(
    authorization: str | None = Header(default=None),
    session: AsyncSession = Depends(get_session),
) -> User:
    if not authorization or not authorization.lower().startswith("bearer "):
        raise api_error(401, "unauthorized", "Требуется авторизация")
    data = decode_token(authorization[7:].strip(), "access")
    if data is None:
        raise api_error(401, "token_invalid", "Токен недействителен или просрочен")
    user = await session.get(User, int(data["sub"]))
    if user is None or user.deleted_at is not None or user.token_version != data.get("ver"):
        raise api_error(401, "token_invalid", "Токен недействителен или просрочен")
    return user


async def own_profile(session: AsyncSession, user: User, profile_id: int | None) -> Profile:
    """Профиль пользователя: свой по умолчанию или ребёнок по id. Чужой — 404."""
    q = select(Profile).where(Profile.user_id == user.id, Profile.deleted_at.is_(None))
    if profile_id is None:
        q = q.where(Profile.is_child.is_(False))
    else:
        q = q.where(Profile.id == profile_id)
    profile = (await session.execute(q.order_by(Profile.id))).scalars().first()
    if profile is None:
        raise api_error(404, "profile_not_found", "Профиль не найден")
    return profile


def domain_http(e: DomainError) -> HTTPException:
    return api_error(e.status, e.code, e.message)
