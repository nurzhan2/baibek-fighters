"""Импорт клиентов (s13): разбор кривых файлов, предпросмотр, повторный импорт, дети, откат, вход по SMS."""
import io
from datetime import date, timedelta
from types import SimpleNamespace

from openpyxl import Workbook, load_workbook
from sqlalchemy import func, select

from app.models import Plan, Attendance, ImportBatch, Membership, Profile, Trainer, TrainerNote, User
from app.services import client_import as ci
from app.services.memberships import create_membership, effective_status
from app.timeutil import local_today
from tests.helpers import login, make_plan, make_section, make_staff, make_user
from tests.test_admin import admin_login

HEAD = ["ФИО", "Телефон", "Дата рождения", "Секция", "Тариф", "Осталось посещений", "Абонемент до",
        "Телефон родителя", "Заметка"]


def xlsx(rows, head=HEAD, sheet="Клиенты"):
    wb = Workbook()
    ws = wb.active
    ws.title = sheet
    if head is not None:
        ws.append(head)
    for r in rows:
        ws.append(r)
    buf = io.BytesIO()
    wb.save(buf)
    return buf.getvalue()


def csv_bytes(text, enc="utf-8-sig"):
    return text.encode(enc)


async def upload(client, csrf, data, name="clients.xlsx"):
    return await client.post("/admin/import/upload", data={"csrf": csrf}, files={"file": (name, data)},
                             follow_redirects=False)


async def setup(client, db):
    box = await make_section(db, "Бокс")
    mma = await make_section(db, "ММА")
    plan = await make_plan(db, [box], visits=12, days=30)
    await make_staff(db, "admin")
    await db.commit()
    csrf = await admin_login(client)
    # простые копии: после db.expire_all() обращение к ORM-объектам в тесте дало бы ленивую загрузку
    snap = lambda o: SimpleNamespace(id=o.id, name=o.name)  # noqa: E731
    return snap(box), snap(mma), snap(plan), csrf


def future(days=20):
    return (local_today() + timedelta(days=days)).strftime("%d.%m.%Y")


async def do_import(client, csrf, data, name="c.xlsx", mapping=None):
    r = await upload(client, csrf, data, name)
    assert r.status_code == 303, r.text
    loc = r.headers["location"]
    if "/preview/" not in loc:
        return None, r
    token = loc.rsplit("/", 1)[1]
    r = await client.post(f"/admin/import/apply/{token}", data={"csrf": csrf, **(mapping or {})},
                          follow_redirects=False)
    return token, r


# ───────── чистые функции ─────────

def test_clean_phone_variants():
    for raw in ["+7 (777) 123-45-67", "8 777 123 45 67", "7771234567", 87771234567, 87771234567.0, "777-123-4567",
                "+77771234567 доб. 12", " 8(777)1234567 "]:
        assert ci.clean_phone(raw) == "+77771234567", raw
    for raw in ["12345", "abc", "+1 555 123 4567", "877712345", "", None, "8 777 123 45 678"]:
        assert ci.clean_phone(raw) is None, raw


def test_parse_date_and_visits():
    assert ci.parse_date("05.03.2026") == date(2026, 3, 5)
    assert ci.parse_date("5.3.26") == date(2026, 3, 5)
    assert ci.parse_date("2026-03-05") == date(2026, 3, 5)
    assert ci.parse_date(46086) == date(2026, 3, 5)
    for bad in ["31.02.2026", "завтра", 5]:
        try:
            ci.parse_date(bad)
            raise AssertionError(bad)
        except ValueError:
            pass
    assert ci.parse_visits("безлимит") == (True, None)
    assert ci.parse_visits(8.0) == (True, 8)
    assert ci.parse_visits(None) == (False, None)
    for bad in ["много", -1, 2.5, 5000]:
        try:
            ci.parse_visits(bad)
            raise AssertionError(bad)
        except ValueError:
            pass


def test_auto_mapping_foreign_headers():
    m = ci.auto_mapping(["Клиент", "Тел.", "Направление", "Остаток занятий", "Дата окончания абонемента",
                         "Телефон родителя", "Комментарий"])
    assert m == {"name": 0, "phone": 1, "section": 2, "visits_left": 3, "ends_on": 4, "parent_phone": 5, "note": 6}


