"""Первый запуск в проде: python -m app.bootstrap --login owner --password '...'
Создаёт владельца, 6 секций и стартовые тарифы из ТЗ (20 000 ₸ / 12 посещений / 30 дней) и каталог ачивок.
Без демо-клиентов и без известных паролей (в отличие от app.seed). Идемпотентен."""
import argparse
import asyncio
import sys

from sqlalchemy import select

from app.db import SessionLocal, engine
from app.models import Plan, Section, Staff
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


async def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--login", default="owner")
    ap.add_argument("--password", required=True)
    args = ap.parse_args()
    await bootstrap(args.login, args.password)
    await engine.dispose()


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    asyncio.run(main())
