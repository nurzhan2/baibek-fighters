"""Сквозной сценарий этапа s4 на живом сервере (uvicorn :8010 + PostgreSQL из .env).

Новый клиент: вход → онбординг → покупка → QR → скан в админке → списание → стрик →
напоминания о конце абонемента (через ту же функцию, что вызывает планировщик) → истёк → продление → снова скан.

Запуск:  cd backend && .venv\\Scripts\\python scripts\\e2e_scenario.py [http://localhost:8010]
Нужны: сид (`python -m app.seed`) и работающий uvicorn с тем же DATABASE_URL.
"""
import asyncio
import sys as _s
_s.stdout.reconfigure(encoding="utf-8")
import random
import re
import sys
from datetime import timedelta

import httpx

sys.path.insert(0, ".")
from sqlalchemy import select  # noqa: E402

from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine  # noqa: E402
from sqlalchemy.pool import NullPool  # noqa: E402

from app.config import settings  # noqa: E402
from app.models import Attendance, Membership, Profile, User  # noqa: E402
from app.services.reminders import run_reminders  # noqa: E402
from app.timeutil import local_today  # noqa: E402

# каждый asyncio.run() — свой цикл событий, поэтому без пула соединений
SessionLocal = async_sessionmaker(create_async_engine(settings.database_url, poolclass=NullPool), expire_on_commit=False)
BASE = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8010"
PHONE = "+7702" + "".join(random.choice("0123456789") for _ in range(7))
steps: list[str] = []


def ok(msg: str) -> None:
    steps.append(msg)
    print("  ✔", msg)


async def db_fix(phone: str, **changes) -> None:
    """Состояние, которого за один прогон не достичь (конец срока), задаём прямо в БД."""
    async with SessionLocal() as s:
        user = (await s.execute(select(User).where(User.phone == phone))).scalar_one()
        prof = (await s.execute(select(Profile).where(Profile.user_id == user.id, Profile.is_child.is_(False)))).scalar_one()
        m = (await s.execute(select(Membership).where(Membership.profile_id == prof.id, Membership.status == "active")
                             .order_by(Membership.id.desc()))).scalars().first()
        for k, v in changes.items():
            setattr(m, k, v)
        await s.commit()


async def attendance_id(phone: str) -> int:
    async with SessionLocal() as s:
        row = (await s.execute(select(Attendance.id).join(Profile, Profile.id == Attendance.profile_id)
                               .join(User, User.id == Profile.user_id).where(User.phone == phone)
                               .order_by(Attendance.id.desc()))).first()
        return row[0]


async def run_reminder_job() -> dict:
    async with SessionLocal() as s:
        counts = await run_reminders(s)
        await s.commit()
    return counts


