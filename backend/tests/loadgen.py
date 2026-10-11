"""Генератор нагрузки для аналитики: N клиентов и M посещений за год, целиком на стороне Postgres
(generate_series), чтобы 100 000 строк вставлялись за секунды. Данные заведомо синтетические:
«Клиент 00001», телефоны +7 700 000 xx xx. Только для тестовой БД и скриншотов."""
from datetime import time

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.security import hash_password
from app.timeutil import local_today


def _t(hhmm: str) -> time:
    h, m = map(int, hhmm.split(":"))
    return time(h, m)

SECTIONS = [("Бокс", "#E10600", False, 16), ("MMA", "#DA842D", False, 14), ("Кикбоксинг", "#51D33A", False, 16),
            ("Борьба", "#05C754", False, 12), ("Бокс дети", "#98DE1E", True, 20), ("Фитнес", "#B9B9B9", False, 18)]
TRAINERS = ["Баймухан Б.", "Ерлан К.", "Асель Т.", "Данияр М.", "Руслан О."]
# (секция, тренер, дни недели, начало, конец)
SLOTS = [(0, 0, (0, 2, 4), "19:00", "20:30"), (0, 0, (1, 3), "07:30", "09:00"), (1, 1, (0, 2, 4), "20:30", "22:00"),
         (1, 1, (5,), "12:00", "13:30"), (2, 2, (1, 3, 5), "18:30", "20:00"), (3, 3, (0, 3), "18:00", "19:30"),
         (4, 4, (0, 2, 4), "16:00", "17:00"), (4, 4, (5, 6), "10:00", "11:00"), (5, 2, (1, 3), "10:00", "11:00"),
         (5, 2, (6,), "11:00", "12:00")]
PLANS = [("Бокс 12", [0], 20000, 12), ("MMA 12", [1], 22000, 12), ("Кикбоксинг 8", [2], 16000, 8),
         ("Борьба безлимит", [3], 25000, None), ("Дети 8", [4], 15000, 8), ("Фитнес 12", [5], 14000, 12),
         ("Комбо бокс+MMA", [0, 1], 32000, None)]


