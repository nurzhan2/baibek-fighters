"""s17: Telegram-бот — очередь уведомлений, привязка, права по ролям, отчёты на фикстурах, повторы отправки."""
from datetime import datetime, time as dtime, timedelta

import pytest
from sqlalchemy import select

from app.models import Attendance, Membership, SectionTrainer, Staff, TgOutbox, Trainer, TrialRequest
from app.services import app_settings, tg, tg_events, tg_reports as rep, trials
from app.services.memberships import create_membership, record_sale
from app.tgbot import logic
from app.timeutil import TZ, local_today, now_utc
from tests.helpers import make_plan, make_section, make_slot, make_staff, make_user
from tests.test_admin import admin_login


class FakeSender:
    def __init__(self, errors=None):
        self.sent, self.errors = [], list(errors or [])

    async def send(self, chat_id, text, markup):
        if self.errors:
            err = self.errors.pop(0)
            if err is not None:
                raise err
        self.sent.append((chat_id, text, markup))


async def staff_with_tg(db, role, chat_id, login=None, trainer=None, **prefs):
    s = await make_staff(db, role, login=login or f"{role}{chat_id}", trainer=trainer)
    s.tg_chat_id, s.tg_prefs = chat_id, prefs
    await db.commit()
    return s


async def pending(db, chat_id=None):
    q = select(TgOutbox).where(TgOutbox.status == "pending").order_by(TgOutbox.id)
    if chat_id:
        q = q.where(TgOutbox.chat_id == chat_id)
    return list((await db.execute(q)).scalars())


# ---------- события и получатели ----------
async def test_sale_goes_to_owner_and_admin_not_trainer(db):
    owner = await staff_with_tg(db, "owner", 1)
    admin = await staff_with_tg(db, "admin", 2)
    await staff_with_tg(db, "trainer", 3)
    box = await make_section(db)
    plan = await make_plan(db, [box])
    _, profile = await make_user(db, name="Айдар")
    await record_sale(db, profile, plan, method="kaspi_qr", staff_id=admin.id)
    await db.commit()
    assert await tg.fan_out(db) == 2
    await db.commit()
    rows = await pending(db)
    assert {r.chat_id for r in rows} == {1, 2}
    text = rows[0].text
    assert "Новая покупка" in text and "Айдар" in text and "20 000 ₸" in text and "Kaspi QR" in text
    assert f"Продал: {admin.name}" in text
    assert owner.name  # владелец тоже получил (chat 1)


async def test_second_purchase_is_renewal(db):
    await staff_with_tg(db, "owner", 1)
    box = await make_section(db)
    plan = await make_plan(db, [box])
    _, profile = await make_user(db)
    await record_sale(db, profile, plan, method="cash", staff_id=None)
    await record_sale(db, profile, plan, method="cash", staff_id=None)
    await db.commit()
    await tg.fan_out(db)
    await db.commit()
    texts = [r.text for r in await pending(db)]
    assert "Новая покупка" in texts[0] and "Продление" in texts[1]
    assert "онлайн" in texts[0]


async def test_discount_sale_alerts_owner_only(db):
    await staff_with_tg(db, "owner", 1)
    admin = await staff_with_tg(db, "admin", 2)
    box = await make_section(db)
    plan = await make_plan(db, [box])
    _, profile = await make_user(db)
    await record_sale(db, profile, plan, method="cash", amount=5000, staff_id=admin.id)
    await db.commit()
    await tg.fan_out(db)
    await db.commit()
    sus = [r for r in await pending(db) if r.kind == "suspicious"]
    assert [r.chat_id for r in sus] == [1]
    assert "скидка 75 %" in sus[0].text and admin.name in sus[0].text


async def test_prefs_switch_off_a_kind(db):
    await staff_with_tg(db, "owner", 1, sale=False)
    await staff_with_tg(db, "admin", 2)
    box = await make_section(db)
    plan = await make_plan(db, [box])
    _, profile = await make_user(db)
    await record_sale(db, profile, plan, method="cash")
    await db.commit()
    await tg.fan_out(db)
    await db.commit()
    assert [r.chat_id for r in await pending(db)] == [2]