def main() -> None:
    api = httpx.Client(base_url=BASE + "/api/v1", timeout=30)
    print(f"Сценарий на {BASE}, клиент {PHONE}")

    # 1. вход
    assert api.post("/auth/otp/request", json={"phone": PHONE}).status_code == 200
    bad = api.post("/auth/otp/verify", json={"phone": PHONE, "code": "9999"})
    assert bad.status_code == 400, bad.text
    v = api.post("/auth/otp/verify", json={"phone": PHONE, "code": "0000"}).json()
    assert v["is_new"] is True and v["user"]["onboarded"] is False
    h = {"Authorization": "Bearer " + v["access_token"]}
    ok("вход по SMS-коду (неверный код отклонён, новый аккаунт создан)")

    # 2. онбординг
    sections = api.get("/sections", headers=h).json()["items"]
    boxing = next(s for s in sections if "Бокс" in s["name"])
    ob = api.post("/me/onboarding", headers=h, json={
        "name": "Сценарий Тестов", "birth_date": "1998-04-12", "gender": "m", "height_cm": 180, "weight_kg": 82.5,
        "experience": "newbie", "goal": "learn", "section_ids": [boxing["id"]]})
    assert ob.status_code == 200 and ob.json()["user"]["onboarded"] is True
    ok("онбординг сохранён")

    # 3. покупка
    plans = api.get("/plans", headers=h).json()["items"]
    plan = next(p for p in plans if p["section_ids"] == [boxing["id"]] and p["visits"] == 12)
    assert plan["price"] == 20000
    buy = api.post("/payments", json={"plan_id": plan["id"]}, headers=h)
    assert buy.status_code == 201, buy.text
    m0 = buy.json()["membership"]
    assert m0["visits_left"] == 12 and m0["status"] == "active"
    pay = api.get("/payments", headers=h).json()["items"]
    assert len(pay) == 1 and pay[0]["amount"] == 20000
    ok("куплен абонемент «%s», 12 посещений, платёж 20 000 ₸ в истории" % m0["name"])

    # 4. QR → скан в админке
    qr = api.get("/me/qr", headers=h).json()
    assert qr["ttl_seconds"] == 60
    admin = httpx.Client(base_url=BASE, timeout=30, follow_redirects=True)
    page = admin.post("/admin/login", data={"login": "admin", "password": "admin123"})
    csrf = re.search(r'name="csrf" value="([^"]+)"', page.text).group(1)
    H = {"x-csrf-token": csrf, "x-requested-with": "fetch"}
    res = admin.post("/admin/scanner/scan", json={"token": qr["token"]}, headers=H).json()
    assert res["ok"], res
    assert res["membership"]["visits_left"] == 11 and res["streak"]["current"] == 1
    assert any(a["code"] == "first_visit" for a in res["new_achievements"])
    ok("QR принят сканером: «Пропущен», остаток 11, стрик 1, ачивка «первая тренировка»")

    # повтор того же QR и без CSRF
    again = admin.post("/admin/scanner/scan", json={"token": qr["token"], "section_id": boxing["id"]}, headers=H).json()
    assert again["code"] == "already_checked_in", again
    assert admin.post("/admin/scanner/scan", json={"token": qr["token"]}, headers={"x-requested-with": "fetch"}).status_code == 403
    forged = admin.post("/admin/scanner/scan", json={"token": qr["token"][:-3] + "AAA"}, headers=H).json()
    assert forged["code"] == "qr_invalid"
    ok("повторная отметка заблокирована, подделанный QR отклонён, POST без CSRF → 403")

    # 5. списание и стрик видны клиенту
    home = api.get("/home", headers=h).json()
    assert home["membership"]["visits_left"] == 11 and home["streak"]["current"] == 1
    assert sum(d["trained"] for d in home["week"]) == 1
    notif = api.get("/notifications", headers=h).json()
    assert any(n["kind"] == "achievement" for n in notif["items"])
    ok("главная: кольцо 11/12, стрик 1, неделя 1 день; ачивка в ленте уведомлений")

    # 6. напоминания о конце абонемента
    today = local_today()
    asyncio.run(db_fix(PHONE, visits_left=2, ends_on=today + timedelta(days=2)))
    counts = asyncio.run(run_reminder_job())
    assert counts["low_visits"] >= 1 and counts["ending"] >= 1, counts
    kinds = {n["kind"] for n in api.get("/notifications", headers=h).json()["items"]}
    assert {"low_visits", "ending"} <= kinds, kinds
    counts2 = asyncio.run(run_reminder_job())
    assert counts2["ending"] == 0 and counts2["low_visits"] == 0, "повторный прогон не должен дублировать пуши"
    ok("напоминания «осталось 2 посещения» и «скоро конец» пришли, повторный прогон не дублирует")

    # 7. срок вышел
    asyncio.run(db_fix(PHONE, ends_on=today - timedelta(days=1)))
    asyncio.run(run_reminder_job())
    kinds = {n["kind"] for n in api.get("/notifications", headers=h).json()["items"]}
    assert "expired" in kinds
    # отмечаем отмену сегодняшней отметки, чтобы проверить отказ именно по сроку
    aid = asyncio.run(attendance_id(PHONE))
    admin.post(f"/admin/journal/{aid}/delete", data={"csrf": csrf})
    home = api.get("/home", headers=h).json()
    assert home["streak"]["current"] == 0, "после отмены отметки стрик пересчитан"
    qr2 = api.get("/me/qr", headers=h).json()
    rej = admin.post("/admin/scanner/scan", json={"token": qr2["token"]}, headers=H).json()
    assert rej["code"] == "expired" and rej["sell_url"], rej
    ok("абонемент истёк: пуш «закончился», сканер показывает красный экран с кнопкой «Продать/продлить»")

    # 8. продление
    buy2 = api.post("/payments", json={"plan_id": plan["id"]}, headers=h)
    assert buy2.status_code == 201
    qr3 = api.get("/me/qr", headers=h).json()
    res3 = admin.post("/admin/scanner/scan", json={"token": qr3["token"]}, headers=H).json()
    assert res3["ok"] and res3["membership"]["visits_left"] == 11, res3
    assert res3["streak"]["current"] == 1
    ok("продление: новый абонемент 12/12, скан проходит, остаток 11")

    # 9. продажа администратором (наличные) и чужой доступ
    cl = admin.get("/admin/clients?q=" + PHONE[-7:]).text
    assert "Сценарий Тестов" in cl
    ok("клиент найден в админке по номеру")

    print(f"\nСценарий пройден: {len(steps)} шагов OK")


if __name__ == "__main__":
    main()
