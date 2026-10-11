import io
from datetime import time, timedelta

from PIL import Image

from app.models import Plan, Profile, ScheduleSlot, Section, Staff, User
from app.security import hash_password
from app.timeutil import local_today


async def make_section(db, name="Бокс", **kw) -> Section:
    s = Section(name=name, **kw)
    db.add(s)
    await db.flush()
    return s


async def make_plan(db, sections, price=20000, visits=12, days=30, **kw) -> Plan:
    p = Plan(name=f"{sections[0].name} 12", section_ids=[s.id for s in sections], price=price, visits=visits,
             duration_days=days, **kw)
    db.add(p)
    await db.flush()
    return p


async def make_slot(db, section, weekday, start="18:00", end="19:30", valid_from=None, trainer=None):
    h, m = map(int, start.split(":"))
    h2, m2 = map(int, end.split(":"))
    s = ScheduleSlot(section_id=section.id, weekday=weekday, start_time=time(h, m), end_time=time(h2, m2),
                     valid_from=valid_from or local_today() - timedelta(days=200),
                     trainer_id=trainer.id if trainer else None)
    db.add(s)
    await db.flush()
    return s


async def make_user(db, phone="+77001112233", name="Тест") -> tuple[User, Profile]:
    u = User(phone=phone, referral_code="T" + phone[-6:])
    db.add(u)
    await db.flush()
    p = Profile(user_id=u.id, name=name)
    db.add(p)
    await db.commit()  # без коммита логин через API (другая сессия) повис бы на уникальном индексе телефона
    return u, p


async def make_staff(db, role="admin", login=None, trainer=None) -> Staff:
    st = Staff(login=login or role, password_hash=hash_password("pass1234"), name=role.title(), role=role,
               trainer_id=trainer.id if trainer else None)
    db.add(st)
    await db.flush()
    return st


async def login(client, phone="+77001112233") -> dict:
    r = await client.post("/api/v1/auth/otp/request", json={"phone": phone})
    assert r.status_code == 200, r.text
    r = await client.post("/api/v1/auth/otp/verify", json={"phone": phone, "code": "0000"})
    assert r.status_code == 200, r.text
    return {"Authorization": "Bearer " + r.json()["access_token"]}


def image_bytes(w: int = 40, h: int = 30, fmt: str = "PNG", mode: str = "RGB") -> bytes:
    """Настоящая картинка: сервер теперь открывает и перекодирует загрузки, сигнатуры мало."""
    buf = io.BytesIO()
    Image.new(mode, (w, h), (200, 30, 30) if mode == "RGB" else (200, 30, 30, 120)).save(buf, fmt)
    return buf.getvalue()


async def make_equipment(db, name="Тренажёр", muscle="ноги", **kw):
    from app.models import Equipment
    e = Equipment(name=name, muscle_group=muscle, quantity=kw.pop("quantity", 1), **kw)
    db.add(e)
    await db.commit()
    return e


async def subscribe_user(db, user_id, days=30, status="active", platform="google", ref=None):
    """Действующая подписка ИИ в обход стора (проверка покупок тестируется отдельно в test_iap.py)."""
    from datetime import datetime, timedelta, timezone
    from app.models import AiSubscription
    db.add(AiSubscription(user_id=user_id, platform=platform, store_ref=ref or f"tok-{user_id}",
                          product_id="ai_monthly", status=status,
                          expires_at=datetime.now(timezone.utc) + timedelta(days=days), auto_renew=True))
    await db.commit()