async def test_unlinked_and_inactive_staff_get_nothing(db):
    s = await staff_with_tg(db, "admin", 2)
    s.active = False
    await make_staff(db, "owner", login="nolink")  # без Telegram
    tg.enqueue(db, "new_client", "x")
    await db.commit()
    assert await tg.fan_out(db) == 0


async def test_cancel_reaches_only_trainer_of_that_section(db):
    box = await make_section(db, "Бокс")
    judo = await make_section(db, "Дзюдо")
    t1, t2 = Trainer(name="Т1"), Trainer(name="Т2")
    db.add_all([t1, t2])
    await db.flush()
    db.add_all([SectionTrainer(section_id=box.id, trainer_id=t1.id), SectionTrainer(section_id=judo.id, trainer_id=t2.id)])
    await db.commit()
    await staff_with_tg(db, "trainer", 11, trainer=t1)
    await staff_with_tg(db, "trainer", 12, trainer=t2)
    await staff_with_tg(db, "admin", 13)
    admin = await make_staff(db, "owner", login="who")
    tg_events.on_cancel(db, section=box, day=local_today(), start=dtime(18, 0), reason="болезнь тренера", staff_id=admin.id)
    await db.commit()
    await tg.fan_out(db)
    await db.commit()
    rows = await pending(db)
    assert {r.chat_id for r in rows} == {11, 13}
    assert "Бокс" in rows[0].text and "болезнь тренера" in rows[0].text


async def test_trial_request_notifies_with_whatsapp_button(db):
    await staff_with_tg(db, "admin", 2)
    box = await make_section(db)
    await trials.create(db, name="Руслан", phone="+77012345678", section_id=box.id, source="site",
                        preferred_time="будни вечером")
    await tg.fan_out(db)
    await db.commit()
    (row,) = await pending(db)
    assert "Заявка на пробное" in row.text and "сайт" in row.text and "будни вечером" in row.text
    assert row.markup[0][0]["url"] == "https://wa.me/77012345678"


async def test_audit_gift_alerts_owner_but_deduction_does_not(db):
    await staff_with_tg(db, "owner", 1)
    from app.services.audit import audit
    audit(db, None, "grant_visits", "membership:5", "-2")
    audit(db, None, "grant_visits", "membership:5", "+3")
    audit(db, None, "login")
    await db.commit()
    await tg.fan_out(db)
    await db.commit()
    rows = await pending(db)
    assert len(rows) == 1 and "Начислены посещения" in rows[0].text


async def test_event_rolled_back_with_transaction(db):
    await staff_with_tg(db, "owner", 1)
    tg.enqueue(db, "new_client", "не должно уйти")
    await db.rollback()
    assert await tg.fan_out(db) == 0


def test_long_text_is_chunked():
    text = "\n".join(f"строка {i} " + "я" * 100 for i in range(120))
    parts = tg.chunks(text)
    assert len(parts) > 1 and all(len(p) <= tg.MAX_LEN for p in parts)
    assert "\n".join(parts) == text
    assert all(len(p) <= tg.MAX_LEN for p in tg.chunks("я" * 10000))


# ---------- надёжная отправка ----------
async def test_deliver_success_and_retry_after(db):
    await staff_with_tg(db, "owner", 1)
    tg.enqueue(db, "new_client", "a")
    tg.enqueue(db, "new_client", "b")
    await db.commit()
    await tg.fan_out(db)
    await db.commit()
    sender = FakeSender([None, tg.SendRetryAfter(5)])
    res = await tg.deliver(db, sender)
    await db.commit()
    assert res == {"sent": 1, "retry": 1, "failed": 0}
    rows = (await db.execute(select(TgOutbox).where(TgOutbox.kind == "new_client", TgOutbox.chat_id.is_not(None))
                             .order_by(TgOutbox.id))).scalars().all()
    assert [r.status for r in rows] == ["sent", "pending"]
    assert rows[1].next_try_at > now_utc() + timedelta(seconds=4)  # подождём, сколько просит Telegram
    assert (await tg.deliver(db, FakeSender())) == {"sent": 0, "retry": 0, "failed": 0}  # рано


