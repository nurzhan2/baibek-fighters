"""Регрессии мини-аудита s14 (всё новое из s9–s13 на бэкенде и в админке), см. docs/BUGS.md, раздел s14."""
import asyncio

import pytest
from httpx import ASGITransport, AsyncClient
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError

from app.main import app
from app.models import ImportBatch, Membership, Payment, Profile, TrainerNote
from tests.helpers import make_plan, make_section, make_staff, make_user
from tests.test_admin import admin_login, hdr
from tests.test_import import do_import, future, setup, upload, xlsx
from tests.test_iap import play  # noqa: F401 — фикстура заглушки Google Play

API = "/api/v1/staff"


async def _staff_h(client, ident="admin") -> dict:
    r = await client.post(f"{API}/auth/login", json={"login": ident, "password": "pass1234"})
    assert r.status_code == 200, r.text
    return {"Authorization": "Bearer " + r.json()["access_token"]}


async def _shop(db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box], price=20000)
    _, p1 = await make_user(db, "+77001110001", "Клиент А")
    _, p2 = await make_user(db, "+77001110002", "Клиент Б")
    await make_staff(db, "admin")
    await db.commit()
    return plan.id, p1.id, p2.id


# ---------- P1: идемпотентность продажи в Baibek Staff ----------
async def test_sale_request_id_reused_for_other_client_is_conflict(client, db):
    plan_id, a, b = await _shop(db)
    h = await _staff_h(client)
    body = {"profile_id": a, "plan_id": plan_id, "method": "cash", "request_id": "req-0001"}
    first = await client.post(f"{API}/sales", headers=h, json=body)
    assert first.status_code == 201
    again = await client.post(f"{API}/sales", headers=h, json=body)  # тот же запрос — тот же чек
    assert again.status_code == 201 and again.json()["replayed"] and again.json()["number"] == first.json()["number"]
    assert again.json()["client"]["id"] == a
    # раньше: чек первой продажи, но с именем клиента Б — по чужому request_id
    other = await client.post(f"{API}/sales", headers=h, json={**body, "profile_id": b})
    assert other.status_code == 409 and other.json()["error"]["code"] == "request_id_conflict"
    assert (await db.execute(select(func.count()).select_from(Payment))).scalar_one() == 1


async def test_sale_double_tap_in_parallel_makes_one_payment(client, db):
    plan_id, a, _ = await _shop(db)
    h = await _staff_h(client)
    body = {"profile_id": a, "plan_id": plan_id, "method": "kaspi_qr", "request_id": "req-parallel"}
    rs = await asyncio.gather(*[client.post(f"{API}/sales", headers=h, json=body) for _ in range(3)])
    assert all(r.status_code == 201 for r in rs), [r.text for r in rs]
    assert len({r.json()["payment_id"] for r in rs}) == 1
    assert (await db.execute(select(func.count()).select_from(Payment))).scalar_one() == 1
    assert (await db.execute(select(func.count()).select_from(Membership))).scalar_one() == 1


async def test_payment_external_id_is_unique(db):
    db.add_all([Payment(amount=1, method="cash", status="paid", external_id="staff:x", section_ids=[]),
                Payment(amount=1, method="cash", status="paid", external_id="staff:x", section_ids=[])])
    with pytest.raises(IntegrityError):
        await db.commit()


# ---------- P2: валидация Baibek Staff ----------
async def test_staff_blank_names_notes_and_far_days_rejected(client, db):
    _, a, _ = await _shop(db)
    h = await _staff_h(client)
    assert (await client.post(f"{API}/clients", headers=h, json={"phone": "8 777 000 11 22", "name": "   "})).status_code == 422
    assert (await client.post(f"{API}/clients/{a}/children", headers=h, json={"name": " \t "})).status_code == 422
    assert (await client.post(f"{API}/clients/{a}/notes", headers=h, json={"text": "   "})).status_code == 422
    assert (await db.execute(select(func.count()).select_from(TrainerNote))).scalar_one() == 0
    # имя с пробелами по краям и казахскими буквами — сохраняется без пробелов
    r = await client.post(f"{API}/clients", headers=h, json={"phone": "+7 777 000 11 23", "name": "  Әлия Нұрлан  "})
    assert r.status_code == 201 and r.json()["name"] == "Әлия Нұрлан" and r.json()["phone"] == "+77770001123"
    for path in ("today", "classes"):
        for d in ("9999-12-31", "0001-01-01"):
            r = await client.get(f"{API}/{path}?day={d}", headers=h)
            assert r.status_code == 422 and r.json()["error"]["code"] == "bad_day", (path, d)
        assert (await client.get(f"{API}/{path}", headers=h)).status_code == 200


