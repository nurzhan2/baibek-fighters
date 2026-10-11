"""Аналитика владельца (s11): цифры на фикстурах, права, экспорт в Excel, отметка «обзвонен»."""
import io
from datetime import time, timedelta

import openpyxl
import pytest

from app.models import (Attendance, AuditLog, CallMark, Membership, Payment, Profile, SectionTrainer, Trainer,
                        TrialRequest)
from app.services import analytics as an
from app.timeutil import combine_local, local_today
from tests.helpers import make_plan, make_section, make_slot, make_staff, make_user
from tests.test_admin import admin_login, hdr

TODAY = local_today()


def at(days_ago: int, hh: int = 12, mm: int = 0):
    return combine_local(TODAY - timedelta(days=days_ago), time(hh, mm))


async def _world(db) -> dict:
    """Маленький зал с заранее посчитанными ответами (см. комментарии у каждого ассерта)."""
    owner = await make_staff(db, "owner")
    admin = await make_staff(db, "admin")
    t1 = Trainer(name="Тренер Бокса")
    db.add(t1)
    await db.flush()
    boxing = await make_section(db, "Бокс", capacity=10)
    kids = await make_section(db, "Дети", is_kids=True)
    db.add(SectionTrainer(section_id=boxing.id, trainer_id=t1.id))
    slots = {wd: await make_slot(db, boxing, wd, "18:00", "19:30", trainer=t1) for wd in range(7)}
    plan = await make_plan(db, [boxing], price=20000)
    combo = await make_plan(db, [boxing, kids], price=30000)

    u1, p1 = await make_user(db, "+77010000001", "Алия")
    u2, p2 = await make_user(db, "+77010000002", "Берик")
    c1 = Profile(user_id=u1.id, name="Дана", is_child=True, created_at=at(100))
    db.add(c1)
    p1.created_at, p2.created_at = at(3), at(60)
    await db.flush()

    def mem(profile, name, created, ends, left, sections):
        m = Membership(profile_id=profile.id, name=name, section_ids=[s.id for s in sections], visits_total=12,
                       visits_left=left, duration_days=30, starts_on=ends - timedelta(days=30), ends_on=ends,
                       created_at=created)
        db.add(m)
        return m

    mem(p1, "Бокс 12", at(2), TODAY + timedelta(days=2), 5, [boxing])          # активен, кончается через 2 дня
    mem(p2, "Комбо старый", at(40), TODAY - timedelta(days=10), 0, [boxing, kids])  # кончился в периоде…
    mem(p2, "Комбо", at(12), TODAY + timedelta(days=20), None, [boxing, kids])  # …и продлён
    mem(c1, "Дети 8", at(35), TODAY - timedelta(days=5), 2, [kids])             # кончился, не продлён
    await db.flush()

    def pay(profile, user, p_, amount, days_ago, method, staff=None, status="paid"):
        db.add(Payment(user_id=user.id, profile_id=profile.id, plan_id=p_.id, amount=amount, method=method,
                       status=status, staff_id=staff.id if staff else None, section_ids=list(p_.section_ids),
                       created_at=at(days_ago), paid_at=at(days_ago) if status == "paid" else None))

    pay(p1, u1, plan, 20000, 2, "cash", admin)
    pay(p2, u2, combo, 30000, 5, "kaspi")            # онлайн, комбо: по 15 000 на Бокс и Дети
    pay(p1, u1, plan, 10000, 40, "cash", admin)      # прошлый период
    pay(p2, u2, plan, 20000, 1, "cash", admin, status="pending")  # продажа без оплаты
    pay(c1, u1, plan, 0, 1, "cash", admin)           # ноль тенге — тоже в контроль

    def att(profile, section, days_ago, hh, mm, method="qr", slot=True):
        d = TODAY - timedelta(days=days_ago)
        db.add(Attendance(profile_id=profile.id, section_id=section.id, date=d, checked_at=at(days_ago, hh, mm),
                          method=method, staff_id=admin.id,
                          slot_id=slots[d.weekday()].id if slot else None))

    att(p1, boxing, 1, 18, 5)                         # по расписанию
    att(p1, kids, 1, 18, 30, "manual", slot=False)    # у «Детей» нет занятий → вне расписания; и дважды за день
    att(p2, boxing, 3, 3, 0, slot=False)              # 03:00 — вне расписания
    att(c1, boxing, 40, 18, 10)                       # последний визит 40 дней назад → «ушла» в этом периоде

    db.add(TrialRequest(name="Аня", phone="+7 700 555 00 00", section_id=boxing.id, created_at=at(3)))
    db.add(TrialRequest(name="Берик", phone="+77010000002", section_id=boxing.id, created_at=at(7)))
    db.add(AuditLog(staff_id=admin.id, action="grant_visits", target="membership:1", details="+3", created_at=at(1)))
    await db.commit()
    return {"owner": owner, "admin": admin, "boxing": boxing, "kids": kids, "t1": t1, "p1": p1, "p2": p2, "c1": c1}