async def test_deliver_backoff_then_fail_and_never_raises(db):
    await staff_with_tg(db, "owner", 1)
    tg.enqueue(db, "new_client", "a")
    await db.commit()
    await tg.fan_out(db)
    await db.commit()
    sender = FakeSender([ConnectionError("net")] * 10)
    now = now_utc()
    for i in range(tg.MAX_ATTEMPTS):
        res = await tg.deliver(db, sender, now=now + timedelta(hours=i + 1))
        await db.commit()
    row = (await db.execute(select(TgOutbox).where(TgOutbox.chat_id == 1))).scalar_one()
    assert row.status == "failed" and row.attempts == tg.MAX_ATTEMPTS and "ConnectionError" in row.error
    assert res["failed"] == 1


async def test_forbidden_unlinks_staff(db):
    s = await staff_with_tg(db, "owner", 1)
    tg.enqueue(db, "new_client", "a")
    await db.commit()
    await tg.fan_out(db)
    await db.commit()
    res = await tg.deliver(db, FakeSender([tg.SendForbidden("bot was blocked")]))
    await db.commit()
    await db.refresh(s)
    assert res["failed"] == 1 and s.tg_chat_id is None


# ---------- привязка ----------
async def test_link_flow_one_time_and_expiry(db):
    s = await make_staff(db, "admin")
    code = await tg.make_link_code(db, s)
    await db.commit()
    reply = await logic.handle_command(db, 555, "start", code, "aidar")
    assert "Telegram подключён" in reply.text
    await db.refresh(s)
    assert s.tg_chat_id == 555 and s.tg_username == "aidar" and s.tg_link_code is None
    # код одноразовый
    again = await logic.handle_command(db, 777, "start", code)
    assert again.text.startswith("❌")
    # просроченный
    code2 = await tg.make_link_code(db, s)
    s.tg_link_expires = now_utc() - timedelta(minutes=1)
    await db.commit()
    assert (await logic.handle_command(db, 888, "start", code2)).text.startswith("❌")
    assert (await logic.handle_command(db, 888, "start", "ffffffffffff")).text.startswith("❌")


async def test_chat_cannot_be_linked_to_two_staff(db):
    a = await staff_with_tg(db, "admin", 555)
    b = await make_staff(db, "owner", login="b")
    code = await tg.make_link_code(db, b)
    await db.commit()
    reply = await logic.handle_command(db, 555, "start", code)
    assert "уже привязан" in reply.text and a.name in reply.text


async def test_inactive_staff_cannot_use_bot_or_link(db):
    s = await staff_with_tg(db, "owner", 5)
    s.active = False
    await db.commit()
    assert (await logic.handle_command(db, 5, "today")).text == logic.NO_ACCESS
    code = await tg.make_link_code(db, s)
    assert (await logic.handle_command(db, 6, "start", code)).text.startswith("❌")


async def test_unlinked_chat_gets_no_data(db):
    for cmd in ("today", "week", "client", "expiring", "help"):
        assert (await logic.handle_command(db, 999, cmd, "Айдар")).text == logic.NO_ACCESS
    assert (await logic.handle_callback(db, 999, "c:1")).text == logic.NO_ACCESS


# ---------- отчёты на фикстурах и права ----------
async def fixture_gym(db):
    """Зал: бокс (тренер Т1) и дзюдо; Айдар платил наличными 20 000, Мария — Kaspi QR 15 000; у Айдара завтра конец."""
    box = await make_section(db, "Бокс", capacity=10)
    judo = await make_section(db, "Дзюдо", capacity=10)
    t1 = Trainer(name="Т1")
    db.add(t1)
    await db.flush()
    db.add(SectionTrainer(section_id=box.id, trainer_id=t1.id))
    owner = await staff_with_tg(db, "owner", 1)
    admin = await staff_with_tg(db, "admin", 2)
    trainer = await staff_with_tg(db, "trainer", 3, trainer=t1)
    plan_box = await make_plan(db, [box], price=20000)
    plan_judo = await make_plan(db, [judo], price=15000)
    _, aidar = await make_user(db, "+77011111111", "Айдар")
    _, maria = await make_user(db, "+77022222222", "Мария")
    _, dana = await make_user(db, "+77033333333", "Дана")
    await record_sale(db, aidar, plan_box, method="cash", staff_id=admin.id)
    await record_sale(db, maria, plan_judo, method="kaspi_qr", staff_id=admin.id)
    await db.flush()
    am = (await db.execute(select(Membership).where(Membership.profile_id == aidar.id))).scalar_one()
    am.ends_on = local_today() + timedelta(days=1)
    slot = await make_slot(db, box, local_today().weekday())
    db.add(Attendance(profile_id=aidar.id, section_id=box.id, slot_id=slot.id, date=local_today(), membership_id=am.id))
    # Мария ходила в дзюдо — тренеру бокса она не видна
    db.add(Attendance(profile_id=maria.id, section_id=judo.id, date=local_today()))
    await db.commit()
    return owner, admin, trainer, aidar, maria, dana


