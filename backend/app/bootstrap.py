"""Первый запуск в проде: python -m app.bootstrap --login owner --password '...'
Создаёт владельца, 6 секций и стартовые тарифы из ТЗ (20 000 ₸ / 12 посещений / 30 дней) и каталог ачивок.
Без демо-клиентов и без известных паролей (в отличие от app.seed). Идемпотентен."""
import argparse
import asyncio
import sys

from sqlalchemy import select

from app.db import SessionLocal, engine
from app.models import Plan, Profile, Section, Staff
from app.security import hash_password
from app.services import achievements

SECTIONS = [("ММА", "#E10600", "sports_mma"), ("Бокс", "#F5B301", "sports_kabaddi"),
            ("Вольная борьба", "#3b82f6", "sports_gymnastics"), ("Кикбоксинг", "#a855f7", "sports_martial_arts"),
            ("Грэпплинг", "#10b981", "sports_handball"), ("Детские группы", "#f97316", "child_care")]


async def bootstrap(login: str, password: str) -> None:
    if len(password) < 10:
        raise SystemExit("Пароль владельца — не короче 10 символов")
    async with SessionLocal() as s:
        if (await s.execute(select(Staff.id).where(Staff.login == login))).first() is None:
            s.add(Staff(login=login, password_hash=hash_password(password), name="Владелец", role="owner"))
            print(f"Создан владелец «{login}»")
        if (await s.execute(select(Section.id).limit(1))).first() is None:
            for i, (name, color, icon) in enumerate(SECTIONS):
                kids = name == "Детские группы"
                sec = Section(name=name, name_kk={"Вольная борьба": "Еркін күрес", "Детские группы": "Балалар топтары"}.get(name, ""),
                              color=color, icon=icon, sort=i, is_kids=kids, description=f"Секция «{name}»")
                s.add(sec)
                await s.flush()
                s.add(Plan(name=f"{name} · 12 занятий", section_ids=[sec.id], price=20000, visits=12,
                           duration_days=30, sort=i, audience="kids" if kids else "all"))
            print("Созданы 6 секций и тарифы 20 000 ₸ / 12 посещений / 30 дней — поправьте в админке")
        await achievements.ensure_catalog(s)
        await s.commit()


async def review_account() -> None:
    """Демо-аккаунт для ревью Apple/Google: вход по REVIEW_PHONE + REVIEW_CODE (SMS не отправляется).
    Абонемент на 12 посещений и 3 отметки, чтобы экраны не были пустыми. Идемпотентен."""
    from datetime import timedelta

    from app.config import settings
    from app.models import Attendance, User
    from app.routers.auth import normalize_phone
    from app.services import legal
    from app.services.memberships import create_membership
    from app.services.streaks import recalculate
    from app.timeutil import local_today, now_utc

    if not settings.review_account_on:
        raise SystemExit("Задайте REVIEW_PHONE и REVIEW_CODE в .env")
    phone = normalize_phone(settings.review_phone)
    async with SessionLocal() as s:
        if (await s.execute(select(User.id).where(User.phone == phone))).first() is not None:
            print("Демо-аккаунт для ревью уже есть")
            return
        plan = (await s.execute(select(Plan).where(Plan.active.is_(True), Plan.audience != "kids")
                                .order_by(Plan.sort, Plan.id))).scalars().first()
        if plan is None:
            raise SystemExit("Сначала создайте тарифы (python -m app.bootstrap --password ...)")
        user = User(phone=phone, referral_code="BFREVIEW", onboarded=True, consent_at=now_utc(),
                    consent_version=legal.LEGAL_VERSION)
        s.add(user)
        await s.flush()
        profile = Profile(user_id=user.id, is_child=False, name="Demo Reviewer")
        s.add(profile)
        await s.flush()
        m = await create_membership(s, profile, plan)
        today = local_today()
        for back in (6, 3, 1):
            s.add(Attendance(profile_id=profile.id, membership_id=m.id, section_id=plan.section_ids[0],
                             date=today - timedelta(days=back), method="manual"))
            if m.visits_left:
                m.visits_left -= 1
        await s.flush()
        await recalculate(s, profile.id)
        await s.commit()
        print(f"Демо-аккаунт для ревью создан: {phone}")


async def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--login", default="owner")
    ap.add_argument("--password")
    ap.add_argument("--review-account", action="store_true", help="создать демо-аккаунт для ревью сторов")
    args = ap.parse_args()
    if args.review_account:
        await review_account()
        await engine.dispose()
        return
    if not args.password:
        raise SystemExit("Укажите --password")
    await bootstrap(args.login, args.password)
    await engine.dispose()


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    asyncio.run(main())
