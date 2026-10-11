"""s18: промокоды, подарочные абонементы, день рождения, оценка тренера, соревнования, семейный аккаунт."""
from datetime import date, timedelta

from sqlalchemy import func, select

from app.models import (Attendance, ClassRating, Gift, Notification, Payment, Profile, PromoCode, SectionTrainer,
                        Tournament, TournamentEntry, TournamentResult, Trainer)
from app.services import birthdays, gifts as gifts_svc, tournaments as tsvc
from app.services.memberships import create_membership
from app.timeutil import local_now, local_today
from tests.helpers import login, make_plan, make_section, make_slot, make_staff, make_user
from tests.test_admin import admin_login

API = "/api/v1"


async def _promo(db, code="OCT10", **kw) -> PromoCode:
    p = PromoCode(code=code, kind=kw.pop("kind", "percent"), value=kw.pop("value", 10), **kw)
    db.add(p)
    await db.commit()
    return p


# ---------- промокоды ----------
async def test_promo_percent_and_amount_applied_to_purchase(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box], price=20000)
    await _promo(db, "OCT10", value=10)
    await _promo(db, "MINUS3000", kind="amount", value=3000, max_uses_per_user=None)
    await make_user(db)
    h = await login(client)
    r = await client.post(f"{API}/promo/check", json={"code": " oct10 ", "plan_id": plan.id}, headers=h)
    assert r.status_code == 200, r.text
    assert r.json()["amount"] == 18000 and r.json()["applied"] == "promo" and r.json()["promo"]["code"] == "OCT10"
    r = await client.post(f"{API}/payments", json={"plan_id": plan.id, "promo_code": "OCT10"}, headers=h)
    assert r.status_code == 201, r.text
    pay = r.json()["payment"]
    assert pay["amount"] == 18000 and pay["discount"] == 2000 and pay["promo"] is True
    # лимит на человека — 1 раз (по умолчанию)
    r = await client.post(f"{API}/promo/check", json={"code": "OCT10", "plan_id": plan.id}, headers=h)
    assert r.status_code == 409 and r.json()["error"]["code"] == "promo_used"
    r = await client.post(f"{API}/payments", json={"plan_id": plan.id, "promo_code": "minus3000"}, headers=h)
    assert r.json()["payment"]["amount"] == 17000


async def test_promo_rules(client, db):
    box = await make_section(db, "Бокс")
    mma = await make_section(db, "ММА")
    pbox = await make_plan(db, [box], price=20000)
    pmma = await make_plan(db, [mma], price=25000)
    today = local_today()
    await _promo(db, "OLD", ends_on=today - timedelta(days=1))
    await _promo(db, "SOON", starts_on=today + timedelta(days=1))
    await _promo(db, "OFF", active=False)
    await _promo(db, "BOXONLY", section_ids=[box.id])
    await _promo(db, "TWO", max_uses=1, max_uses_per_user=None)
    await _promo(db, "NEWBIE", new_only=True)
    await make_user(db)
    h = await login(client)

    async def check(code, plan):
        return await client.post(f"{API}/promo/check", json={"code": code, "plan_id": plan.id}, headers=h)
    expect = {"NOPE": "promo_not_found", "OLD": "promo_expired", "SOON": "promo_not_started", "OFF": "promo_inactive"}
    for code, err in expect.items():
        r = await check(code, pbox)
        assert r.json()["error"]["code"] == err, code
    assert (await check("BOXONLY", pmma)).json()["error"]["code"] == "promo_not_applicable"
    assert (await check("BOXONLY", pbox)).status_code == 200
    # «всего 1 раз»: второй покупатель уже не получит
    assert (await client.post(f"{API}/payments", json={"plan_id": pbox.id, "promo_code": "TWO"}, headers=h)).status_code == 201
    await make_user(db, "+77002223344", "Другой")
    h2 = await login(client, "+77002223344")
    r = await client.post(f"{API}/promo/check", json={"code": "TWO", "plan_id": pbox.id}, headers=h2)
    assert r.json()["error"]["code"] == "promo_exhausted"
    # «только новым»: первый уже покупал
    assert (await check("NEWBIE", pbox)).json()["error"]["code"] == "promo_new_only"
    assert (await client.post(f"{API}/promo/check", json={"code": "NEWBIE", "plan_id": pbox.id}, headers=h2)).status_code == 200
    # неверный код при покупке — ошибка, а не тихая покупка по полной цене
    r = await client.post(f"{API}/payments", json={"plan_id": pbox.id, "promo_code": "NOPE"}, headers=h2)
    assert r.status_code == 404
    assert (await db.execute(select(func.count()).select_from(Payment).where(Payment.user_id != None))).scalar_one() == 1  # noqa: E711


