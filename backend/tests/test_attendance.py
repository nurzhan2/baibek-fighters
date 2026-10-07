import asyncio
import time
from datetime import datetime, timedelta

from sqlalchemy import func, select

from app.models import Attendance, Membership, MembershipFreeze
from app.security import make_qr_token
from app.services.attendance import check_in
from app.services.memberships import create_membership
from app.timeutil import TZ, local_today
from tests.conftest import Session
from tests.helpers import login, make_plan, make_section, make_slot, make_user


async def _setup(db, visits=12, **plan_kw):
    box = await make_section(db)
    plan = await make_plan(db, [box], visits=visits, **plan_kw)
    user, profile = await make_user(db)
    m = await create_membership(db, profile, plan)
    await db.commit()
    return box, plan, profile, m


async def test_scan_token_from_api_checks_in(client, db):
    box = await make_section(db)
    plan = await make_plan(db, [box])
    await db.commit()
    h = await login(client)
    await client.post("/api/v1/payments", json={"plan_id": plan.id}, headers=h)
    qr = (await client.get("/api/v1/me/qr", headers=h)).json()
    assert qr["ttl_seconds"] == 60 and qr["token"].startswith("bf1.")
    res = await check_in(db, token=qr["token"])
    await db.commit()
    assert res["ok"] and res["membership"]["visits_left"] == 11
    assert res["streak"]["current"] == 1 and res["section"]["id"] == box.id
    assert any(a["code"] == "first_visit" for a in res["new_achievements"])
    home = (await client.get("/api/v1/home", headers=h)).json()
    assert home["membership"]["visits_left"] == 11 and home["streak"]["current"] == 1
    assert sum(d["trained"] for d in home["week"]) == 1


async def test_qr_expired_and_forged(db):
    _, _, profile, _ = await _setup(db)
    token, _exp = make_qr_token(profile.id)
    r = await check_in(db, token=token, token_now=time.time() + 120)
    assert not r["ok"] and r["code"] == "qr_expired"
    # подмена profile_id при сохранённой подписи
    parts = token.split(".")
    parts[1] = str(profile.id + 1)
    assert (await check_in(db, token=".".join(parts)))["code"] == "qr_invalid"
    # подмена срока
    parts = token.split(".")
    parts[2] = str(int(parts[2]) + 3600)
    assert (await check_in(db, token=".".join(parts)))["code"] == "qr_invalid"
    assert (await check_in(db, token="garbage"))["code"] == "qr_invalid"
    assert (await db.execute(select(func.count()).select_from(Attendance))).scalar_one() == 0


async def test_double_checkin_blocked_and_single_deduction(db):
    _, _, profile, m = await _setup(db)
    token, _ = make_qr_token(profile.id)
    assert (await check_in(db, token=token))["ok"]
    again = await check_in(db, token=token)
    await db.commit()
    assert again["code"] == "already_checked_in" and not again["ok"]
    await db.refresh(m)
    assert m.visits_left == 11


async def test_parallel_scans_only_one_visit(db):
    _, _, profile, m = await _setup(db)

    async def scan():
        async with Session() as s:
            r = await check_in(s, profile_id=profile.id)
            await s.commit()
            return r["code"]

    codes = await asyncio.gather(scan(), scan(), scan())
    assert sorted(codes).count("ok") == 1
    async with Session() as s:
        assert (await s.get(Membership, m.id)).visits_left == 11


async def test_rejections(db):
    _, plan, profile, m = await _setup(db)
    # истёк срок
    m.ends_on = local_today() - timedelta(days=1)
    await db.commit()
    r = await check_in(db, profile_id=profile.id)
    assert r["code"] == "expired"
    # заморожен
    m.ends_on = local_today() + timedelta(days=10)
    db.add(MembershipFreeze(membership_id=m.id, start_date=local_today(), days=5,
                            end_date=local_today() + timedelta(days=4), status="approved"))
    await db.commit()
    assert (await check_in(db, profile_id=profile.id))["code"] == "frozen"
    # нет посещений
    await db.execute(MembershipFreeze.__table__.delete())
    m.visits_left = 0
    await db.commit()
    assert (await check_in(db, profile_id=profile.id))["code"] == "no_visits"
    # вообще нет абонемента
    _, other = await make_user(db, "+77009998877")
    await db.commit()
    assert (await check_in(db, profile_id=other.id))["code"] == "no_membership"


async def test_unlimited_does_not_deduct(db):
    _, _, profile, m = await _setup(db, visits=None)
    assert (await check_in(db, profile_id=profile.id))["ok"]
    await db.commit()
    await db.refresh(m)
    assert m.visits_left is None


async def test_start_on_first_visit(db):
    _, _, profile, m = await _setup(db, start_on_first_visit=True)
    assert m.starts_on is None and m.ends_on is None
    assert (await check_in(db, profile_id=profile.id))["ok"]
    await db.commit()
    await db.refresh(m)
    assert m.starts_on == local_today() and m.ends_on == local_today() + timedelta(days=30)


async def test_combo_membership_choose_section_and_current_slot(db):
    box = await make_section(db, "Бокс")
    mma = await make_section(db, "ММА")
    plan = await make_plan(db, [box, mma])
    _, profile = await make_user(db)
    await create_membership(db, profile, plan)
    today = local_today()
    await make_slot(db, mma, today.weekday(), "18:00", "19:30")
    await db.commit()

    noon = datetime.combine(today, datetime.min.time(), tzinfo=TZ).replace(hour=12)
    r = await check_in(db, profile_id=profile.id, now=noon)
    assert r["code"] == "choose_section" and len(r["options"]) == 2

    evening = noon.replace(hour=18, minute=10)  # идёт занятие ММА → выбирается само
    r = await check_in(db, profile_id=profile.id, now=evening)
    assert r["ok"] and r["section"]["id"] == mma.id

    # в тот же день на другую секцию отметиться можно (одна отметка на секцию)
    r = await check_in(db, profile_id=profile.id, section_id=box.id, now=evening)
    assert r["ok"] and r["section"]["id"] == box.id
    assert (await check_in(db, profile_id=profile.id, section_id=box.id, now=evening))["code"] == "already_checked_in"
    await db.commit()


async def test_wrong_section_rejected(db):
    box = await make_section(db, "Бокс")
    other = await make_section(db, "Борьба")
    plan = await make_plan(db, [box])
    _, profile = await make_user(db)
    await create_membership(db, profile, plan)
    await db.commit()
    r = await check_in(db, profile_id=profile.id, section_id=other.id)
    assert r["code"] == "no_membership"