def test_parse_file_bad_inputs():
    for data, name in [(b"", "a.csv"), (b"PK\x03\x04garbage", "a.xlsx"), (b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1xx", "a.xls"),
                       (b"\x00\x01\x02\xff\xfe", "a.csv"), ("ФИО;Телефон\n".encode(), "a.csv"), (b"\n\n\n", "a.csv"),
                       (b"x" * (ci.MAX_BYTES + 1), "a.csv")]:
        try:
            ci.parse_file(data, name)
            raise AssertionError(name)
        except ci.ImportFileError:
            pass


def test_parse_csv_encodings_and_delimiters():
    text = "ФИО;Телефон\nИван Петров;8 777 111 22 33\n"
    for enc in ("utf-8-sig", "utf-8", "cp1251"):
        p = ci.parse_file(text.encode(enc), "a.csv")
        assert p.headers == ["ФИО", "Телефон"] and p.rows[0][0] == "Иван Петров"
    p = ci.parse_file("ФИО,Телефон\nАнна,87771112233\n".encode(), "a.csv")
    assert p.rows[0] == ["Анна", "87771112233"]
    p = ci.parse_file("ФИО\tТелефон\nАнна\t87771112233\n".encode(), "a.csv")
    assert p.rows[0] == ["Анна", "87771112233"]


# ───────── сквозной импорт ─────────

async def test_template_download_and_import_flow(client, db):
    box, mma, plan, csrf = await setup(client, db)
    r = await client.get("/admin/import/template")
    assert r.status_code == 200 and r.content[:2] == b"PK"
    wb = load_workbook(io.BytesIO(r.content))
    assert wb.sheetnames[:2] == ["Клиенты", "Инструкция"] and "Справочник" in wb.sheetnames
    assert [c.value for c in wb["Клиенты"][1]] == HEAD

    data = xlsx([
        ["Иванов Иван", "8 777 100 00 01", "01.02.1990", "Бокс", plan.name, 5, future(), None, "травма колена"],
        ["Петрова Анна", 87771000002.0, None, "ММА", None, "безлимит", future(10), None, None],
        ["Сидоров Тимур", None, "10.05.2015", "Бокс", None, 8, future(), "+7 777 100 00 01", None],
        ["Без Абонемента", "7771000003", None, None, None, None, None, None, None],
    ])
    r = await upload(client, csrf, data)
    token = r.headers["location"].rsplit("/", 1)[1]
    r = await client.get(f"/admin/import/preview/{token}")
    assert r.status_code == 200 and "Иванов Иван" in r.text and "создать: 4" in r.text
    # предпросмотр ничего не сохранил
    assert (await db.execute(select(func.count()).select_from(User))).scalar_one() == 0

    r = await client.post(f"/admin/import/apply/{token}", data={"csrf": csrf}, follow_redirects=False)
    assert r.status_code == 303
    db.expire_all()
    users = {u.phone: u for u in (await db.execute(select(User))).scalars()}
    assert set(users) == {"+77771000001", "+77771000002", "+77771000003"}
    ivan = (await db.execute(select(Profile).where(Profile.name == "Иванов Иван"))).scalar_one()
    assert ivan.birth_date == date(1990, 2, 1)
    m = (await db.execute(select(Membership).where(Membership.profile_id == ivan.id))).scalar_one()
    assert (m.visits_left, m.visits_total, m.plan_id, m.section_ids) == (5, 12, plan.id, [box.id])
    assert m.ends_on == local_today() + timedelta(days=20) and m.source_batch_id is not None
    anna = (await db.execute(select(Profile).where(Profile.name == "Петрова Анна"))).scalar_one()
    ma = (await db.execute(select(Membership).where(Membership.profile_id == anna.id))).scalar_one()
    assert ma.visits_left is None and ma.visits_total is None and ma.plan_id is None and ma.section_ids == [mma.id]
    kid = (await db.execute(select(Profile).where(Profile.name == "Сидоров Тимур"))).scalar_one()
    assert kid.is_child and kid.user_id == ivan.user_id
    mk = (await db.execute(select(Membership).where(Membership.profile_id == kid.id))).scalar_one()
    assert (mk.visits_left, mk.plan_id) == (8, None) and mk.name == "Импорт"
    note = (await db.execute(select(TrainerNote).where(TrainerNote.profile_id == ivan.id))).scalar_one()
    assert "травма колена" in note.text
    plain = (await db.execute(select(Profile.id).where(Profile.name == "Без Абонемента"))).scalar_one()
    assert (await db.execute(select(func.count()).select_from(Membership).where(
        Membership.profile_id == plain))).scalar_one() == 0

    # клиент входит по SMS и сразу видит абонементы; ребёнок — среди его профилей
    h = await login(client, "+77771000001")
    r = await client.get("/api/v1/memberships", headers=h)
    assert r.status_code == 200, r.text
    assert [i["visits_left"] for i in r.json()["items"]] == [5]
    r = await client.get("/api/v1/profiles", headers=h)
    kid_api = next(p for p in r.json() if p["name"] == "Сидоров Тимур")
    assert kid_api["is_child"]
    r = await client.get(f"/api/v1/memberships?profile_id={kid_api['id']}", headers=h)
    assert [i["visits_left"] for i in r.json()["items"]] == [8]


async def test_bad_rows_reported_and_not_imported(client, db):
    box, mma, plan, csrf = await setup(client, db)
    data = xlsx([
        ["Кривой Телефон", "12345", None, "Бокс", None, 5, future(), None, None],
        ["Нет Секции", "7771000010", None, "Карате", None, 5, future(), None, None],
        ["", "7771000011", None, None, None, None, None, None, None],
        ["Без Телефона", None, None, None, None, None, None, None, None],
        ["Кривая Дата", "7771000012", "вчера", None, None, None, None, None, None],
        ["Кривой Остаток", "7771000013", None, "Бокс", None, "много", None, None, None],
        ["Родитель Кривой", None, None, "Бокс", None, 3, future(), "123", None],
        ["Дубль Один", "7771000014", None, None, None, None, None, None, None],
        ["Дубль Один", "7771000014", None, None, None, None, None, None, None],
        ["Другой Человек", "7771000014", None, None, None, None, None, None, None],
        ["Неизвестный Тариф", "7771000015", None, None, "Золотой", 3, future(), None, None],
        ["Хороший", "7771000016", None, "Бокс", None, 4, future(), None, None],
    ])
    r = await upload(client, csrf, data)
    token = r.headers["location"].rsplit("/", 1)[1]
    t = (await client.get(f"/admin/import/preview/{token}")).text
    for needle in ["Кривой телефон", "Неизвестная секция", "Нет ФИО", "Нет телефона", "Кривая дата рождения",
                   "Осталось посещений", "Кривой телефон родителя", "Дубль в файле", "для другого человека",
                   "Тариф не найден"]:
        assert needle in t, needle
    await client.post(f"/admin/import/apply/{token}", data={"csrf": csrf})
    db.expire_all()
    names = {p.name for p in (await db.execute(select(Profile))).scalars()}
    assert names == {"Дубль Один", "Хороший"}
    batch = (await db.execute(select(ImportBatch))).scalar_one()
    c = batch.report["counts"]
    assert (c["create"], c["skip"], c["error"]) == (2, 1, 9)


async def test_repeat_import_no_duplicates_and_updates(client, db):
    box, mma, plan, csrf = await setup(client, db)
    row = ["Иванов Иван", "7771000001", None, "Бокс", plan.name, 5, future(), None, "заметка"]
    await do_import(client, csrf, xlsx([row]))
    await do_import(client, csrf, xlsx([row]))  # тот же файл ещё раз — ничего не меняется
    db.expire_all()
    assert (await db.execute(select(func.count()).select_from(User))).scalar_one() == 1
    assert (await db.execute(select(func.count()).select_from(Membership))).scalar_one() == 1
    assert (await db.execute(select(func.count()).select_from(TrainerNote))).scalar_one() == 1
    second = (await db.execute(select(ImportBatch).order_by(ImportBatch.id.desc()))).scalars().first()
    assert second.report["counts"]["skip"] == 1 and second.report["counts"]["create"] == 0
    # изменённый остаток обновляет тот же абонемент
    row2 = ["Иванов Иван", "8 777 100 00 01", None, "Бокс", plan.name, 2, future(40), None, "заметка"]
    await do_import(client, csrf, xlsx([row2]))
    db.expire_all()
    ms = (await db.execute(select(Membership))).scalars().all()
    assert len(ms) == 1 and ms[0].visits_left == 2 and ms[0].ends_on == local_today() + timedelta(days=40)


async def test_existing_client_keeps_own_membership_and_name(client, db):
    box, mma, plan, csrf = await setup(client, db)
    u, p = await make_user(db, "+77771000001", "Настоящее Имя")
    await create_membership(db, p, await db.get(Plan, plan.id))
    await db.commit()
    pid = p.id
    await do_import(client, csrf, xlsx([["Другое Имя", "7771000001", "01.01.1990", "Бокс", None, 3, future(), None, None]]))
    db.expire_all()
    prof = await db.get(Profile, pid)
    assert prof.name == "Настоящее Имя" and prof.birth_date == date(1990, 1, 1)
    assert (await db.execute(select(func.count()).select_from(Membership))).scalar_one() == 1


async def test_manual_mapping_and_csv_cp1251(client, db):
    box, mma, plan, csrf = await setup(client, db)
    text = "Клиент;Моб;Что;Остаток;Дата\nИван Тестов;8 777 200 00 01;Бокс;7;" + future() + "\n"
    r = await upload(client, csrf, csv_bytes(text, "cp1251"), "x.csv")
    token = r.headers["location"].rsplit("/", 1)[1]
    r = await client.get(f"/admin/import/preview/{token}")
    assert "Иван Тестов" in r.text
    form = {"csrf": csrf, "map_name": "0", "map_phone": "1", "map_section": "2", "map_visits_left": "3",
            "map_ends_on": "4"}
    r = await client.post(f"/admin/import/preview/{token}", data=form)
    assert "создать: 1" in r.text
    r = await client.post(f"/admin/import/apply/{token}", data=form, follow_redirects=False)
    assert r.status_code == 303
    db.expire_all()
    m = (await db.execute(select(Membership))).scalar_one()
    assert m.visits_left == 7 and m.section_ids == [box.id]
    # без обязательных колонок — понятная ошибка и импорт запрещён
    r = await upload(client, csrf, csv_bytes(text, "cp1251"), "x.csv")
    token = r.headers["location"].rsplit("/", 1)[1]
    r = await client.post(f"/admin/import/preview/{token}", data={"csrf": csrf, "map_section": "2"})
    assert "в какой колонке ФИО" in r.text
    r = await client.post(f"/admin/import/apply/{token}", data={"csrf": csrf, "map_section": "2"},
                          follow_redirects=False)
    assert r.headers["location"].endswith(f"/preview/{token}")


async def test_bad_upload_files(client, db):
    box, mma, plan, csrf = await setup(client, db)
    for data, name in [(b"", "a.csv"), (b"PK\x03\x04junk", "a.xlsx"), (b"just text without table", "a.txt"),
                       (xlsx([], head=HEAD), "empty.xlsx")]:
        r = await upload(client, csrf, data, name)
        assert r.status_code == 303 and r.headers["location"] == "/admin/import", name
    assert (await client.get("/admin/import/preview/nothex")).status_code == 404
    # устаревший черновик (s14): плашка на странице импорта вместо JSON-ошибки
    r = await client.get("/admin/import/preview/" + "a" * 32)
    assert r.status_code == 303 and r.headers["location"] == "/admin/import"


async def test_child_with_parent_not_in_file(client, db):
    box, mma, plan, csrf = await setup(client, db)
    await do_import(client, csrf, xlsx([["Малыш", None, "01.01.2018", "Бокс", None, 6, future(), "7771000001", None]]))
    db.expire_all()
    u = (await db.execute(select(User))).scalar_one()
    profs = (await db.execute(select(Profile).where(Profile.user_id == u.id).order_by(Profile.id))).scalars().all()
    assert [(p.name, p.is_child) for p in profs] == [("", False), ("Малыш", True)]


async def test_rollback_last_import(client, db):
    box, mma, plan, csrf = await setup(client, db)
    await make_user(db, "+77771000001", "Старый Клиент")
    await do_import(client, csrf, xlsx([["Новый Один", "7771000002", None, "Бокс", None, 5, future(), None, "н"],
                                        ["Ребёнок", None, None, "Бокс", None, 5, future(), "7771000001", None]]))
    await do_import(client, csrf, xlsx([["Новый Один", "7771000002", None, "Бокс", None, 2, future(30), None, None]]))
    db.expire_all()
    ids = (await db.execute(select(ImportBatch.id).order_by(ImportBatch.id))).scalars().all()
    assert len(ids) == 2
    # откатить можно только последний
    await client.post(f"/admin/import/batch/{ids[0]}/rollback", data={"csrf": csrf}, follow_redirects=False)
    db.expire_all()
    assert (await db.get(ImportBatch, ids[0])).rolled_back_at is None
    r = await client.post(f"/admin/import/batch/{ids[1]}/rollback", data={"csrf": csrf}, follow_redirects=False)
    assert r.status_code == 303
    db.expire_all()
    m = (await db.execute(select(Membership).join(Profile).where(Profile.name == "Новый Один"))).scalar_one()
    assert m.visits_left == 5  # вернулось прежнее значение
    # первый откатывается и убирает всё созданное, но не трогает клиента, который был в базе до импорта
    await client.post(f"/admin/import/batch/{ids[0]}/rollback", data={"csrf": csrf}, follow_redirects=False)
    db.expire_all()
    assert {u.phone for u in (await db.execute(select(User))).scalars()} == {"+77771000001"}
    assert [p.name for p in (await db.execute(select(Profile))).scalars()] == ["Старый Клиент"]
    assert (await db.execute(select(func.count()).select_from(Membership))).scalar_one() == 0
    r = await client.post(f"/admin/import/batch/{ids[0]}/rollback", data={"csrf": csrf}, follow_redirects=True)
    assert "Откатить можно только" in r.text


async def test_rollback_keeps_clients_with_activity(client, db):
    box, mma, plan, csrf = await setup(client, db)
    await do_import(client, csrf, xlsx([["Активный", "7771000002", None, "Бокс", None, 5, future(), None, None]]))
    db.expire_all()
    prof = (await db.execute(select(Profile).where(Profile.name == "Активный"))).scalar_one()
    mem = (await db.execute(select(Membership))).scalar_one()
    db.add(Attendance(profile_id=prof.id, membership_id=mem.id, section_id=box.id, date=local_today()))
    await db.commit()
    b = (await db.execute(select(ImportBatch))).scalar_one()
    r = await client.post(f"/admin/import/batch/{b.id}/rollback", data={"csrf": csrf}, follow_redirects=True)
    assert "Оставлено" in r.text
    db.expire_all()
    assert (await db.execute(select(func.count()).select_from(Profile))).scalar_one() == 1
    assert (await db.execute(select(func.count()).select_from(Membership))).scalar_one() == 1


async def test_import_permissions_and_csrf(client, db):
    await make_staff(db, "admin")
    t = Trainer(name="Т")
    db.add(t)
    await db.flush()
    await make_staff(db, "trainer", trainer=t)
    await db.commit()
    r = await client.get("/admin/import", follow_redirects=False)
    assert r.status_code == 303
    await admin_login(client, "trainer")
    assert (await client.get("/admin/import")).status_code == 403
    client.cookies.clear()
    await admin_login(client, "admin")
    assert (await client.get("/admin/import")).status_code == 200
    r = await client.post("/admin/import/upload", files={"file": ("a.csv", b"x")})
    assert r.status_code == 403


async def test_expired_and_zero_visits_import_as_expired(client, db):
    box, mma, plan, csrf = await setup(client, db)
    old = (local_today() - timedelta(days=10)).strftime("%d.%m.%Y")
    await do_import(client, csrf, xlsx([["Просрочен", "7771000001", None, "Бокс", None, 0, old, None, None]]))
    db.expire_all()
    m = (await db.execute(select(Membership))).scalar_one()
    assert effective_status(m) == "expired" and m.visits_left == 0


async def test_large_file(client, db):
    box, mma, plan, csrf = await setup(client, db)
    rows = [[f"Клиент {i}", f"7{700000000 + i:010d}"[:11], None, "Бокс", None, 5, future(), None, None]
            for i in range(1, 801)]
    await do_import(client, csrf, xlsx(rows))
    db.expire_all()
    assert (await db.execute(select(func.count()).select_from(Membership))).scalar_one() == 800
