"""Демо-данные: python -m app.seed
Идемпотентен: если зал уже заполнен — ничего не делает (--force пересоздаёт данные).
Только для dev/демо-стендов: при APP_ENV != dev нужен флаг --i-know-this-is-demo; прод стартует через app.bootstrap."""
import asyncio
import random
import sys
from datetime import datetime, time, timedelta

from sqlalchemy import select, text

from app.db import Base, SessionLocal, engine
from app.models import (Attendance, Membership, News, Notification, Payment, Plan, Profile, Room, ScheduleSlot, Section,
                        SectionTrainer, Staff, StreakState, Trainer, TrialRequest, User, WeightLog)
from app.security import hash_password
from app.services import achievements
from app.services.memberships import create_membership
from app.services.schedule import slots_for_range
from app.services.streaks import recalculate
from app.timeutil import TZ, local_today, week_start

random.seed(20261008)

TRAINERS = [
    ("Бауыржан Сериков", "Мастер спорта по боксу, чемпион РК среди любителей", "Мастер спорта, 12 лет тренерского стажа"),
    ("Данияр Оспанов", "Профессиональный боец ММА, тренер по ММА и грэпплингу", "Чемпион Казахстана по ММА, кмс по самбо"),
    ("Асхат Жумабеков", "Тренер по вольной борьбе и детским группам", "Мастер спорта по вольной борьбе, судья нац. категории"),
]
# название, цвет, иконка, вместимость, запись, дети, тренер (индекс)
SECTIONS = [
    ("ММА", "#E10600", "sports_mma", 15, True, False, 1),
    ("Бокс", "#F5B301", "sports_kabaddi", 20, False, False, 0),
    ("Вольная борьба", "#3b82f6", "sports_gymnastics", 20, False, False, 2),
    ("Кикбоксинг", "#a855f7", "sports_martial_arts", 20, False, False, 0),
    ("Грэпплинг", "#10b981", "sports_handball", 16, False, False, 1),
    ("Детские группы", "#f97316", "child_care", 18, False, True, 2),
]
# секция → [(день недели, начало, конец, зал)]
SCHEDULE = {
    "ММА": [(1, "19:00", "20:30", "Большой зал"), (3, "19:00", "20:30", "Большой зал"), (5, "11:00", "12:30", "Большой зал")],
    "Бокс": [(0, "19:00", "20:30", "Ринг"), (2, "19:00", "20:30", "Ринг"), (4, "19:00", "20:30", "Ринг")],
    "Вольная борьба": [(0, "18:00", "19:30", "Борцовский ковёр"), (2, "18:00", "19:30", "Борцовский ковёр"),
                       (4, "18:00", "19:30", "Борцовский ковёр")],
    "Кикбоксинг": [(1, "18:00", "19:30", "Ринг"), (3, "18:00", "19:30", "Ринг"), (5, "09:30", "11:00", "Ринг")],
    "Грэпплинг": [(1, "20:45", "22:00", "Борцовский ковёр"), (3, "20:45", "22:00", "Борцовский ковёр"),
                  (6, "11:00", "12:30", "Борцовский ковёр")],
    "Детские группы": [(0, "16:00", "17:00", "Борцовский ковёр"), (2, "16:00", "17:00", "Борцовский ковёр"),
                       (4, "16:00", "17:00", "Борцовский ковёр")],
}
KK_NAMES = {"Вольная борьба": "Еркін күрес", "Детские группы": "Балалар топтары"}
ADULTS = ["Ерлан Ахметов", "Айдос Кенжебаев", "Нурсултан Абдрахманов", "Арман Беков", "Диас Турсынов",
          "Мадина Исабекова", "Алибек Сейтказин", "Рустем Калиев", "Жандос Муратов", "Тимур Нигматуллин",
          "Дана Оразбаева", "Санжар Жумагулов", "Бекзат Кусаинов", "Айгерим Сапарова", "Ильяс Мукашев",
          "Анель Токтарова", "Мейрам Есенов", "Адиль Каримов", "Виктор Ли", "Азамат Бакиров",
          "Куаныш Темирбеков", "Олжас Рахимов", "Алия Нурпеисова", "Дастан Серикбаев", "Тоқтар Әлім"]