async def test_owner_report_has_money_breakdown(db):
    owner, *_ = await fixture_gym(db)
    text = await rep.build_report(db, owner, "today", title="Итоги дня", tomorrow=True)
    assert "Выручка: 35 000 ₸" in text and "продаж: 2" in text
    assert "наличные: 20 000 ₸ (1)" in text and "Kaspi QR: 15 000 ₸ (1)" in text
    assert "Посещений: <b>2</b>" in text and "Новых клиентов: <b>3</b>" in text
    assert "Продажи по сотрудникам" in text and "Admin: 2 · 35 000 ₸" in text
    assert "Завтра кончается абонемент</b> (1)" in text and "Айдар" in text
    assert "Загрузка групп" in text and "Перестали ходить" in text


async def test_admin_report_has_no_revenue(db):
    _, admin, *_ = await fixture_gym(db)
    text = await rep.build_report(db, admin, "today", title="Итоги дня", tomorrow=True)
    assert "₸" not in text and "Выручка" not in text
    assert "Продаж абонементов: 2" in text and "Admin: 2" in text


async def test_trainer_report_only_own_sections_and_no_money(db):
    *_, = await fixture_gym(db)
    trainer = (await db.execute(select(Staff).where(Staff.role == "trainer"))).scalar_one()
    text = await rep.build_report(db, trainer, "today", title="Итоги дня", tomorrow=True)
    assert "₸" not in text and "Выручка" not in text and "Новых клиентов" not in text
    assert "Посещений: <b>1</b>" in text  # только бокс
    assert "Дзюдо" not in text and "Мария" not in text
    assert "Айдар" in text  # его абонемент кончается завтра


async def test_trainer_without_trainer_card_sees_nothing(db):
    await fixture_gym(db)
    lone = await staff_with_tg(db, "trainer", 9, login="lone")
    text = await rep.build_report(db, lone, "week", title="Неделя")
    assert "Посещений: <b>0</b>" in text and "Айдар" not in text
    assert await rep.find_clients(db, lone, "Айдар") == []


async def test_client_search_card_and_scopes(db):
    owner, admin, trainer, aidar, maria, dana = await fixture_gym(db)
    # по телефону (любой формат цифр) и по имени
    r = await logic.handle_command(db, 1, "client", "8 701 111 11 11")
    assert "Айдар" in r.text and "Оплатил всего: 20 000 ₸" in r.text
    assert r.buttons[0][1]["url"] == "https://wa.me/77011111111" and r.buttons[0][0]["data"] == f"call:{aidar.id}"
    # администратор — карточка без денег
    r = await logic.handle_command(db, 2, "client", "Айдар")
    assert "Айдар" in r.text and "₸" not in r.text
    # тренер бокса видит Айдара, но не Марию (дзюдо)
    assert "Айдар" in (await logic.handle_command(db, 3, "client", "Айдар")).text
    assert (await logic.handle_command(db, 3, "client", "Мария")).text.startswith("Никого")
    assert (await logic.handle_callback(db, 3, f"c:{maria.id}")).text.startswith("Клиент не найден")
    assert (await logic.handle_callback(db, 3, f"call:{maria.id}")).contact is None
    # «позвонить» → карточка контакта
    call = await logic.handle_callback(db, 1, f"call:{maria.id}")
    assert call.contact == ("+77022222222", "Мария")
    # несколько совпадений → выбор кнопками; слишком короткий запрос → ничего
    many = await logic.handle_command(db, 1, "client", "+7702")
    assert "Мария" in many.text
    db.add_all([])
    two = await logic.handle_command(db, 1, "client", "+770")
    assert two.buttons and all(b[0]["data"].startswith("c:") for b in two.buttons)
    assert (await logic.handle_command(db, 1, "client", "а")).text.startswith("Никого")
    assert (await logic.handle_command(db, 1, "client", "")).text.startswith("Укажите")


