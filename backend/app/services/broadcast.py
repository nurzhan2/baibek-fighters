"""Адресаты рассылок и уведомлений об изменении расписания."""
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Membership, Profile, User
from app.services.memberships import effective_status, membership_query
from app.services.notifications import notify
from app.timeutil import local_today


async def section_user_ids(session: AsyncSession, section_id: int) -> set[int]:
    """Клиенты секции: у кого действующий абонемент на неё."""
    today = local_today()
    rows = (await session.execute(
        membership_query().where(Membership.section_ids.any(section_id)))).scalars().all()
    pids = {m.profile_id for m in rows if effective_status(m, today) in ("active", "frozen")}
    if not pids:
        return set()
    return set((await session.execute(select(Profile.user_id).where(Profile.id.in_(pids)))).scalars())


async def all_user_ids(session: AsyncSession) -> set[int]:
    return set((await session.execute(select(User.id).where(User.deleted_at.is_(None)))).scalars())


async def phones_user_ids(session: AsyncSession, phones: list[str]) -> set[int]:
    clean = set()
    for p in phones:
        d = "".join(c for c in p if c.isdigit())
        if len(d) == 11 and d[0] in "78":  # 8XXXXXXXXXX и 7XXXXXXXXXX → +7XXXXXXXXXX, как при входе
            d = "7" + d[1:]
        elif len(d) == 10:
            d = "7" + d
        if d:
            clean.add("+" + d)
    if not clean:
        return set()
    return set((await session.execute(select(User.id).where(User.phone.in_(clean)))).scalars())


async def notify_many(session: AsyncSession, user_ids: set[int], kind: str, title: str, body: str,
                      data: dict | None = None) -> int:
    n = 0
    for uid in user_ids:
        if await notify(session, uid, kind, title, body, data=data):
            n += 1
    return n