async def generate(session: AsyncSession, clients: int = 5000, visits: int = 100_000) -> dict:
    today = local_today()
    x = session.execute
    sec_ids = []
    for i, (name, color, kids, cap) in enumerate(SECTIONS):
        sec_ids.append((await x(text("INSERT INTO sections (name, name_kk, description, description_kk, color, icon, capacity,"
                                     " requires_booking, is_kids, active, sort) VALUES (:n, '', '', '', :c, 'sports_mma', :cap,"
                                     " false, :k, true, :s) RETURNING id"), {"n": name, "c": color, "cap": cap, "k": kids, "s": i})).scalar_one())
    tr_ids = []
    for i, name in enumerate(TRAINERS):
        tr_ids.append((await x(text("INSERT INTO trainers (name, bio, regalia, active, sort) VALUES (:n, '', '', true, :s) RETURNING id"),
                               {"n": name, "s": i})).scalar_one())
    for si, ti, wds, st, en in SLOTS:
        await x(text("INSERT INTO section_trainers VALUES (:s, :t) ON CONFLICT DO NOTHING"), {"s": sec_ids[si], "t": tr_ids[ti]})
        for wd in wds:
            await x(text("INSERT INTO schedule_slots (section_id, trainer_id, weekday, start_time, end_time, room, valid_from)"
                         " VALUES (:s, :t, :w, CAST(:a AS time), CAST(:b AS time), '', CAST(:vf AS date) - 400)"),
                    {"s": sec_ids[si], "t": tr_ids[ti], "w": wd, "a": _t(st), "b": _t(en), "vf": today})
    for i, (name, secs, price, v) in enumerate(PLANS):
        await x(text("INSERT INTO plans (name, name_kk, description, description_kk, audience, promo_label, promo_label_kk,"
                     " section_ids, price, visits, duration_days, start_on_first_visit, active, sort)"
                     " VALUES (:n, '', '', '', 'all', '', '', :s, :p, :v, 30, false, true, :o)"),
                {"n": name, "s": [sec_ids[k] for k in secs], "p": price, "v": v, "o": i})
    staff = []
    for login, role in (("owner", "owner"), ("admin", "admin"), ("admin2", "admin")):
        staff.append((await x(text("INSERT INTO staff (login, password_hash, name, role, token_version, active) VALUES"
                                   " (:l, :h, :n, :r, 0, true) ON CONFLICT (login) DO UPDATE SET role = EXCLUDED.role RETURNING id"),
                              {"l": login, "h": hash_password("pass1234"), "n": login.title(), "r": role})).scalar_one())

    kids = clients * 14 // 100
    adults = clients - kids
    p = {"today": today, "adults": adults, "kids": kids}
    # взрослые: аккаунт + профиль, зарегистрированы равномерно за год
    await x(text("""INSERT INTO users (phone, lang, referral_code, hide_from_leaderboard, push_enabled, onboarded,
                        bonus_visits, discount_percent, token_version, created_at)
        SELECT '+7700' || lpad(g::text, 7, '0'), 'ru', 'LG' || g, false, true, true, 0, 0, 0,
               now() - random() * interval '365 days' FROM generate_series(1, :adults) g"""), p)
    await x(text("""INSERT INTO profiles (user_id, is_child, name, section_ids, created_at)
        SELECT u.id, false, 'Клиент ' || lpad(substr(u.phone, 6)::int::text, 5, '0'), '{}', u.created_at
        FROM users u WHERE u.referral_code LIKE 'LG%'"""), p)
    await x(text("""INSERT INTO profiles (user_id, is_child, name, section_ids, created_at)
        SELECT u.id, true, 'Ребёнок ' || g, '{}', u.created_at + interval '1 day'
        FROM generate_series(1, :kids) g
        JOIN LATERAL (SELECT id, created_at FROM users WHERE referral_code = 'LG' || (1 + (g * 7) % :adults)) u ON true"""), p)
    # абонементы: первый куплен в случайный день после регистрации (CTE MATERIALIZED — иначе random() пересчитывается в JOIN)
    await x(text("""
        WITH pl AS (SELECT id, name, section_ids, price, visits, row_number() OVER (ORDER BY id) rn, count(*) OVER () n FROM plans),
        g AS MATERIALIZED (SELECT pr.id pid, pr.created_at FROM profiles pr),
        pick AS MATERIALIZED (SELECT g.*, 1 + floor(random() * 7)::int rn,
                        greatest(g.created_at, now() - interval '365 days') + random() * (now() - greatest(g.created_at, now() - interval '365 days')) AS bought
                 FROM g)
        INSERT INTO memberships (profile_id, plan_id, name, section_ids, visits_total, visits_left, duration_days,
                                 starts_on, ends_on, status, expiry_notified, created_at)
        SELECT pick.pid, pl.id, pl.name, pl.section_ids, pl.visits,
               CASE WHEN pl.visits IS NULL THEN NULL ELSE floor(random() * (pl.visits + 1))::int END, 30,
               (pick.bought AT TIME ZONE 'Asia/Almaty')::date, (pick.bought AT TIME ZONE 'Asia/Almaty')::date + 30,
               'active', false, pick.bought
        FROM pick JOIN pl ON pl.rn = pick.rn"""), p)
    # продления: ~45 % клиентов берут следующий абонемент того же тарифа около конца предыдущего (до 3 раз)
    for _ in range(3):
        await x(text("""
            WITH last AS MATERIALIZED (SELECT DISTINCT ON (profile_id) * FROM memberships ORDER BY profile_id, id DESC),
            nxt AS MATERIALIZED (SELECT last.*, last.created_at + (25 + random() * 20) * interval '1 day' AS bought FROM last
                                 WHERE random() < 0.45)
            INSERT INTO memberships (profile_id, plan_id, name, section_ids, visits_total, visits_left, duration_days,
                                     starts_on, ends_on, status, expiry_notified, created_at)
            SELECT profile_id, plan_id, name, section_ids, visits_total,
                   CASE WHEN visits_total IS NULL THEN NULL ELSE floor(random() * (visits_total + 1))::int END, 30,
                   (bought AT TIME ZONE 'Asia/Almaty')::date, (bought AT TIME ZONE 'Asia/Almaty')::date + 30, 'active', false, bought
            FROM nxt WHERE bought < now()"""))
    await x(text("""
        INSERT INTO payments (user_id, profile_id, plan_id, membership_id, amount, method, status, staff_id, section_ids,
                              comment, created_at, paid_at)
        SELECT pr.user_id, m.profile_id, m.plan_id, m.id,
               CASE WHEN random() < 0.05 THEN (pl.price * 0.8)::int ELSE pl.price END,
               (ARRAY['kaspi', 'cash', 'kaspi_transfer', 'kaspi_qr', 'cash'])[1 + floor(random() * 5)::int],
               'paid', CASE WHEN random() < 0.6 THEN (ARRAY[CAST(:s1 AS integer), CAST(:s2 AS integer)])[1 + floor(random() * 2)::int] END,
               m.section_ids, '', m.created_at, m.created_at
        FROM memberships m JOIN profiles pr ON pr.id = m.profile_id JOIN plans pl ON pl.id = m.plan_id"""),
            {**p, "s1": staff[1], "s2": staff[2]})
    # посещения: клиент приходит на реальное занятие (слот), за 0–15 минут до начала; дубликаты отсекает уникальный индекс
    sql = text("""
        WITH sl AS (SELECT id, section_id, weekday, start_time, row_number() OVER (ORDER BY id) rn, count(*) OVER () n
                    FROM schedule_slots),
             ids AS (SELECT array_agg(id) a, count(*) n FROM profiles),
             g AS MATERIALIZED (SELECT ids.a[1 + floor(random() * ids.n)::int] pid, 1 + floor(random() * (SELECT max(n) FROM sl))::int rn,
                          floor(random() * random() * 52)::int wk
                   FROM generate_series(1, :batch), ids)
        INSERT INTO attendances (profile_id, section_id, slot_id, date, checked_at, method, staff_id)
        SELECT g.pid, sl.section_id, sl.id, dd.d,
               ((dd.d + sl.start_time) - random() * interval '15 minutes') AT TIME ZONE 'Asia/Almaty',
               CASE WHEN random() < 0.08 THEN 'manual' ELSE 'qr' END, CASE WHEN random() < 0.9 THEN CAST(:s1 AS integer) ELSE CAST(:s2 AS integer) END
        FROM g JOIN sl ON sl.rn = g.rn
        CROSS JOIN LATERAL (SELECT CAST(:today AS date) - (g.wk * 7 + ((extract(isodow FROM CAST(:today AS date))::int - 1 - sl.weekday + 7) % 7)) d) dd
        ON CONFLICT DO NOTHING""")
    have = 0
    while have < visits:
        await x(sql, {**p, "batch": int((visits - have) * 1.1) + 10, "s1": staff[1], "s2": staff[2]})
        have = (await x(text("SELECT count(*) FROM attendances"))).scalar_one()
    if have > visits:
        await x(text("DELETE FROM attendances WHERE id IN (SELECT id FROM attendances ORDER BY id DESC LIMIT :k)"),
                {"k": have - visits})
    await x(text("""INSERT INTO trial_requests (name, phone, section_id, comment, status, created_at)
        SELECT 'Заявка ' || g, '+7701' || lpad(g::text, 7, '0'), (SELECT id FROM sections ORDER BY random() LIMIT 1), '',
               (ARRAY['new', 'contacted', 'done'])[1 + floor(random() * 3)::int], now() - random() * interval '120 days'
        FROM generate_series(1, 300) g"""))
    await x(text("""INSERT INTO referrals (referrer_user_id, referred_user_id, status, bonus_visits, created_at)
        SELECT u1.id, u2.id, CASE WHEN random() < 0.5 THEN 'rewarded' ELSE 'pending' END, 2, u2.created_at
        FROM (SELECT id, created_at, row_number() OVER (ORDER BY id) rn FROM users) u2
        JOIN (SELECT id, row_number() OVER (ORDER BY id) rn FROM users) u1 ON u1.rn = 1 + (u2.rn * 13) % 60
        WHERE u2.rn % 17 = 0 AND u1.id <> u2.id"""))
    await x(text("""INSERT INTO class_ratings (attendance_id, profile_id, section_id, trainer_id, stars, comment, created_at)
        SELECT a.id, a.profile_id, a.section_id, sl.trainer_id, 3 + floor(random() * 3)::int, '', a.checked_at
        FROM attendances a JOIN schedule_slots sl ON sl.id = a.slot_id WHERE a.id % 25 = 0"""))
    await x(text("""INSERT INTO audit_log (staff_id, action, target, details, source, created_at)
        SELECT a.staff_id, CASE WHEN a.method = 'manual' THEN 'checkin_manual' ELSE 'checkin' END,
               'profile:' || a.profile_id, '', CASE WHEN a.id % 3 = 0 THEN 'staff_app' ELSE 'admin' END, a.checked_at
        FROM attendances a WHERE a.id % 5 = 0"""))
    await session.commit()
    # статистика планировщика, как на живой базе после autovacuum, — иначе планы на свежих 100 000 строках случайны
    await x(text("ANALYZE"))
    return {"profiles": (await x(text("SELECT count(*) FROM profiles"))).scalar_one(),
            "attendances": (await x(text("SELECT count(*) FROM attendances"))).scalar_one()}