async def test_expiring_command(db):
    await fixture_gym(db)
    r = await logic.handle_command(db, 1, "expiring")
    assert "Заканчиваются абонементы" in r.text and "Айдар" in r.text and "+77011111111" in r.text
    t = await logic.handle_command(db, 3, "expiring")
    assert "Айдар" in t.text and "Мария" not in t.text


async def test_help_depends_on_role_and_unknown_command(db):
    await fixture_gym(db)
    assert "включая деньги" in (await logic.handle_command(db, 1, "help")).text
    assert "без денег" in (await logic.handle_command(db, 3, "help")).text
    assert "Не знаю" in (await logic.handle_command(db, 1, "hack")).text


async def test_unlink_command(db):
    owner, *_ = await fixture_gym(db)
    await logic.handle_command(db, 1, "unlink")
    await db.refresh(owner)
    assert owner.tg_chat_id is None
    assert (await logic.handle_command(db, 1, "today")).text == logic.NO_ACCESS


def test_money_format():
    assert rep.kzt(20000) == "20 000 ₸" and rep.kzt(0) == "0 ₸" and rep.kzt(1234567) == "1 234 567 ₸"


# ---------- ежедневный отчёт ----------
def test_report_due_window():
    d = lambda h, m: datetime(2026, 10, 11, h, m, tzinfo=TZ)  # noqa: E731
    assert not rep.report_due(d(21, 59), "22:00", None)
    assert rep.report_due(d(22, 0), "22:00", None)
    assert rep.report_due(d(23, 30), "22:00", "2026-10-10")
    assert not rep.report_due(d(22, 5), "22:00", "2026-10-11")  # сегодня уже слали
    assert not rep.report_due(d(2, 0), "22:00", None)  # слишком поздно — не шлём «вчерашнее» ночью
    assert rep.report_due(d(9, 30), "09:15", None)
    assert rep.report_due(d(22, 0), "мусор", None)  # кривое время → 22:00 по умолчанию


async def test_daily_report_sent_once_per_day_per_role(db):
    owner, admin, trainer, *_ = await fixture_gym(db)
    trainer.tg_prefs = {"report": False}
    await db.commit()
    now = datetime.now(TZ).replace(hour=22, minute=1)
    assert await logic.run_daily_report(db, now) >= 2
    assert await logic.run_daily_report(db, now + timedelta(minutes=1)) == 0
    rows = await pending(db)
    assert {r.chat_id for r in rows} == {1, 2}  # тренер отключил отчёт
    assert "Выручка" in next(r.text for r in rows if r.chat_id == 1)
    assert "Выручка" not in next(r.text for r in rows if r.chat_id == 2)
    assert await app_settings.get(db, "tg_report_last") == now.date().isoformat()


async def test_daily_report_respects_custom_time(db):
    await fixture_gym(db)
    await app_settings.set_value(db, "tg_report_time", "20:30")
    await db.commit()
    day = datetime.now(TZ).replace(hour=20, minute=0)
    assert await logic.run_daily_report(db, day) == 0
    assert await logic.run_daily_report(db, day.replace(minute=45)) > 0