async def test_referral_and_promo_do_not_stack(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box], price=20000)
    await _promo(db, "FIVE", value=5)
    u, _ = await make_user(db)
    u.discount_percent = 10
    db.add(u)
    await db.commit()
    h = await login(client)
    r = (await client.post(f"{API}/promo/check", json={"code": "FIVE", "plan_id": plan.id}, headers=h)).json()
    assert r["amount"] == 18000 and r["applied"] == "referral"  # 10 % реферальной лучше 5 % промокода


async def test_staff_sale_with_promo_and_analytics(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box], price=20000)
    await _promo(db, "STAFF20", value=20)
    _, prof = await make_user(db)
    await make_staff(db, "admin")
    owner = await make_staff(db, "owner")
    await db.commit()
    r = await client.post(f"{API}/staff/auth/login", json={"login": "admin", "password": "pass1234"})
    h = {"Authorization": "Bearer " + r.json()["access_token"]}
    r = await client.post(f"{API}/staff/promo/check", json={"code": "staff20", "plan_id": plan.id, "profile_id": prof.id},
                          headers=h)
    assert r.status_code == 200 and r.json()["amount"] == 16000
    r = await client.post(f"{API}/staff/sales", headers=h, json={
        "profile_id": prof.id, "plan_id": plan.id, "method": "cash", "amount": 1, "request_id": "req-promo-1",
        "promo_code": "STAFF20"})
    assert r.status_code == 201, r.text
    assert r.json()["amount"] == 16000 and r.json()["discount"] == 4000 and r.json()["promo"] is True
    # аналитика владельца: таблица промокодов
    await client.post("/admin/logout", data={"csrf": "x"})
    await admin_login(client, owner.login)
    page = await client.get("/admin/analytics/money")
    assert page.status_code == 200 and "STAFF20" in page.text
    assert (await client.get("/admin/promos")).status_code == 200


async def test_admin_promo_crud(client, db):
    await make_staff(db, "owner")
    await make_staff(db, "admin")
    await db.commit()
    csrf = await admin_login(client, "owner")
    r = await client.post("/admin/promos/save", data={"csrf": csrf, "code": "new-50", "kind": "percent", "value": "50",
                                                      "max_uses": "100", "max_uses_per_user": "1", "active": "on",
                                                      "new_only": "on"})
    assert r.status_code == 303
    p = (await db.execute(select(PromoCode))).scalar_one()
    assert p.code == "NEW-50" and p.new_only and p.max_uses == 100
    # дубль и некорректный процент не сохраняются
    await client.post("/admin/promos/save", data={"csrf": csrf, "code": "NEW-50", "kind": "percent", "value": "10"})
    await client.post("/admin/promos/save", data={"csrf": csrf, "code": "BAD", "kind": "percent", "value": "150"})
    assert (await db.execute(select(func.count()).select_from(PromoCode))).scalar_one() == 1
    await client.post("/admin/logout", data={"csrf": csrf})
    await admin_login(client, "admin")
    assert (await client.get("/admin/promos", headers={"x-requested-with": "fetch"})).status_code == 403