# ---------- P3, P4, P5: импорт клиентов ----------
async def test_import_rejects_typo_year_in_end_date(client, db):
    _, _, _, csrf = await setup(client, db)
    rows = [["Опечатка Год", "8 777 123 45 01", None, "Бокс", None, 5, "01.01.2205", None, None],
            ["Давно Истёк", "8 777 123 45 02", None, "Бокс", None, 5, "01.01.1999", None, None],
            ["Нормальный", "8 777 123 45 03", None, "Бокс", None, 5, future(), None, None]]
    _, r = await do_import(client, csrf, xlsx(rows))
    assert r.status_code == 303
    batch = (await db.execute(select(ImportBatch))).scalar_one()
    probs = {p["name"]: p for p in batch.report["problems"]}
    assert probs["Опечатка Год"]["status"] == "error" and "год" in " ".join(probs["Опечатка Год"]["messages"])
    assert probs["Давно Истёк"]["status"] == "error"
    assert batch.report["counts"]["create"] == 1
    ends = (await db.execute(select(Membership.ends_on))).scalars().all()
    assert len(ends) == 1 and ends[0].year < 2100


async def test_import_apply_twice_is_friendly_and_single(client, db):
    _, _, _, csrf = await setup(client, db)
    data = xlsx([["Двойной Клик", "8 777 555 00 01", None, "Бокс", None, 5, future(), None, None]])
    token, r = await do_import(client, csrf, data)
    assert r.status_code == 303 and "/admin/import/batch/" in r.headers["location"]
    r2 = await client.post(f"/admin/import/apply/{token}", data={"csrf": csrf}, follow_redirects=False)
    assert r2.status_code == 303 and r2.headers["location"] == "/admin/import"  # раньше — JSON 404
    page = await client.get("/admin/import")
    assert "уже применён" in page.text
    assert (await db.execute(select(func.count()).select_from(ImportBatch))).scalar_one() == 1


async def test_import_apply_parallel_double_click_imports_once(client, db):
    _, _, _, csrf = await setup(client, db)
    data = xlsx([["Параллельный", "8 777 555 00 02", None, "Бокс", None, 5, future(), None, None]])
    r = await upload(client, csrf, data)
    token = r.headers["location"].rsplit("/", 1)[1]
    rs = await asyncio.gather(*[client.post(f"/admin/import/apply/{token}", data={"csrf": csrf},
                                            follow_redirects=False) for _ in range(2)])
    assert sorted(r.headers["location"].startswith("/admin/import/batch/") for r in rs) == [False, True]
    assert (await db.execute(select(func.count()).select_from(ImportBatch))).scalar_one() == 1


async def test_import_failed_mapping_keeps_draft(client, db):
    _, _, _, csrf = await setup(client, db)
    r = await upload(client, csrf, xlsx([["Кто-то", "8 777 555 00 03", None, None, None, None, None, None, None]]))
    token = r.headers["location"].rsplit("/", 1)[1]
    bad = await client.post(f"/admin/import/apply/{token}", data={"csrf": csrf, "map_name": "", "map_phone": "1"},
                            follow_redirects=False)
    assert bad.headers["location"] == f"/admin/import/preview/{token}"  # ошибка сопоставления — черновик цел
    ok = await client.post(f"/admin/import/apply/{token}", data={"csrf": csrf}, follow_redirects=False)
    assert "/admin/import/batch/" in ok.headers["location"]


@pytest.mark.parametrize("name", ["İlyas Ərlan", "ӘЛИЯ НҰРЛАН", "Straße Kid"])
async def test_repeat_import_does_not_duplicate_child(client, db, name):
    _, _, _, csrf = await setup(client, db)
    rows = [[name, None, None, "Бокс", None, 5, future(), "8 777 123 45 67", None]]
    await do_import(client, csrf, xlsx(rows))
    await do_import(client, csrf, xlsx(rows))
    kids = (await db.execute(select(func.count()).select_from(Profile).where(Profile.is_child.is_(True)))).scalar_one()
    assert kids == 1  # раньше «İlyas» (lower() в PostgreSQL ≠ Python) создавался второй раз


# ---------- P6: понятные страницы ошибок админки ----------
async def test_admin_error_pages_are_friendly_html(client, db):
    await make_staff(db, "admin")
    await db.commit()
    await admin_login(client)
    for url, code, text in [("/admin/nope", 404, "Страница не найдена"), ("/admin/clients/999999", 404, "не найден"),
                            ("/admin/clients/abc", 404, "Страница не найдена"),
                            ("/admin/analytics/money", 403, "Нет доступа"), ("/admin/import/batch/99999999999", 400,
                                                                             "Неверный адрес")]:
        r = await client.get(url)
        assert r.status_code == code, url
        assert r.headers["content-type"].startswith("text/html"), url
        assert text in r.text and "На главную" in r.text, url
    # fetch и JSON-клиенты по-прежнему получают JSON
    r = await client.get("/admin/clients/999999", headers={"x-requested-with": "fetch"})
    assert r.json()["error"]["code"] == "not_found"