# ---------- админка ----------
async def test_admin_link_prefs_unlink_and_report_time(client, db):
    await make_staff(db, "owner", login="owner")
    admin = await make_staff(db, "admin", login="adm")
    await db.commit()
    csrf = await admin_login(client, "owner")
    r = await client.post(f"/admin/staff/{admin.id}/tg-link", data={"csrf": csrf}, follow_redirects=True)
    assert "15 минут" in r.text
    await db.refresh(admin)
    assert admin.tg_link_code and admin.tg_link_expires > now_utc()
    assert admin.tg_link_code in r.text  # без имени бота показываем код для команды /start
    reply = await logic.handle_command(db, 42, "start", admin.tg_link_code, "adm_tg")
    assert "подключён" in reply.text
    page = await client.get("/admin/staff")
    assert "@adm_tg" in page.text and "Отключить Telegram" in page.text
    # галочки: выключаем «новый клиент»
    await client.post(f"/admin/staff/{admin.id}/tg-prefs", data={"csrf": csrf, "sale": "on", "trial": "on", "cancel": "on",
                                                                  "payment_failed": "on", "report": "on"})
    await db.refresh(admin)
    assert admin.tg_prefs["new_client"] is False and admin.tg_prefs["sale"] is True
    assert "suspicious" not in admin.tg_prefs  # админу эта категория не положена
    assert not tg.kind_enabled(admin, "new_client") and not tg.kind_enabled(admin, "suspicious")
    # время отчёта
    bad = await client.post("/admin/tg/settings", data={"csrf": csrf, "report_time": "25:99"}, follow_redirects=True)
    assert "ЧЧ:ММ" in bad.text
    await client.post("/admin/tg/settings", data={"csrf": csrf, "report_time": "21:15"})
    assert await app_settings.get(db, "tg_report_time") == "21:15"
    await client.post(f"/admin/staff/{admin.id}/tg-unlink", data={"csrf": csrf})
    await db.refresh(admin)
    assert admin.tg_chat_id is None


async def test_only_owner_manages_telegram(client, db):
    admin = await make_staff(db, "admin", login="adm")
    await db.commit()
    csrf = await admin_login(client, "adm")
    r = await client.post(f"/admin/staff/{admin.id}/tg-link", data={"csrf": csrf}, follow_redirects=False)
    assert r.status_code in (302, 303, 403) and not r.headers.get("location", "").endswith("/admin/staff")
    await db.refresh(admin)
    assert admin.tg_link_code is None


async def test_trial_via_api_and_new_client_via_otp_enqueue(client, db):
    await staff_with_tg(db, "owner", 1)
    from tests.helpers import login
    h = await login(client, "+77055555555")  # новый клиент
    await client.post("/api/v1/trial-requests", headers=h, json={"name": "Друг"})
    await tg.fan_out(db)
    await db.commit()
    kinds = sorted(r.kind for r in await pending(db))
    assert kinds == ["new_client", "trial"]
    assert (await db.execute(select(TrialRequest))).scalars().first().name == "Друг"


# ---------- оболочка aiogram (без сети) ----------
async def test_aiogram_sender_maps_errors_and_keyboard():
    from aiogram.exceptions import TelegramForbiddenError, TelegramRetryAfter
    from aiogram.methods import SendMessage
    from app.tgbot import bot as shell

    class FakeBot:
        def __init__(self, exc=None):
            self.exc, self.calls = exc, []

        async def send_message(self, chat_id, text, reply_markup=None, disable_web_page_preview=None):
            if self.exc:
                raise self.exc
            self.calls.append((chat_id, text, reply_markup))

    m = SendMessage(chat_id=1, text="x")
    ok = FakeBot()
    await shell.AiogramSender(ok).send(1, "hi", [[{"text": "WA", "url": "https://wa.me/1"}, {"text": "Позвонить", "data": "call:1"}]])
    kb = ok.calls[0][2]
    assert kb.inline_keyboard[0][0].url == "https://wa.me/1" and kb.inline_keyboard[0][1].callback_data == "call:1"
    with pytest.raises(tg.SendRetryAfter) as e:
        await shell.AiogramSender(FakeBot(TelegramRetryAfter(m, "flood", 7))).send(1, "x", None)
    assert e.value.seconds == 7
    with pytest.raises(tg.SendForbidden):
        await shell.AiogramSender(FakeBot(TelegramForbiddenError(m, "blocked"))).send(1, "x", None)
    assert shell.keyboard(None) is None


def test_dispatcher_registers_commands_and_bot_refuses_to_start_without_token(monkeypatch):
    import asyncio
    from app.config import settings
    from app.tgbot import bot as shell
    dp = shell.build_dispatcher()
    assert len(dp.sub_routers) == 0 and dp.message.handlers and dp.callback_query.handlers
    monkeypatch.setattr(settings, "telegram_bot_token", "")
    with pytest.raises(SystemExit):
        asyncio.run(shell.run())