# ---------- подарки ----------
async def test_gift_buy_redeem_flow(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box], price=20000, visits=12, days=30)
    await make_user(db, "+77001112233", "Айгуль Сагиева")
    _, rprof = await make_user(db, "+77005556677", "Данияр")
    hb = await login(client, "+77001112233")
    r = await client.post(f"{API}/gifts", headers=hb, json={
        "plan_id": plan.id, "recipient_name": "Данияр", "recipient_phone": "8 700 555 66 77", "message": "С днём рождения!"})
    assert r.status_code == 201, r.text
    g = r.json()["gift"]
    assert g["status"] == "active" and len(g["code"]) == 9 and g["link"].endswith(f"/gift/{g['code']}")
    # у покупателя абонемента не появилось
    assert (await client.get(f"{API}/memberships", headers=hb)).json()["items"] == []
    hr = await login(client, "+77005556677")
    home = (await client.get(f"{API}/home", headers=hr)).json()
    assert home["gifts_received"] == 1
    got = (await client.get(f"{API}/gifts", headers=hr)).json()
    assert got["received"][0]["from_name"] == "Айгуль" and "amount" not in got["received"][0]
    assert (await client.get(f"{API}/gifts/{g['code'].lower().replace('-', '')}", headers=hr)).json()["plan_name"] == plan.name
    # получателю ушло уведомление
    assert (await db.execute(select(Notification).where(Notification.kind == "gift"))).scalars().first() is not None
    r = await client.post(f"{API}/gifts/redeem", headers=hr, json={"code": g["code"]})
    assert r.status_code == 200, r.text
    m = r.json()["membership"]
    assert m["profile_id"] == rprof.id and m["visits_left"] == 12 and m["starts_on"] == local_today().isoformat()
    again = await client.post(f"{API}/gifts/redeem", headers=hr, json={"code": g["code"]})
    assert again.status_code == 409 and again.json()["error"]["code"] == "gift_redeemed"
    # покупатель видит «активирован» и получил уведомление
    sent = (await client.get(f"{API}/gifts", headers=hb)).json()["sent"]
    assert sent[0]["status"] == "redeemed"
    # публичная страница-открытка: без телефона получателя
    page = await client.get(f"/gift/{g['code']}")
    assert page.status_code == 200 and "+77005556677" not in page.text and "уже активирован" in page.text
    assert (await client.get("/gift/XXXX-YYYY")).status_code == 404


