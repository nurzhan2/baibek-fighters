"""s19: регрессии второго аудита (docs/BUGS.md, раздел s19)."""
import hashlib
import hmac
import json
from datetime import timedelta

from sqlalchemy import select

from app.config import settings
from app.models import Gift, Payment, Profile, PromoCode, Tournament, TournamentEntry, TournamentResult
from app.services import promos
from app.timeutil import local_today, now_utc
from tests.helpers import login, make_plan, make_section, make_staff, make_user
from tests.test_admin import admin_login

API = "/api/v1"


async def _tournament(db, **kw) -> Tournament:
    t = Tournament(name="Кубок", date=local_today() + timedelta(days=5), **kw)
    db.add(t)
    await db.commit()
    return t


async def test_results_board_respects_leaderboard_opt_out(client, db):
    t = await _tournament(db)
    hidden_u, hidden = await make_user(db, "+77001110001", "Скрытый Боец")
    _, shown = await make_user(db, "+77001110002", "Видимый Боец")
    hidden_u.hide_from_leaderboard = True
    for p in (hidden, shown):
        db.add(TournamentResult(tournament_id=t.id, profile_id=p.id, fighter_name=p.name, place=1))
    await db.commit()
    h = await login(client, "+77001110002")
    board = (await client.get(f"{API}/results", headers=h)).json()
    assert [i["fighter"] for i in board["items"]] == ["Видимый Б."]
    assert [m["fighter"] for m in board["medal_table"]] == ["Видимый Б."]
    det = (await client.get(f"{API}/tournaments/{t.id}", headers=h)).json()
    assert len(det["results"]) == 1
    # свой profile_id отдаём, чужой — нет; сам скрытый боец свой результат видит
    assert board["items"][0]["profile_id"] == shown.id
    other = await login(client, "+77001110001")
    mine = (await client.get(f"{API}/results", headers=other)).json()
    assert {i["fighter"] for i in mine["items"]} == {"Скрытый Б.", "Видимый Б."}
    assert [i["profile_id"] for i in mine["items"] if i["fighter"] == "Видимый Б."] == [None]


async def test_bad_month_and_offset_are_422_not_500(client, db):
    await make_user(db)
    h = await login(client)
    for month in ("2026-13", "2026-00", "0000-01"):
        r = await client.get(f"{API}/leaderboard", params={"month": month}, headers=h)
        assert r.status_code == 422, month
    r = await client.get(f"{API}/attendances", params={"offset": -1}, headers=h)
    assert r.status_code == 422


async def test_free_purchase_with_full_discount_never_hits_provider(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box], price=20000)
    db.add(PromoCode(code="FREE100", kind="percent", value=100))
    await db.commit()
    await make_user(db)
    h = await login(client)
    r = await client.post(f"{API}/payments", json={"plan_id": plan.id, "promo_code": "FREE100"}, headers=h)
    assert r.status_code == 201, r.text
    pay = r.json()["payment"]
    assert pay["amount"] == 0 and pay["status"] == "paid" and r.json()["membership"] is not None
    p = (await db.execute(select(Payment))).scalar_one()
    assert p.external_id.startswith("free-")


