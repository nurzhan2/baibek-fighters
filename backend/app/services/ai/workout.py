"""План тренировок по тренажёрам зала (s12). Модель ничему не доверяем: каждое упражнение сверяется со списком
тренажёров из админки, а зальные занятия берутся из реального расписания."""
from collections import Counter
from datetime import date, timedelta

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Attendance, Equipment
from app.services.ai.service import _num
from app.timeutil import local_today

WEEKDAYS = ["пн", "вт", "ср", "чт", "пт", "сб", "вс"]
MAX_EX_PER_DAY = 10
MAX_ALTERNATIVES = 3


async def load_equipment(session: AsyncSession) -> list[Equipment]:
    return list((await session.execute(select(Equipment).where(Equipment.active.is_(True), Equipment.quantity > 0)
                                       .order_by(Equipment.sort, Equipment.id))).scalars())


async def habit_weekdays(session: AsyncSession, profile_id: int) -> list[int]:
    """Дни недели, в которые клиент чаще всего ходил за последние 8 недель (0 = пн), по убыванию частоты."""
    since = local_today() - timedelta(days=56)
    dates = (await session.execute(select(Attendance.date).where(Attendance.profile_id == profile_id,
                                                                 Attendance.date >= since))).scalars().all()
    return [d for d, _ in Counter(x.weekday() for x in dates).most_common()]


def equipment_lines(eq: list[Equipment]) -> str:
    return "\n".join(f"id={e.id} | {e.name} | группа: {e.muscle_group or '—'} | шт.: {e.quantity}" for e in eq)


def alternatives_for(e: Equipment, eq: list[Equipment], model_ids: list[int] | None = None) -> list[dict]:
    """Замена, если тренажёр занят: сначала то, что предложила модель (если это реальные тренажёры),
    затем другие тренажёры на ту же группу мышц. Всегда только из списка зала."""
    by_id = {x.id: x for x in eq}
    ids: list[int] = [i for i in (model_ids or []) if i in by_id and i != e.id]
    if e.muscle_group:
        ids += [x.id for x in eq if x.id != e.id and x.id not in ids
                and x.muscle_group.strip().lower() == e.muscle_group.strip().lower()]
    return [{"equipment_id": i, "name": by_id[i].name} for i in ids[:MAX_ALTERNATIVES]]


def _int_or_none(v) -> int | None:
    try:
        return int(v)
    except (TypeError, ValueError):
        return None


def normalize_exercise(raw, eq_by_id: dict[int, Equipment], eq: list[Equipment]) -> dict | None:
    """Одно упражнение. None — отбросить: тренажёра нет в зале либо упражнение без тренажёра не помечено как
    «с собственным весом»."""
    if isinstance(raw, str):  # модель вернула строку — это допустимо только для упражнения без оборудования
        return None
    if not isinstance(raw, dict) or not str(raw.get("name", "")).strip():
        return None
    eid = _int_or_none(raw.get("equipment_id"))
    base = {"name": str(raw["name"]).strip()[:120], "sets": int(_num(raw.get("sets"), 1, 10, 3)),
            "reps": str(raw.get("reps") or "10-12").strip()[:20],
            "rest_sec": int(_num(raw.get("rest_sec"), 15, 300, 90)), "note": str(raw.get("note") or "")[:160]}
    if eid is None:
        if raw.get("bodyweight") is not True:
            return None
        return {**base, "equipment_id": None, "equipment_name": "", "alternatives": []}
    e = eq_by_id.get(eid)
    if e is None:
        return None
    model_alts = [_int_or_none(a.get("equipment_id") if isinstance(a, dict) else a) for a in raw.get("alternatives") or []]
    return {**base, "equipment_id": e.id, "equipment_name": e.name,
            "alternatives": alternatives_for(e, eq, [a for a in model_alts if a is not None])}