async def test_gift_expiry_and_admin(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await make_user(db)
    await make_staff(db, "admin")
    await db.commit()
    h = await login(client)
    code = (await client.post(f"{API}/gifts", headers=h, json={
        "plan_id": plan.id, "recipient_name": "Друг", "recipient_phone": "+77009998877"})).json()["gift"]["code"]
    g = (await db.execute(select(Gift))).scalar_one()
    g.expires_on = local_today() - timedelta(days=1)
    await db.commit()
    assert await gifts_svc.expire_overdue(db) == 1
    await db.commit()
    r = await client.post(f"{API}/gifts/redeem", headers=h, json={"code": code})
    assert r.json()["error"]["code"] == "gift_expired"
    csrf = await admin_login(client, "admin")
    assert "Друг" in (await client.get("/admin/gifts")).text
    await client.post(f"/admin/gifts/{g.id}/extend", data={"csrf": csrf})
    await db.refresh(g)
    assert g.status == "active" and g.expires_on >= local_today() + timedelta(days=29)
    await client.post(f"/admin/gifts/{g.id}/cancel", data={"csrf": csrf})
    await db.refresh(g)
    assert g.status == "cancelled"
    assert (await client.post(f"{API}/gifts/redeem", headers=h, json={"code": code})).status_code == 404


# ---------- день рождения ----------
async def test_birthday_push_once_and_home_card(client, db, monkeypatch):
    today = local_today()
    u, p = await make_user(db, name="Ерлан Ахметов")
    p.birth_date = date(today.year - 30, today.month, today.day) if (today.month, today.day) != (2, 29) else date(1996, 2, 29)
    child = Profile(user_id=u.id, is_child=True, name="Алихан", birth_date=date(today.year - 8, today.month, today.day)
                    if (today.month, today.day) != (2, 29) else date(2016, 2, 29))
    db.add(child)
    await db.commit()
    morning = local_now().replace(hour=7)
    assert await birthdays.run_birthdays(db, morning) == 0  # до 9 утра не будим
    noon = local_now().replace(hour=10)
    assert await birthdays.run_birthdays(db, noon) == 2
    assert await birthdays.run_birthdays(db, noon) == 0  # повтор не дублирует
    await db.commit()
    notes = (await db.execute(select(Notification).where(Notification.kind == "birthday"))).scalars().all()
    texts = " ".join(n.title + n.body for n in notes)
    assert "Ерлан" in texts and "Алихан" in texts and "скидк" not in texts.lower()
    h = await login(client)
    home = (await client.get(f"{API}/home", headers=h)).json()
    assert home["birthday"]["name"] == "Ерлан" and home["birthday"]["is_child"] is False
    home_child = (await client.get(f"{API}/home?profile_id={child.id}", headers=h)).json()
    assert home_child["birthday"]["is_child"] and "Алихан" in home_child["birthday"]["title"]


async def test_birthday_feb29_and_kk_template(db):
    assert birthdays.is_birthday(date(2000, 2, 29), date(2027, 2, 28))
    assert not birthdays.is_birthday(date(2000, 2, 29), date(2028, 2, 28))
    from app.services.app_config import notif_text
    t, b = notif_text({"gym_name": "BF"}, "birthday", lang="kk", name="Ерлан")
    assert "Туған күніңмен, Ерлан" in t and "BF" in b
    t, _ = notif_text({"notif_templates": {"birthday": {"title": "Ура, {name}!", "title_kk": "Құттықтаймыз, {name}!"}}},
                      "birthday", lang="kk", name="Ерлан")
    assert t == "Құттықтаймыз, Ерлан!"


# ---------- оценка тренера ----------
async def _attended(db, minutes_ago: int):
    box = await make_section(db, "Бокс")
    coach = Trainer(name="Тренер Иван")
    sub = Trainer(name="Замена Пётр")
    db.add_all([coach, sub])
    await db.flush()
    db.add(SectionTrainer(section_id=box.id, trainer_id=coach.id))
    slot = await make_slot(db, box, local_today().weekday(), "00:00", "23:59", trainer=coach)
    plan = await make_plan(db, [box])
    u, p = await make_user(db)
    m = await create_membership(db, p, plan)
    a = Attendance(profile_id=p.id, membership_id=m.id, section_id=box.id, slot_id=slot.id, date=local_today(),
                   checked_at=local_now() - timedelta(minutes=minutes_ago))
    db.add(a)
    await db.commit()
    return a, coach, sub, slot, p


async def test_rate_prompt_appears_after_an_hour_once(client, db):
    a, coach, *_ = await _attended(db, 20)
    h = await login(client)
    assert (await client.get(f"{API}/home", headers=h)).json()["rate_prompt"] is None  # ещё рано
    a.checked_at = local_now() - timedelta(minutes=70)
    db.add(a)
    await db.commit()
    rp = (await client.get(f"{API}/home", headers=h)).json()["rate_prompt"]
    assert rp["attendance_id"] == a.id and rp["trainer"]["name"] == "Тренер Иван"
    r = await client.post(f"{API}/attendances/{a.id}/rating", json={"stars": 5, "comment": "огонь"}, headers=h)
    assert r.status_code == 201
    assert (await client.get(f"{API}/home", headers=h)).json()["rate_prompt"] is None
    assert (await client.post(f"{API}/attendances/{a.id}/rating", json={"stars": 1}, headers=h)).status_code == 409


async def test_rate_prompt_dismiss_and_substitute_trainer(client, db):
    from app.models import SlotCancellation
    a, coach, sub, slot, _ = await _attended(db, 90)
    db.add(SlotCancellation(slot_id=slot.id, date=local_today(), kind="change", trainer_id=sub.id))
    await db.commit()
    h = await login(client)
    assert (await client.get(f"{API}/home", headers=h)).json()["rate_prompt"]["trainer"]["name"] == "Замена Пётр"
    assert (await client.post(f"{API}/attendances/{a.id}/rating/dismiss", headers=h)).status_code == 200
    assert (await client.get(f"{API}/home", headers=h)).json()["rate_prompt"] is None
    # оценку всё ещё можно поставить из истории — и она уйдёт заменявшему тренеру
    await client.post(f"{API}/attendances/{a.id}/rating", json={"stars": 4}, headers=h)
    r = (await db.execute(select(ClassRating))).scalar_one()
    assert r.trainer_id == sub.id


async def test_trainer_sees_only_average(client, db):
    a, coach, *_ = await _attended(db, 90)
    db.add(ClassRating(attendance_id=a.id, profile_id=a.profile_id, section_id=a.section_id, trainer_id=coach.id,
                       stars=4, comment="секретный комментарий"))
    await make_staff(db, "trainer", trainer=coach)
    await make_staff(db, "owner")
    await db.commit()
    await admin_login(client, "trainer")
    page = (await client.get("/admin/journal")).text
    assert "4.0" in page and "секретный комментарий" not in page and "Тест" not in page.split("Мой средний балл")[1]
    await client.post("/admin/logout", data={"csrf": "x"})
    await admin_login(client, "owner")
    assert "секретный комментарий" in (await client.get("/admin/analytics/trainers")).text


# ---------- соревнования ----------
async def test_tournament_apply_confirm_results_medals(client, db):
    box = await make_section(db, "Бокс")
    u, p = await make_user(db, name="Ерлан Ахметов")
    await make_staff(db, "trainer")
    await db.commit()
    csrf = await admin_login(client, "trainer")  # тренер ведёт соревнования
    r = await client.post("/admin/tournaments/save", data={
        "csrf": csrf, "name": "Кубок Алматы", "date": (local_today() + timedelta(days=10)).isoformat(),
        "city": "Алматы", "discipline": "Бокс", "section_id": str(box.id), "link_url": "https://example.kz/pol"})
    assert r.status_code == 303
    t = (await db.execute(select(Tournament))).scalar_one()
    h = await login(client)
    lst = (await client.get(f"{API}/tournaments", headers=h)).json()
    assert lst["upcoming"][0]["name"] == "Кубок Алматы" and lst["upcoming"][0]["can_apply"]
    r = await client.post(f"{API}/tournaments/{t.id}/apply", json={"weight_class": "до 70 кг"}, headers=h)
    assert r.status_code == 201 and r.json()["status"] == "applied"
    from app.models import TgOutbox
    assert (await db.execute(select(TgOutbox).where(TgOutbox.kind == "tournament"))).scalars().first() is not None
    e = (await db.execute(select(TournamentEntry))).scalar_one()
    await client.post(f"/admin/tournaments/{t.id}/entries/{e.id}", data={"csrf": csrf, "status": "going"})
    det = (await client.get(f"{API}/tournaments/{t.id}", headers=h)).json()
    assert det["going"] == ["Ерлан А."] and det["my_entries"][0]["status"] == "going"
    assert (await client.delete(f"{API}/tournaments/{t.id}/apply", headers=h)).json()["error"]["code"] == "entry_confirmed"
    # результат: 1 место → доска, ачивки «золото» и «первый турнир», уведомление
    r = await client.post(f"/admin/tournaments/{t.id}/results/save", data={
        "csrf": csrf, "profile_id": str(p.id), "place": "1", "category": "до 70 кг"})
    assert r.status_code == 303
    board = (await client.get(f"{API}/results", headers=h)).json()
    assert board["items"][0]["fighter"] == "Ерлан А." and board["items"][0]["me"]
    assert board["medal_table"][0]["gold"] == 1
    ach = {a["code"]: a["earned"] for a in (await client.get(f"{API}/achievements", headers=h)).json()["items"]}
    assert ach["medal_gold"] and ach["first_tournament"] and not ach["medal_silver"]
    medals = (await client.get(f"{API}/medals", headers=h)).json()
    assert medals["gold"] == 1 and medals["tournaments"] == 1
    # удалили результат — медаль-ачивка снимается
    res = (await db.execute(select(TournamentResult))).scalar_one()
    await client.post(f"/admin/tournaments/{t.id}/results/{res.id}/delete", data={"csrf": csrf})
    ach = {a["code"]: a["earned"] for a in (await client.get(f"{API}/achievements", headers=h)).json()["items"]}
    assert not ach["medal_gold"] and not ach["first_tournament"]


async def test_tournament_apply_closed_and_withdraw(client, db):
    t = Tournament(name="Прошлый", date=local_today() + timedelta(days=5), apply_until=local_today() - timedelta(days=1))
    t2 = Tournament(name="Открытый", date=local_today() + timedelta(days=5))
    db.add_all([t, t2])
    await make_user(db)
    await db.commit()
    h = await login(client)
    assert (await client.post(f"{API}/tournaments/{t.id}/apply", json={}, headers=h)).json()["error"]["code"] == "apply_closed"
    assert (await client.post(f"{API}/tournaments/{t2.id}/apply", json={}, headers=h)).status_code == 201
    assert (await client.delete(f"{API}/tournaments/{t2.id}/apply", headers=h)).status_code == 200
    assert (await client.get(f"{API}/results", headers=h)).json() == {"items": [], "medal_table": []}


async def test_sync_medals_unit(db):
    t = Tournament(name="T", date=local_today())
    _, p = await make_user(db)
    db.add(t)
    await db.flush()
    db.add(TournamentResult(tournament_id=t.id, profile_id=p.id, fighter_name="Тест", place=3))
    await db.flush()
    new = await tsvc.sync_medals(db, p.id)
    assert {a.code for a in new} == {"medal_bronze", "first_tournament"}
    assert await tsvc.sync_medals(db, p.id) == []


# ---------- семья ----------
async def test_family_overview_and_child_visit_notification(client, db):
    from app.services.attendance import check_in
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    u, p = await make_user(db, name="Мама")
    child = Profile(user_id=u.id, is_child=True, name="Алихан Сериков")
    db.add(child)
    await db.flush()
    await create_membership(db, child, plan)
    await db.commit()
    res = await check_in(db, profile_id=child.id)
    assert res["ok"], res
    await db.commit()
    n = (await db.execute(select(Notification).where(Notification.kind == "child_visit"))).scalar_one()
    assert "Алихан" in n.title and n.user_id == u.id and "Бокс" in n.body
    h = await login(client)
    fam = (await client.get(f"{API}/family", headers=h)).json()["items"]
    assert [x["profile"]["is_child"] for x in fam] == [False, True]
    kid = fam[1]
    assert kid["checked_in_today"] and kid["visits_month"] == 1 and kid["membership"]["visits_left"] == 11
    assert fam[0]["membership"] is None
    # чужой ребёнок недоступен
    await make_user(db, "+77009990000", "Чужой")
    h2 = await login(client, "+77009990000")
    assert len((await client.get(f"{API}/family", headers=h2)).json()["items"]) == 1


async def test_admin_pages_render(client, db):
    await make_staff(db, "owner")
    await db.commit()
    await admin_login(client, "owner")
    for url in ("/admin/promos", "/admin/gifts", "/admin/tournaments", "/admin/templates", "/admin/settings",
                "/admin/journal", "/admin/analytics/money", "/admin/analytics/trainers"):
        r = await client.get(url)
        assert r.status_code == 200, url
    assert "birthday_child__title_kk" in (await client.get("/admin/templates")).text