async def test_money_numbers(db):
    w = await _world(db)
    f = await an.make_filters(db, "month")
    d = await an.money(db, f)
    assert (d["total"], d["count"], d["avg"]) == (50000, 3, 16667)  # бесплатная продажа — тоже продажа
    assert d["prev_total"] == 10000 and d["d_total"] == 400.0
    sec = {r[0]: r[2] for r in d["tables"][0].rows}
    assert sec == {"Бокс": 35000, "Дети": 15000}  # комбо делится поровну
    assert sum(sec.values()) == d["total"]
    methods = {r[0]: r[2] for r in d["tables"][2].rows}
    assert methods == {"наличные": 20000, "Kaspi Pay": 30000}
    staff = {r[0]: r[2] for r in d["tables"][3].rows}
    assert staff == {"Admin": 20000, "Онлайн (приложение)": 30000}
    assert d["ai"] == 0
    assert sum(d["chart_days"]["values"]) == 50000

    # фильтр по секции «Дети»: только комбо
    f = await an.make_filters(db, "month", section_id=w["kids"].id)
    assert (await an.money(db, f))["total"] == 30000
    # «сегодня»: продаж нет
    assert (await an.money(db, await an.make_filters(db, "today")))["total"] == 0
    # произвольный период, захватывающий прошлую продажу
    f = await an.make_filters(db, "custom", TODAY - timedelta(days=45), TODAY - timedelta(days=35))
    assert (await an.money(db, f))["total"] == 10000


async def test_client_kpis_and_table(db):
    w = await _world(db)
    f = await an.make_filters(db, "month")
    k = await an.client_kpis(db, f, away_days=30)
    assert k["total"] == 3 and k["kids"] == 1
    assert k["active"] == 2 and k["active_kids"] == 0  # Алия и Берик; у Даны абонемент кончился
    assert k["new"] == 1  # Алия создана 3 дня назад
    assert k["churn"] == 1  # Дана: последний визит 40 дней назад, рубеж 30 дней — 10 дней назад
    assert (k["ended"], k["renewed"], k["renew_pct"]) == (2, 1, 50.0)
    assert k["payers"] == 2 and k["ltv"] == 30000  # (20 000 + 10 000 + 30 000) / 2

    t = await an.clients_table(db, f, sort="ltv")
    assert t.total == 3 and t.rows[0][0] in ("Алия", "Берик")
    assert (await an.clients_table(db, f, kind="kids")).total == 1
    assert (await an.clients_table(db, f, q="0000002")).rows[0][0] == "Берик"
    assert (await an.clients_table(db, f, state="none")).rows[0][0] == "Дана"
    assert (await an.clients_table(db, f, state="away", away_days=30)).rows[0][0] == "Дана"
    # тренер Бокса видит всех, кто в Боксе (у Даны был визит в Бокс)
    f = await an.make_filters(db, "month", trainer_id=w["t1"].id)
    assert f.secs == [w["boxing"].id]
    assert (await an.clients_table(db, f)).total == 3


async def test_attendance_trainers_funnel(db):
    w = await _world(db)
    f = await an.make_filters(db, "month")
    a = await an.attendance(db, f)
    assert a["total"] == 3 and a["uniq"] == 2
    wd = (TODAY - timedelta(days=1)).weekday()
    assert a["heat"][wd][18] == 2
    load = {r[0]: r for r in a["tables"][1].rows}
    # 30 занятий Бокса (каждый день, сегодняшнее тоже), 1 отметка привязана к занятию
    assert load["Бокс"][1] == 30 and load["Бокс"][2] == 1

    tr = await an.trainers(db, f)
    row = tr["tables"][0].rows[0]
    assert row[0] == "Тренер Бокса" and row[1] == 30 and row[2] == 1 and row[5] == 1

    fn = await an.funnel(db, f)
    # две заявки; Берик оплатил после своей заявки (заявка 7 дней назад, оплата 5 дней назад)
    assert [s["v"] for s in fn["trial"]] == [2, 1, 0]