def normalize(raw: dict, start: date, schedule: dict[date, list[dict]], eq: list[Equipment], *, per_week: int | None,
              week: int = 1) -> dict:
    """7 дней. Зал (type=gym) — из расписания; остальные дни: самостоятельная тренировка на тренажёрах или отдых."""
    eq_by_id = {e.id: e for e in eq}
    model_days = [d for d in (raw.get("days") or []) if isinstance(d, dict)]
    by_date = {str(d.get("date")): d for d in model_days}
    days: list[dict] = []
    for i in range(7):
        day = start + timedelta(days=i)
        m = by_date.get(day.isoformat()) or (model_days[i] if i < len(model_days) else {})
        exercises = [x for x in (normalize_exercise(r, eq_by_id, eq) for r in (m.get("exercises") or []))
                     if x][:MAX_EX_PER_DAY]
        slots = schedule.get(day, [])
        if slots:
            first = slots[0]
            days.append({"date": day.isoformat(), "weekday": day.weekday(), "type": "gym",
                         "title": str(m.get("title") or first["section"])[:80], "time": first["time"],
                         "end": first["end"], "section": first["section"], "trainer": first["trainer"],
                         "duration_min": int(_num(m.get("duration_min"), 20, 180, 90)), "exercises": exercises[:4]})
        elif exercises and m.get("type") != "rest":
            days.append({"date": day.isoformat(), "weekday": day.weekday(), "type": "workout",
                         "title": str(m.get("title") or "Тренировка")[:80], "time": None, "end": None,
                         "section": None, "trainer": None,
                         "duration_min": int(_num(m.get("duration_min"), 15, 150, 60)), "exercises": exercises})
        else:
            days.append({"date": day.isoformat(), "weekday": day.weekday(), "type": "rest", "title": "Отдых",
                         "time": None, "end": None, "section": None, "trainer": None, "duration_min": 0,
                         "exercises": []})
    # частота: не больше пожелания клиента (занятия по расписанию не трогаем) и хотя бы один день отдыха
    workouts = [d for d in days if d["type"] == "workout"]
    busy = sum(1 for d in days if d["type"] == "gym")
    allowed = max((per_week or 7) - busy, 0)
    for d in workouts[allowed:][::-1]:
        _to_rest(d)
    if all(d["type"] != "rest" for d in days):
        last = [d for d in days if d["type"] == "workout"]
        if last:
            _to_rest(last[-1])
    return {"version": 2, "week": week, "summary": str(raw.get("summary") or "")[:600], "days": days,
            "tips": [str(t)[:240] for t in (raw.get("tips") or []) if t][:6]}


def _to_rest(d: dict) -> None:
    d.update(type="rest", title="Отдых", duration_min=0, exercises=[], time=None, end=None)


def count_exercises(content: dict) -> int:
    return sum(len(d.get("exercises") or []) for d in content.get("days") or [])


def upgrade_legacy(content: dict) -> dict:
    """Планы до s12 хранят упражнения строками, а дни называют «home» — отдаём их в формате v2."""
    if content.get("version") == 2 or "days" not in content:
        return content
    days = []
    for d in content.get("days") or []:
        exs = [x if isinstance(x, dict) else {"name": str(x), "equipment_id": None, "equipment_name": "", "sets": None,
                                              "reps": "", "rest_sec": None, "note": "", "alternatives": []}
               for x in d.get("exercises") or []]
        days.append({**d, "type": "workout" if d.get("type") == "home" else d.get("type"), "exercises": exs})
    return {**content, "days": days, "week": content.get("week", 1)}


def done_percent(content: dict, progress: dict) -> int:
    total = sum(len(d.get("exercises") or []) for d in content.get("days") or [])
    if not total:
        return 0
    done = 0
    for d in content.get("days") or []:
        n = len(d.get("exercises") or [])
        done += len({i for i in (progress.get(d.get("date")) or []) if isinstance(i, int) and 0 <= i < n})
    return round(done * 100 / total)