KIDS = ["Амир Ахметов", "Малика Кенжебаева", "Алихан Беков", "Томирис Калиева", "Нурали Муратов"]


async def reset(session):
    names = ", ".join(f'"{t.name}"' for t in Base.metadata.sorted_tables)
    await session.execute(text(f"TRUNCATE {names} RESTART IDENTITY CASCADE"))
    await session.commit()


async def seed(force: bool = False) -> None:
    async with SessionLocal() as s:
        if force:
            await reset(s)
        if (await s.execute(select(Staff.id).limit(1))).first():
            print("Данные уже есть (используйте --force для пересоздания).")
            return
        today = local_today()

        # --- персонал, тренеры, секции ---
        trainers = [Trainer(name=n, bio=b, regalia=r, sort=i) for i, (n, b, r) in enumerate(TRAINERS)]
        s.add_all(trainers)
        await s.flush()
        s.add(Staff(login="owner", password_hash=hash_password("owner123"), name="Владелец", role="owner"))
        s.add(Staff(login="admin", password_hash=hash_password("admin123"), name="Администратор", role="admin"))
        for i, t in enumerate(trainers, 1):
            s.add(Staff(login=f"trainer{i}", password_hash=hash_password("trainer123"), name=t.name,
                        role="trainer", trainer_id=t.id))
        sections: dict[str, Section] = {}
        for i, (name, color, icon, cap, booking, kids, ti) in enumerate(SECTIONS):
            sec = Section(name=name, name_kk=KK_NAMES.get(name, ""), color=color, icon=icon, capacity=cap,
                          requires_booking=booking, is_kids=kids, sort=i, description=f"Секция «{name}» в Baibek Fighters",
                          age_min=6 if kids else 16, age_max=12 if kids else None)
            s.add(sec)
            await s.flush()
            s.add(SectionTrainer(section_id=sec.id, trainer_id=trainers[ti].id))
            sections[name] = sec
        await s.flush()

        # --- тарифы: каждая секция 20 000 ₸ / 12 посещений / 30 дней (ТЗ 5.2) + пара комбо ---
        plans: dict[str, Plan] = {}
        for i, (name, *_rest) in enumerate(SECTIONS):
            p = Plan(name=f"{name} · 12 занятий", section_ids=[sections[name].id], price=20000, visits=12,
                     duration_days=30, sort=i, audience="kids" if sections[name].is_kids else "all")
            s.add(p)
            plans[name] = p
        combo = Plan(name="Бокс + ММА · 20 занятий", section_ids=[sections["Бокс"].id, sections["ММА"].id],
                     price=32000, visits=20, duration_days=30, sort=10, audience="adults",
                     description="Комбо на две секции", old_price=40000, promo_label="−20 % до конца месяца",
                     promo_label_kk="Ай соңына дейін −20 %")
        unlim = Plan(name="Безлимит · все секции", section_ids=[x.id for x in sections.values() if not x.is_kids],
                     price=38000, visits=None, duration_days=30, sort=11,
                     description="Любые взрослые секции без ограничений")
        s.add_all([combo, unlim])
        await s.flush()

        # --- расписание (действует задолго до сегодняшнего дня — стрик считается по нему) ---
        valid_from = today - timedelta(days=75)
        rooms: dict[str, Room] = {}
        for i, rn in enumerate(dict.fromkeys(r[3] for rows in SCHEDULE.values() for r in rows)):
            rooms[rn] = Room(name=rn, sort=i)
            s.add(rooms[rn])
        await s.flush()
        for name, rows in SCHEDULE.items():
            tr = trainers[[x[6] for x in SECTIONS if x[0] == name][0]]
            for wd, a, b, room in rows:
                s.add(ScheduleSlot(section_id=sections[name].id, trainer_id=tr.id, weekday=wd,
                                   start_time=time(*map(int, a.split(":"))), end_time=time(*map(int, b.split(":"))),
                                   room=room, room_id=rooms[room].id, valid_from=valid_from))
        await s.flush()
        await achievements.ensure_catalog(s)

        # --- клиенты ---
        sec_list = [x for x in sections.values() if not x.is_kids]
        clients: list[tuple[Profile, list[Section], float, int | None]] = []
        for i, name in enumerate(ADULTS):
            u = User(phone=f"+7701100{i + 1:04d}", referral_code=f"DEMO{i + 1:03d}", onboarded=True)
            s.add(u)
            await s.flush()
            p = Profile(user_id=u.id, name=name, gender="f" if name.split()[0].endswith(("а", "я", "ь")) and
                        name.split()[0] not in ("Ерлан", "Нурсултан") else "m",
                        birth_date=today.replace(year=today.year - random.randint(18, 40)) - timedelta(days=random.randint(0, 300)),
                        height_cm=random.randint(160, 190), weight_kg=random.randint(58, 95),
                        experience=random.choice(["newbie", "1_3", "3_plus"]),
                        goal=random.choice(["lose_weight", "get_fit", "learn", "compete"]))
            s.add(p)
            await s.flush()
            secs = random.sample(sec_list, 2 if i % 7 == 0 else 1)
            propensity = 1.0 if i == 0 else random.choice([0.9, 0.8, 0.7, 0.6, 0.5, 0.4])  # i=0 — «витринный» клиент для демо
            lost_after = 16 if i in (3, 11, 19) else None  # «пропали больше двух недель»
            clients.append((p, secs, propensity, lost_after))
        for i, name in enumerate(KIDS):  # дети: по два на родителя-демо
            parent = (await s.execute(select(User).where(User.phone == f"+7701100{i + 1:04d}"))).scalar_one()
            p = Profile(user_id=parent.id, is_child=True, name=name,
                        birth_date=today.replace(year=today.year - random.randint(6, 13)) - timedelta(days=random.randint(0, 300)))
            s.add(p)
            await s.flush()
            clients.append((p, [sections["Детские группы"]], random.choice([0.9, 0.7, 0.6]), None))

        # --- абонементы, платежи, посещения за два месяца ---
        now_local = datetime.now(TZ)
        occ_cache = {}
        slots_all = await slots_for_range(s, today - timedelta(days=62), today)
        for slot, d, cancelled in slots_all:
            occ_cache.setdefault(slot.section_id, []).append((slot, d))
        for idx, (p, secs, propensity, lost_after) in enumerate(clients):
            first = today - timedelta(days=random.randint(35, 62))
            mems: list[Membership] = []
            start = first
            while start <= today:
                plan = plans[secs[0].name] if len(secs) == 1 else combo if {x.name for x in secs} == {"Бокс", "ММА"} else plans[secs[0].name]
                if idx == 0:
                    plan = unlim  # витринному клиенту — безлимит, чтобы стрик и недели были «живые»
                m = await create_membership(s, p, plan, today=start)
                mems.append(m)
                s.add(Payment(user_id=p.user_id, profile_id=p.id, plan_id=plan.id, membership_id=m.id,
                              amount=plan.price, method=random.choice(["cash", "kaspi_manual", "transfer", "mock"]),
                              status="paid", section_ids=list(plan.section_ids), staff_id=None,
                              paid_at=datetime.combine(start, time(12, 0), tzinfo=TZ),
                              created_at=datetime.combine(start, time(12, 0), tzinfo=TZ)))
                start = m.ends_on + timedelta(days=0 if idx == 0 else random.choice([0, 0, 1, 3]))  # иногда пауза между продлениями
                if idx % 9 == 5 and len(mems) == 1:
                    break  # часть клиентов не продлилась — абонемент истёк
            await s.flush()
            # посещения: по слотам секций клиента, пока есть покрывающий абонемент с остатком
            sec_ids = {x.id for x in secs}
            days = sorted(((d, slot) for sid in sec_ids for slot, d in occ_cache.get(sid, [])), key=lambda x: (x[0], x[1].start_time))
            for d, slot in days:
                if lost_after and d > today - timedelta(days=lost_after):
                    continue
                if d == today and datetime.combine(d, slot.start_time, tzinfo=TZ) > now_local:
                    continue
                if random.random() > propensity:
                    continue
                m = next((m for m in mems if m.starts_on <= d <= m.ends_on and slot.section_id in m.section_ids
                          and (m.visits_left is None or m.visits_left > 0)), None)
                if m is None:
                    continue
                if m.visits_left is not None:
                    m.visits_left -= 1
                s.add(Attendance(
                    profile_id=p.id, membership_id=m.id, section_id=slot.section_id, slot_id=slot.id, date=d,
                    checked_at=datetime.combine(d, slot.start_time, tzinfo=TZ) - timedelta(minutes=random.randint(0, 12)),
                    method="qr" if random.random() < 0.85 else "manual"))
            await s.flush()
            # финальный штрих: пара клиентов на грани окончания — для напоминаний и списков обзвона
            if idx == 1 and mems and mems[-1].visits_left:  # второй клиент — на грани окончания посещений
                mems[-1].visits_left = 2
            if idx == 2:
                mems[-1].ends_on = today + timedelta(days=2)
            await recalculate(s, p.id, today)
            st = (await s.get(StreakState, p.id))
            await achievements.evaluate(s, p.id, streak_best=st.best, week_best=st.week_best)

        # --- вес, заявки, новости, уведомления ---
        demo = clients[0][0]
        for k in range(6):
            s.add(WeightLog(profile_id=demo.id, date=today - timedelta(days=7 * (5 - k)), weight_kg=84 - k * 0.8))
        s.add(TrialRequest(name="Руслан", phone="+77012345678", section_id=sections["Бокс"].id, comment="Хочу попробовать в субботу"))
        s.add(TrialRequest(name="Камила", phone="+77023456789", section_id=sections["Детские группы"].id, comment="Дочке 8 лет"))
        s.add_all([
            News(title="Открытый турнир по боксу", body="Приглашаем всех желающих! Регистрация у администратора."),
            News(title="Скидка 10% на комбо-абонемент", body="Бокс + ММА — до конца месяца 32 000 ₸ вместо 40 000 ₸."),
            News(title="Детский сбор в выходные", body="Пробное занятие для детей 6–12 лет — бесплатно."),
        ])
        s.add(Notification(user_id=clients[0][0].user_id, profile_id=clients[0][0].id, kind="broadcast",
                           title="Добро пожаловать в Baibek Fighters!", body="Удачных тренировок 🥊"))
        await s.commit()
        n_att = (await s.execute(text("select count(*) from attendances"))).scalar_one()
        print(f"Готово: {len(clients)} профилей, {n_att} посещений. Вход в админку: owner / owner123 "
              f"(СМЕНИТЕ пароль), admin / admin123, trainer1 / trainer123")


async def main() -> None:
    # Сид создаёт выдуманных клиентов и известные пароли: на проде только с явным подтверждением.
    from app.config import settings
    if not settings.is_dev and "--i-know-this-is-demo" not in sys.argv:
        raise SystemExit("APP_ENV != dev: демо-сид создаёт фейковых клиентов. Для прода используйте python -m app.bootstrap "
                         "(или добавьте --i-know-this-is-demo для демо-стенда).")
    await seed(force="--force" in sys.argv)
    await engine.dispose()


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    asyncio.run(main())
