from datetime import date, timedelta

from app.models import Attendance, Membership, SlotCancellation
from app.services.streaks import recalculate
from tests.helpers import make_section, make_slot, make_user

# 2026-09-14 — понедельник. Расписание секции: Пн, Ср, Пт.
MON = date(2026, 9, 14)


async def _world(db, member_from=MON):
    box = await make_section(db)
    slots = [await make_slot(db, box, wd, valid_from=date(2026, 1, 1)) for wd in (0, 2, 4)]
    _, p = await make_user(db)
    m = Membership(profile_id=p.id, name="t", section_ids=[box.id], visits_total=50, visits_left=50,
                   starts_on=member_from, ends_on=member_from + timedelta(days=90), status="active")
    db.add(m)
    await db.flush()
    return box, slots, p, m


async def _att(db, p, box, *days):
    for d in days:
        db.add(Attendance(profile_id=p.id, section_id=box.id, date=d))
    await db.flush()


def d(offset: int) -> date:
    return MON + timedelta(days=offset)


async def test_attendance_increments(db):
    box, _, p, _ = await _world(db)
    await _att(db, p, box, d(0), d(2), d(4))
    st = await recalculate(db, p.id, today=d(5))
    assert st.current == 3 and st.best == 3


async def test_missed_class_resets_streak(db):
    """Заморозок нет (s9): первый же пропуск занятия своей секции обнуляет стрик."""
    box, _, p, _ = await _world(db)
    # Пн, Ср — были; Пт(d4) пропуск → сброс; Пн(d7) пришёл
    await _att(db, p, box, d(0), d(2), d(7))
    st = await recalculate(db, p.id, today=d(8))
    assert st.current == 1 and st.best == 2


async def test_today_is_not_a_miss_yet(db):
    box, _, p, _ = await _world(db)
    await _att(db, p, box, d(0))
    st = await recalculate(db, p.id, today=d(2))  # среда — занятие сегодня, отметки пока нет
    assert st.current == 1
    st = await recalculate(db, p.id, today=d(3))  # а в четверг среда уже пропущена → сброс
    assert st.current == 0 and st.best == 1


async def test_no_freezes_across_months(db):
    box, _, p, _ = await _world(db, member_from=date(2026, 9, 28))
    # Ср 30.09 пропущена — стрик сгорел, хоть месяц и сменился
    await _att(db, p, box, date(2026, 9, 28), date(2026, 10, 5))
    st = await recalculate(db, p.id, today=date(2026, 10, 6))
    assert st.current == 1 and st.best == 1


async def test_cancelled_class_is_not_a_miss(db):
    box, slots, p, _ = await _world(db)
    db.add(SlotCancellation(slot_id=slots[1].id, date=d(2)))
    await db.flush()
    await _att(db, p, box, d(0), d(4))
    st = await recalculate(db, p.id, today=d(5))
    assert st.current == 2


async def test_no_membership_no_penalty(db):
    box, _, p, _ = await _world(db, member_from=d(30))
    await _att(db, p, box, d(0))
    st = await recalculate(db, p.id, today=d(10))
    assert st.current == 1


async def test_weekly_streak(db):
    box, _, p, _ = await _world(db)
    # неделя 1: 2 тренировки, неделя 2: 2, неделя 3: 1 (норма не выполнена), неделя 4: сейчас 2
    await _att(db, p, box, d(0), d(2), d(7), d(9), d(14), d(21), d(23))
    st = await recalculate(db, p.id, today=d(24))
    assert st.week_current == 1 and st.week_best == 2
    # норма в текущей неделе ещё не выполнена — цепочка не рвётся досрочно
    box2, _, p2, _ = await _world_second(db)
    st2 = await recalculate(db, p2.id, today=d(14))
    assert st2.week_current == 2 and st2.week_best == 2


async def _world_second(db):
    box = await make_section(db, "Борьба")
    _, p = await make_user(db, "+77005550011")
    m = Membership(profile_id=p.id, name="t", section_ids=[box.id], visits_total=50, visits_left=50,
                   starts_on=MON, ends_on=MON + timedelta(days=90), status="active")
    db.add(m)
    await db.flush()
    await _att(db, p, box, d(0), d(2), d(7), d(9))
    return box, None, p, m


async def test_best_streak_survives_reset(db):
    box, _, p, _ = await _world(db)
    await _att(db, p, box, d(0), d(2), d(4), d(7), d(9), d(11), d(14))
    st = await recalculate(db, p.id, today=d(15))
    assert st.current == 7 and st.best == 7
    # длинный простой — стрик 0, рекорд остаётся
    st = await recalculate(db, p.id, today=d(60))
    assert st.current == 0 and st.best == 7


async def test_exhausted_membership_is_not_penalised(db):
    box, _, p, m = await _world(db)
    m.visits_total = m.visits_left = 2
    await db.flush()
    for day in (d(0), d(2)):  # оба посещения потрачены
        db.add(Attendance(profile_id=p.id, section_id=box.id, membership_id=m.id, date=day))
    await db.flush()
    st = await recalculate(db, p.id, today=d(20))  # дальше три недели занятий без отметок — но ходить было нечем
    assert st.current == 2