def validate_edit(exercises: list[dict], eq: list[Equipment]) -> list[dict]:
    """Правка тренера: те же правила, что и для ответа модели (только тренажёры зала или свой вес)."""
    eq_by_id = {e.id: e for e in eq}
    out = []
    for r in exercises:
        x = normalize_exercise({**r, "bodyweight": r.get("equipment_id") in (None, "", 0)}, eq_by_id, eq)
        if x:
            out.append(x)
    return out[:MAX_EX_PER_DAY]


PROMPT = """Составь план тренировок на 7 дней, начиная с {start}. Это неделя № {week}.

ВАЖНО — тренажёры. Используй ТОЛЬКО тренажёры и инвентарь из этого списка зала (ничего другого в зале нет):
{equipment}

Правила:
- В каждом упражнении укажи "equipment_id" — число из списка выше. Упражнения без оборудования (отжимания, планка, \
скакалка и т.п.) допустимы, только если "equipment_id": null и "bodyweight": true. Не выдумывай тренажёры, которых нет в списке.
- Занятия по расписанию зала уже стоят в расписании клиента (список ниже) — отметь эти дни "type":"gym" и не добавляй \
других зальных занятий. В эти дни упражнения необязательны (максимум 2-3 для разминки/ОФП).
- В остальные дни — "type":"workout" (самостоятельная тренировка на тренажёрах из списка) или "type":"rest". \
Не более 1 тяжёлой тренировки в день, минимум 1-2 дня отдыха, чередуй группы мышц.
- Желаемая частота: {per_week} тренировок в неделю в сумме с занятиями по расписанию. Предпочтительные дни \
(где клиент обычно бывает в зале): {habit}.
- Для каждого упражнения: "sets" (подходы, число), "reps" (строка: "10-12" или "30 сек"), "rest_sec" (отдых между \
подходами, секунды), "note" (короткий совет по технике), "alternatives" — список equipment_id из списка выше, на что \
заменить, если тренажёр занят (та же группа мышц).
- Учти цель, опыт и ограничения клиента; при травмах и болях исключай нагрузку на больную зону.
{progression}
Расписание зала клиента на эту неделю:
{schedule}

Верни ТОЛЬКО JSON:
{{"summary":"2-3 предложения","days":[{{"date":"YYYY-MM-DD","type":"gym|workout|rest","title":"коротко",\
"duration_min":число,"exercises":[{{"name":"...","equipment_id":число|null,"bodyweight":false,"sets":3,\
"reps":"10-12","rest_sec":90,"note":"...","alternatives":[число]}}]}}],"tips":["совет"]}}
Ровно 7 элементов в days, по порядку дат."""

PROGRESSION = """
ПРОГРЕССИЯ. Прошлая неделя выполнена на {pct} %. Прошлый план (упражнение: подходы × повторы; ✓ — выполнено):
{previous}
Правила: выполнено 80 % и больше — немного усложни (добавь 1-2 повтора или подход, либо вес/сложность; 1 изменение \
на упражнение); от 50 до 80 % — оставь нагрузку той же; меньше 50 % — упрости (меньше упражнений или подходов). \
В summary кратко объясни, что изменилось и почему.
"""


def previous_lines(content: dict, progress: dict) -> str:
    out = []
    for d in content.get("days") or []:
        done = set(progress.get(d.get("date")) or [])
        for i, e in enumerate(d.get("exercises") or []):
            out.append(f"- {d.get('date')} {e.get('name')}: {e.get('sets')} × {e.get('reps')}"
                       f"{' ✓' if i in done else ''}")
    return "\n".join(out) or "—"


def build_prompt(*, start: date, week: int, eq: list[Equipment], schedule_lines: str, per_week: int | None,
                 habits: list[int], progression: str = "") -> str:
    return PROMPT.format(start=start.isoformat(), week=week, equipment=equipment_lines(eq),
                         per_week=per_week or "3-4", habit=", ".join(WEEKDAYS[d] for d in habits[:4]) or "не определены",
                         schedule=schedule_lines or "зальных занятий нет", progression=progression)