async def test_unhandled_error_is_friendly_page_and_json(db, monkeypatch):
    from app.admin import pages_import
    from app.routers import content

    async def boom(*a, **kw):
        raise RuntimeError("boom")

    monkeypatch.setattr(pages_import.ci, "last_active_batch", boom)
    monkeypatch.setattr(content.app_config, "build", boom)
    await make_staff(db, "admin")
    await db.commit()
    async with AsyncClient(transport=ASGITransport(app=app, raise_app_exceptions=False), base_url="http://test") as c:
        await admin_login(c)
        r = await c.get("/admin/import")
        assert r.status_code == 500 and "Что-то пошло не так" in r.text and "boom" not in r.text
        r = await c.get("/api/v1/app/config")
        assert r.status_code == 500 and r.json()["error"]["code"] == "server_error"


# ---------- P7: аналитика — параметры вне диапазона ----------
async def test_analytics_out_of_range_params(client, db):
    await make_staff(db, "owner", login="owner")
    await db.commit()
    csrf = await admin_login(client, "owner")
    for q in ("clients?away=99999999999", "clients?away=-5", "clients?page=999999999999999999",
              "money?section_id=99999999999&trainer_id=-99999999999", "calls?away=abc"):
        r = await client.get(f"/admin/analytics/{q}")
        assert r.status_code == 200, q
    r = await client.post("/admin/analytics/calls/mark", json={"kind": "trial", "ref_id": 2**40}, headers=hdr(csrf))
    assert r.status_code == 422 and r.headers["content-type"].startswith("application/json")  # раньше 303 на HTML


# ---------- P8: двойная проверка одной покупки стора ----------
async def test_parallel_iap_verify_same_purchase_one_payment(client, db, play):
    from tests.test_iap import PHONE, verify_google
    from tests.helpers import login
    await make_user(db, PHONE)
    h = await login(client, PHONE)
    play.put("T-par")
    rs = await asyncio.gather(*[verify_google(client, h, "T-par") for _ in range(3)])
    assert all(r.status_code == 200 and r.json()["access"] for r in rs), [r.text for r in rs]
    assert (await db.execute(select(func.count()).select_from(Payment))).scalar_one() == 1


# ---------- P9: откат импорта не стирает чужую активность ----------
async def test_rollback_keeps_child_with_bookings_and_notes(client, db):
    from datetime import timedelta

    from app.models import Booking, Section
    from app.timeutil import local_today
    from tests.helpers import make_slot
    box, _, _, csrf = await setup(client, db)
    await do_import(client, csrf, xlsx([["Ребёнок Записан", None, None, "Бокс", None, 5, future(), "8 777 123 45 67", None],
                                        ["Ребёнок Пустой", None, None, "Бокс", None, 5, future(), "8 777 123 45 68", None]]))
    kid = (await db.execute(select(Profile).where(Profile.name == "Ребёнок Записан"))).scalar_one()
    slot = await make_slot(db, await db.get(Section, box.id), local_today().weekday())
    db.add(Booking(profile_id=kid.id, slot_id=slot.id, date=local_today() + timedelta(days=7), status="booked"))
    db.add(TrainerNote(profile_id=kid.id, text="заметка тренера после импорта"))
    await db.commit()
    batch = (await db.execute(select(ImportBatch))).scalar_one()
    r = await client.post(f"/admin/import/batch/{batch.id}/rollback", data={"csrf": csrf}, follow_redirects=True)
    assert r.status_code == 200 and "оставлен" in r.text
    db.expire_all()
    names = set((await db.execute(select(Profile.name).where(Profile.is_child.is_(True)))).scalars())
    assert names == {"Ребёнок Записан"}  # раньше удалялся вместе с записью на занятие и заметкой тренера
    assert (await db.execute(select(func.count()).select_from(Booking))).scalar_one() == 1
    assert (await db.execute(select(func.count()).select_from(TrainerNote))).scalar_one() == 1


# ---------- P10: карточка клиента с планом питания ИИ ----------
async def test_client_card_with_nutrition_plan_renders(client, db):
    from app.models import AiPlan
    await make_staff(db, "admin")
    _, p = await make_user(db, "+77001110009", "С Планом")
    db.add(AiPlan(profile_id=p.id, kind="nutrition", params={}, content={"summary": "Меню", "days": [
        {"day": 1, "total_kcal": 700, "meals": [{"meal": "breakfast", "title": "Овсянка", "kcal": 700,
                                                 "items": ["овсянка — 80 г", "банан"]},
                                                {"meal": "snack", "title": "Без списка", "kcal": 0}]}]}))
    await db.commit()
    await admin_login(client)
    r = await client.get(f"/admin/clients/{p.id}")
    # раньше 500: в Jinja `m.items` — это метод dict.items, а не список продуктов
    assert r.status_code == 200 and "овсянка — 80 г, банан" in r.text