async def test_suspicious_and_calls(db):
    w = await _world(db)
    f = await an.make_filters(db, "month")
    s = await an.suspicious(db, f)
    assert s["off"] == 2
    assert s["double"] == 1
    reasons = sorted(r[5] for r in s["tables"][2].rows)
    assert reasons == ["без оплаты", "статус «pending»", "сумма 0"]

    c = await an.calls(db, f, away_days=14)
    assert [r["name"] for r in c["ending"]] == ["Алия"]
    assert [r["name"] for r in c["away"]] == ["Дана"]
    assert [r["name"] for r in c["trial"]] == ["Аня"]  # Берик уже купил


async def test_owner_only(client, db):
    w = await _world(db)
    await make_staff(db, "trainer", login="tr", trainer=w["t1"])
    await db.commit()
    for login_ in ("admin", "tr"):
        await admin_login(client, login_)
        for url in ("/admin/analytics/money", "/admin/analytics/calls", "/admin/analytics/clients/export"):
            r = await client.get(url, follow_redirects=False)
            assert r.status_code == 403, (login_, url)
        r = await client.post("/admin/analytics/calls/mark", json={"kind": "ending", "ref_id": 1},
                              headers=hdr((await client.get("/admin/")).text.split('name="csrf" value="')[1].split('"')[0]))
        assert r.status_code == 403
        assert "/admin/analytics" not in (await client.get("/admin/")).text
        client.cookies.clear()


@pytest.mark.parametrize("tab", ["money", "clients", "attendance", "trainers", "funnel", "control", "calls"])
async def test_tabs_render_and_export(client, db, tab):
    await _world(db)
    await admin_login(client, "owner")
    for q in ("", "?period=today", "?period=week", "?period=custom&start=2020-01-01&end=2020-02-01",
              "?period=month&section_id=1&trainer_id=1", "?section_id=&trainer_id=&period=bogus"):
        r = await client.get(f"/admin/analytics/{tab}{q}")
        assert r.status_code == 200, (tab, q, r.text[:500])
        assert "Аналитика" in r.text
    r = await client.get(f"/admin/analytics/{tab}/export")
    assert r.status_code == 200
    assert r.headers["content-type"].startswith("application/vnd.openxmlformats")
    wb = openpyxl.load_workbook(io.BytesIO(r.content))
    assert wb.sheetnames


async def test_export_matches_screen(client, db):
    await _world(db)
    await admin_login(client, "owner")
    r = await client.get("/admin/analytics/money/export?table=money_sections")
    ws = openpyxl.load_workbook(io.BytesIO(r.content)).active
    vals = {ws.cell(row=i, column=1).value: ws.cell(row=i, column=3).value for i in range(4, ws.max_row + 1)}
    assert vals == {"Бокс": 35000, "Дети": 15000}
    r = await client.get("/admin/analytics/clients/export?q=Берик")
    ws = openpyxl.load_workbook(io.BytesIO(r.content)).active
    assert ws.max_row == 4 and ws.cell(row=4, column=2).value == "+77010000002"


async def test_call_mark(client, db):
    w = await _world(db)
    csrf = await admin_login(client, "owner")
    r = await client.post("/admin/analytics/calls/mark", json={"kind": "trial", "ref_id": 1}, headers=hdr(csrf))
    assert r.status_code == 200 and r.json()["marked"]
    assert (await db.get(TrialRequest, 1)).status == "contacted"
    r = await client.post("/admin/analytics/calls/mark", json={"kind": "ending", "ref_id": w["p1"].id}, headers=hdr(csrf))
    page = (await client.get("/admin/analytics/calls")).text
    assert "✓ обзвонен" in page
    r = await client.post("/admin/analytics/calls/mark", json={"kind": "ending", "ref_id": w["p1"].id, "undo": True},
                          headers=hdr(csrf))
    assert r.json()["marked"] is False
    from sqlalchemy import func, select
    assert (await db.execute(select(func.count()).select_from(CallMark))).scalar_one() == 1
    r = await client.post("/admin/analytics/calls/mark", json={"kind": "bogus", "ref_id": 1}, headers=hdr(csrf))
    assert r.status_code == 422


async def test_dashboard_kpis(client, db):
    await _world(db)
    await admin_login(client, "owner")
    r = await client.get("/admin/?days=30")
    assert r.status_code == 200
    from app.admin.common import money
    assert money(50000) in r.text  # выручка за 30 дней — та же цифра, что в аналитике
    client.cookies.clear()
    await admin_login(client, "admin")
    r = await client.get("/admin/")
    assert r.status_code == 200 and money(50000) not in r.text and "Выручка" not in r.text