async def test_abandoned_pending_payment_releases_promo(db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    u, prof = await make_user(db)
    promo = PromoCode(code="FIRST1", kind="percent", value=10, max_uses=1)
    db.add(promo)
    await db.flush()
    pay = Payment(user_id=u.id, profile_id=prof.id, plan_id=plan.id, amount=18000, method="kaspi", status="pending",
                  promo_id=promo.id)
    db.add(pay)
    await db.commit()
    assert await promos.uses(db, promo.id) == 1  # свежая ожидающая оплата держит место
    pay.created_at = now_utc() - promos.PENDING_HOLD - timedelta(minutes=1)
    await db.commit()
    assert await promos.uses(db, promo.id) == 0  # брошенная — нет


async def test_account_delete_anonymises_results_and_gifts(client, db):
    t = await _tournament(db)
    u, p = await make_user(db, "+77001110003", "Айдар Секретов")
    db.add(TournamentResult(tournament_id=t.id, profile_id=p.id, fighter_name=p.name, place=2, photo_url="/uploads/x.webp"))
    db.add(TournamentEntry(tournament_id=t.id, profile_id=p.id, status="going", note="личное", weight_class="70"))
    db.add(Gift(code="DEAD-0001", buyer_user_id=u.id, plan_name="Бокс", amount=1, recipient_name="Друг",
                recipient_phone="+77009998877", message="приватно", status="pending", expires_on=local_today()))
    db.add(Gift(code="DEAD-0002", plan_name="Бокс", amount=1, recipient_name="Айдар", recipient_phone=u.phone,
                status="redeemed", expires_on=local_today(), redeemed_profile_id=p.id))
    await db.commit()
    h = await login(client, "+77001110003")
    assert (await client.delete(f"{API}/me", headers=h)).status_code == 200
    db.expire_all()
    r = (await db.execute(select(TournamentResult))).scalar_one()
    assert r.fighter_name == "Удалён" and r.photo_url is None
    e = (await db.execute(select(TournamentEntry))).scalar_one()
    assert e.note == "" and e.weight_class == ""
    g1, g2 = (await db.execute(select(Gift).order_by(Gift.code))).scalars().all()
    assert g1.status == "cancelled" and g1.message == ""
    assert g2.recipient_name == "Удалён" and g2.recipient_phone == ""


async def test_children_limit_and_birth_date_validation(client, db):
    await make_user(db)
    h = await login(client)
    future = (local_today() + timedelta(days=3)).isoformat()
    r = await client.post(f"{API}/profiles", json={"name": "Кто-то", "birth_date": future, "parent_consent": True}, headers=h)
    assert r.status_code == 422
    for i in range(10):
        r = await client.post(f"{API}/profiles", json={"name": f"Ребёнок {i}", "birth_date": "2015-05-05",
                                                         "parent_consent": True}, headers=h)
        assert r.status_code == 201, r.text
    r = await client.post(f"{API}/profiles", json={"name": "Лишний", "birth_date": "2015-05-05", "parent_consent": True},
                          headers=h)
    assert r.status_code == 409 and r.json()["error"]["code"] == "too_many_children"


async def test_admin_forms_survive_garbage(client, db):
    _, p = await make_user(db)
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await make_staff(db, "admin")
    await db.commit()
    csrf = await admin_login(client, "admin")
    r = await client.post(f"/admin/clients/{p.id}/edit", data={"csrf": csrf, "name": "Новый", "birth_date": "32.13.2020"})
    assert r.status_code == 303
    r = await client.post(f"/admin/clients/{p.id}/sell", data={"csrf": csrf, "plan_id": str(plan.id), "method": "cash",
                                                               "amount": "99999999999999"})
    assert r.status_code == 303
    assert (await db.execute(select(Payment))).first() is None  # сумма отвергнута, платёж не создан


async def test_webhook_non_numeric_amount_is_400(client, db, monkeypatch):
    monkeypatch.setattr(settings, "kaspi_webhook_secret", "s3cret")
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    u, prof = await make_user(db)
    db.add(Payment(user_id=u.id, profile_id=prof.id, plan_id=plan.id, amount=100, method="kaspi", status="pending",
                   external_id="ext-1"))
    await db.commit()
    raw = json.dumps({"external_id": "ext-1", "status": "paid", "amount": "abc"}).encode()
    sig = hmac.new(b"s3cret", raw, hashlib.sha256).hexdigest()
    r = await client.post(f"{API}/payments/webhook/kaspi", content=raw, headers={"x-signature": sig})
    assert r.status_code == 400 and r.json()["error"]["code"] == "amount_mismatch"


async def test_trainer_cannot_add_foreign_client_to_tournament(client, db):
    t = await _tournament(db)
    _, stranger = await make_user(db, "+77001110005", "Чужой Клиент")
    await make_staff(db, "trainer")
    await db.commit()
    csrf = await admin_login(client, "trainer")
    page = await client.get(f"/admin/tournaments/{t.id}", params={"q": "Чужой"})
    assert page.status_code == 200 and "Чужой Клиент" not in page.text
    await client.post(f"/admin/tournaments/{t.id}/entries/add", data={"csrf": csrf, "profile_id": str(stranger.id)})
    assert (await db.execute(select(TournamentEntry))).first() is None


async def test_retried_purchase_returns_same_payment_and_gift(client, db):
    box = await make_section(db, "Бокс")
    plan = await make_plan(db, [box])
    await make_user(db)
    h = await login(client)
    a = await client.post(f"{API}/payments", json={"plan_id": plan.id}, headers=h)
    b = await client.post(f"{API}/payments", json={"plan_id": plan.id}, headers=h)
    assert a.status_code == b.status_code == 201
    assert a.json()["payment"]["id"] == b.json()["payment"]["id"]
    assert len((await db.execute(select(Payment))).scalars().all()) == 1
    body = {"plan_id": plan.id, "recipient_name": "Друг", "recipient_phone": "+77005550000"}
    g1 = await client.post(f"{API}/gifts", json=body, headers=h)
    g2 = await client.post(f"{API}/gifts", json=body, headers=h)
    assert g1.status_code == g2.status_code == 201, g2.text
    assert g1.json()["gift"]["code"] == g2.json()["gift"]["code"]
    assert len((await db.execute(select(Gift))).scalars().all()) == 1
