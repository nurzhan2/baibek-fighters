"""Аналитика для владельца (s11). Всё считается агрегирующими SQL-запросами в Postgres —
в память попадают только итоговые строки, поэтому страницы не тормозят на 100 000 посещений.

Таблицы отдаются в одном формате `Table`: шаблон рисует их одной макрой, а экспорт в Excel
берёт ту же самую таблицу — цифры на экране и в файле не могут разойтись."""
from collections import defaultdict
from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta, timezone
from typing import Any
from urllib.parse import urlencode

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession

from app.services.schedule import slots_for_range
from app.timeutil import combine_local, local_today

LOCAL = "'Asia/Almaty'"
PERIODS = {"today": "Сегодня", "week": "Неделя", "month": "Месяц", "custom": "Период"}
# доход ИИ-подписки: способы оплаты, которые заведёт s12 (App Store / Google Play). Пока таких платежей нет — 0.
AI_METHODS = ["apple_iap", "google_iap"]
# пороги «подозрительного» — подобраны на здравый смысл, см. DECISIONS
MANUAL_SHARE_FLAG = 30  # % ручных отметок у сотрудника
MANUAL_MIN_FLAG = 10  # и при этом не меньше стольких ручных отметок за период
DISCOUNT_FLAG = 30  # % скидки от цены тарифа, после которого продажа попадает в контроль
EARLY_MIN, LATE_MIN = 60, 30  # окно вокруг занятия, в котором отметка считается «по расписанию»
RENEW_GRACE_DAYS = 14  # продление засчитывается, если новый абонемент куплен не позже конца старого + 14 дней
MAX_CUSTOM_DAYS = 3 * 366
PAGE = 50


# ---------- фильтры ----------
@dataclass
class Filters:
    period: str
    start: date
    end: date
    today: date
    section_id: int | None = None
    trainer_id: int | None = None
    secs: list[int] | None = None  # итоговый набор секций (секция ∩ секции тренера); None — все

    @property
    def days(self) -> int:
        return (self.end - self.start).days + 1

    @property
    def prev_start(self) -> date:
        return self.start - timedelta(days=self.days)

    @property
    def prev_end(self) -> date:
        return self.start - timedelta(days=1)

    @property
    def label(self) -> str:
        if self.start == self.end:
            return self.start.strftime("%d.%m.%Y")
        return f"{self.start:%d.%m.%Y} — {self.end:%d.%m.%Y}"

    def params(self, **extra) -> dict:
        """Параметры SQL: границы периода датами (посещения) и моментами (платежи, журнал), набор секций."""
        return {"s": self.start, "e": self.end, "a": _midnight(self.start), "b": _midnight(self.end + timedelta(days=1)),
                "today": self.today, "all": self.secs is None, "secs": self.secs or [], **extra}

    def query(self, **over) -> str:
        q = {"period": self.period, "section_id": self.section_id or "", "trainer_id": self.trainer_id or ""}
        if self.period == "custom":
            q.update(start=self.start.isoformat(), end=self.end.isoformat())
        q.update(over)
        if q["period"] != "custom":
            q.pop("start", None)
            q.pop("end", None)
        return urlencode({k: v for k, v in q.items() if v not in ("", None)})


def _midnight(d: date) -> datetime:
    return combine_local(d, time(0, 0))


async def make_filters(session: AsyncSession, period: str = "month", start: date | None = None,
                       end: date | None = None, section_id: int | None = None,
                       trainer_id: int | None = None) -> Filters:
    today = local_today()
    period = period if period in PERIODS else "month"
    if period == "today":
        start, end = today, today
    elif period == "week":
        start, end = today - timedelta(days=6), today
    elif period == "month":
        start, end = today - timedelta(days=29), today
    else:
        end = min(end or today, today)
        start = start or end - timedelta(days=29)
        if start > end:
            start, end = end, start
        start = max(start, end - timedelta(days=MAX_CUSTOM_DAYS))
    f = Filters(period=period, start=start, end=end, today=today, section_id=section_id or None,
                trainer_id=trainer_id or None)
    f.secs = await scope_sections(session, f.section_id, f.trainer_id)
    return f


async def scope_sections(session: AsyncSession, section_id: int | None, trainer_id: int | None) -> list[int] | None:
    """Фильтр «по тренеру» = секции, которые он ведёт (привязка к секции или слот в расписании)."""
    if not section_id and not trainer_id:
        return None
    out = {section_id} if section_id else None
    if trainer_id:
        rows = await _all(session, """
            SELECT section_id FROM section_trainers WHERE trainer_id = :t
            UNION SELECT section_id FROM schedule_slots WHERE trainer_id = :t""", t=trainer_id)
        mine = {r[0] for r in rows}
        out = mine if out is None else out & mine
    return sorted(out)


# ---------- таблицы ----------
@dataclass
class Table:
    key: str
    title: str
    cols: list[tuple[str, str]]  # (заголовок, формат: text/int/money/pct/float/date/dt/phone)
    rows: list[list[Any]] = field(default_factory=list)
    links: list[str | None] | None = None  # ссылки по строкам
    link_col: int = 0  # в какой колонке ссылка
    total: int | None = None  # всего строк (для постраничных таблиц)
    note: str = ""


def pct(part: float, whole: float) -> float | None:
    return round(100 * part / whole, 1) if whole else None


def delta(cur: float, prev: float) -> float | None:
    """Изменение к прошлому периоду, %; None — сравнивать не с чем."""
    return round(100 * (cur - prev) / prev, 1) if prev else None


async def _all(session: AsyncSession, sql: str, **params) -> list:
    return list((await session.execute(text(sql), params)).all())


async def _one(session: AsyncSession, sql: str, **params):
    return (await session.execute(text(sql), params)).one()


def _scope(expr: str) -> str:
    """Условие «в выбранных секциях»; при пустом фильтре — всегда истина."""
    return f"(CAST(:all AS boolean) OR {expr})"


SC_PAY = _scope("p.section_ids && CAST(:secs AS integer[])")
SC_ATT = _scope("a.section_id = ANY(CAST(:secs AS integer[]))")
SC_MEM = _scope("m.section_ids && CAST(:secs AS integer[])")
SC_PROFILE = _scope("""(EXISTS (SELECT 1 FROM memberships m WHERE m.profile_id = pr.id AND m.section_ids && CAST(:secs AS integer[]))
    OR EXISTS (SELECT 1 FROM attendances a WHERE a.profile_id = pr.id AND a.section_id = ANY(CAST(:secs AS integer[]))))""")
# телефон заявки → формат users.phone (+7XXXXXXXXXX): клиент ищется по уникальному индексу, а не перебором
PHONE_T = "('+' || regexp_replace(regexp_replace(t.phone, '\\D', '', 'g'), '^8', '7'))"
ACTIVE_MEM = ("m.status <> 'closed' AND (m.ends_on IS NULL OR m.ends_on >= CAST(:today AS date)) "
              "AND (m.visits_left IS NULL OR m.visits_left > 0)")


async def names(session: AsyncSession, table: str) -> dict[int, str]:
    return {r[0]: r[1] for r in await _all(session, f"SELECT id, name FROM {table}")}


# ---------- деньги ----------
async def money(session: AsyncSession, f: Filters) -> dict:
    p = f.params()
    paid = f"p.status = 'paid' AND p.paid_at >= :a AND p.paid_at < :b AND {SC_PAY}"
    n, total = await _one(session, f"SELECT count(*), coalesce(sum(p.amount), 0) FROM payments p WHERE {paid}", **p)
    prev_p = {**p, "a": _midnight(f.prev_start), "b": _midnight(f.start)}
    pn, ptotal = await _one(session, f"SELECT count(*), coalesce(sum(p.amount), 0) FROM payments p WHERE {paid}", **prev_p)
    ai = (await _one(session, f"SELECT coalesce(sum(p.amount), 0) FROM payments p WHERE {paid} "
                              "AND p.method = ANY(CAST(:ai AS text[]))", **p, ai=AI_METHODS))[0]
    avg = round(total / n) if n else 0
    pavg = round(ptotal / pn) if pn else 0

    by_day = dict(await _all(session, f"""
        SELECT (p.paid_at AT TIME ZONE {LOCAL})::date, sum(p.amount) FROM payments p WHERE {paid} GROUP BY 1""", **p))
    days = [f.start + timedelta(days=i) for i in range(f.days)]

    snames = await names(session, "sections")
    # платёж за комбо делится между секциями поровну — сумма по секциям сходится с общей выручкой
    sec_rows = await _all(session, f"""
        SELECT u.sid, sum(p.amount::numeric / greatest(cardinality(p.section_ids), 1)), count(*)
        FROM payments p CROSS JOIN LATERAL unnest(p.section_ids) AS u(sid)
        WHERE {paid} GROUP BY 1 ORDER BY 2 DESC""", **p)
    no_sec = await _one(session, f"""SELECT count(*), coalesce(sum(p.amount), 0) FROM payments p
        WHERE {paid} AND cardinality(p.section_ids) = 0""", **p)
    t_sec = Table("money_sections", "Выручка по секциям", [("Секция", "text"), ("Продаж", "int"), ("Выручка", "money"), ("Доля", "pct")])
    for sid, v, cnt in sec_rows:
        t_sec.rows.append([snames.get(sid, "—"), cnt, int(round(v)), pct(float(v), total)])
    if no_sec[0]:
        t_sec.rows.append(["Без секции (ИИ, прочее)", no_sec[0], int(no_sec[1]), pct(no_sec[1], total)])

    def simple(key, title, head, rows):
        t = Table(key, title, [(head, "text"), ("Продаж", "int"), ("Выручка", "money"), ("Средний чек", "money"), ("Доля", "pct")])
        t.rows = [[name, cnt, int(v), round(v / cnt) if cnt else 0, pct(v, total)] for name, cnt, v in rows]
        return t

    t_plan = simple("money_plans", "По тарифам", "Тариф", await _all(session, f"""
        SELECT coalesce(pl.name, 'Без тарифа'), count(*), sum(p.amount) FROM payments p
        LEFT JOIN plans pl ON pl.id = p.plan_id WHERE {paid} GROUP BY 1 ORDER BY 3 DESC""", **p))
    from app.admin.common import METHOD_RU  # подписи способов оплаты — одни на всю админку
    t_meth = simple("money_methods", "По способам оплаты", "Способ", [
        (METHOD_RU.get(m, m), c, v) for m, c, v in await _all(session, f"""
        SELECT p.method, count(*), sum(p.amount) FROM payments p WHERE {paid} GROUP BY 1 ORDER BY 3 DESC""", **p)])
    t_staff = simple("money_staff", "По сотрудникам", "Сотрудник", await _all(session, f"""
        SELECT coalesce(s.name, 'Онлайн (приложение)'), count(*), sum(p.amount) FROM payments p
        LEFT JOIN staff s ON s.id = p.staff_id WHERE {paid} GROUP BY 1 ORDER BY 3 DESC""", **p))
    t_days = Table("money_days", "Выручка по дням", [("День", "date"), ("Выручка", "money")],
                   rows=[[d, int(by_day.get(d, 0))] for d in days])
    ai_econ, t_ai = await ai_economy(session, f, int(ai))
    # s18: промокоды и подарки — сколько продано по коду, выручка и сколько отдали скидкой
    t_promo = Table("money_promos", "Промокоды", [("Код", "text"), ("Продаж", "int"), ("Выручка", "money"),
                                                 ("Скидка", "money"), ("Новых клиентов", "int")],
                    note="«Новых клиентов» — для кого покупка по коду стала первой оплатой.")
    for code, cnt, v, disc, first in await _all(session, f"""
        SELECT pc.code, count(*), sum(p.amount), sum(p.discount),
               count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM payments q WHERE q.user_id = p.user_id
                   AND q.status = 'paid' AND q.paid_at < p.paid_at AND q.method <> ALL(CAST(:ai AS text[]))))
        FROM payments p JOIN promo_codes pc ON pc.id = p.promo_id WHERE {paid} GROUP BY 1 ORDER BY 3 DESC""",
                                               **p, ai=AI_METHODS):
        t_promo.rows.append([code, cnt, int(v or 0), int(disc or 0), first])
    gifts_n, gifts_sum = await _one(session, f"SELECT count(*), coalesce(sum(p.amount), 0) FROM payments p "
                                             f"WHERE {paid} AND p.gift_id IS NOT NULL", **p)
    promo_disc = sum(r[3] for r in t_promo.rows)
    return {
        "promo": {"count": sum(r[1] for r in t_promo.rows), "discount": promo_disc, "gifts": gifts_n,
                  "gifts_sum": int(gifts_sum)},
        "total": int(total), "count": n, "avg": avg, "ai": int(ai), "ai_econ": ai_econ,
        "prev_total": int(ptotal), "prev_count": pn, "prev_avg": pavg,
        "d_total": delta(total, ptotal), "d_count": delta(n, pn), "d_avg": delta(avg, pavg),
        "chart_days": {"labels": [d.strftime("%d.%m") for d in days], "values": [int(by_day.get(d, 0)) for d in days]},
        "chart_sections": {"labels": [r[0] for r in t_sec.rows], "values": [r[2] for r in t_sec.rows]},
        "chart_methods": {"labels": [r[0] for r in t_meth.rows], "values": [r[2] for r in t_meth.rows]},
        "tables": [t_sec, t_plan, t_meth, t_staff, t_days, t_ai, t_promo],
    }


AI_KIND_RU = {"food": "Фото еды", "workout": "План тренировок", "next": "Следующая неделя", "nutrition": "План питания",
              "chat": "Чат-тренер"}


async def ai_economy(session: AsyncSession, f: Filters, revenue: int) -> tuple[dict, Table]:
    """Доход подписки ИИ против расхода на провайдера за период (s12). Расход — из журнала `ai_cost_log`
    (токены × цена модели, в тенге по курсу из настроек); из дохода вычитаем комиссию сторов."""
    from app.services import app_settings
    rate = float(await app_settings.get(session, "ai_usd_kzt") or 0)
    fee = float(await app_settings.get(session, "ai_store_fee_percent") or 0)
    p = {"a": _midnight(f.start), "b": _midnight(f.end + timedelta(days=1))}
    rows = await _all(session, """
        SELECT kind, count(*), count(*) FILTER (WHERE NOT ok), coalesce(sum(prompt_tokens + completion_tokens), 0),
               coalesce(sum(cost_micro_usd), 0), count(*) FILTER (WHERE free), coalesce(sum(cost_micro_usd) FILTER (WHERE free), 0)
        FROM ai_cost_log WHERE created_at >= :a AND created_at < :b GROUP BY 1""", **p)

    def kzt(micro):
        return int(round(float(micro) / 1_000_000 * rate))
    t = Table("ai_costs", "ИИ: расход по видам запросов", [
        ("Вид", "text"), ("Запросов", "int"), ("Сбоев", "int"), ("Токенов", "int"), ("Расход", "money"), ("На запрос", "money")])
    order = list(AI_KIND_RU)
    for kind, cnt, bad, tokens, micro, _, _ in sorted(rows, key=lambda r: order.index(r[0]) if r[0] in order else 99):
        t.rows.append([AI_KIND_RU.get(kind, kind), cnt, bad, int(tokens), kzt(micro), kzt(micro) // cnt if cnt else 0])
    micro_total = sum(float(r[4]) for r in rows)
    calls = sum(r[1] for r in rows)
    free_calls, free_micro = sum(r[5] for r in rows), sum(float(r[6]) for r in rows)
    cost_kzt = kzt(micro_total)
    net = int(round(revenue * (1 - fee / 100)))
    now = datetime.now(timezone.utc)
    active, new = await _one(session, """
        SELECT count(*) FILTER (WHERE status IN ('active', 'grace', 'canceled') AND expires_at > :now),
               count(*) FILTER (WHERE started_at >= :a AND started_at < :b)
        FROM ai_subscriptions""", **p, now=now)
    t.note = f"Курс {rate:g} ₸/$; сбои провайдера стоят 0. Пробные анализы без подписки — {free_calls} шт., {kzt(free_micro)} ₸."
    return ({"revenue": revenue, "net": net, "fee": fee, "cost": cost_kzt, "margin": net - cost_kzt, "calls": calls,
             "free_calls": free_calls, "free_cost": kzt(free_micro), "active": active, "new": new,
             "cost_per_call": cost_kzt // calls if calls else 0}, t)


# ---------- клиенты ----------
async def client_kpis(session: AsyncSession, f: Filters, away_days: int = 30) -> dict:
    p = f.params(n=away_days)
    total, kids = await _one(session, f"""SELECT count(*), count(*) FILTER (WHERE pr.is_child) FROM profiles pr
        WHERE pr.deleted_at IS NULL AND {SC_PROFILE}""", **p)
    active, active_kids = await _one(session, f"""
        SELECT count(DISTINCT m.profile_id), count(DISTINCT m.profile_id) FILTER (WHERE pr.is_child)
        FROM memberships m JOIN profiles pr ON pr.id = m.profile_id
        WHERE pr.deleted_at IS NULL AND {ACTIVE_MEM} AND {SC_MEM}""", **p)
    new, new_prev = await _one(session, f"""
        SELECT count(*) FILTER (WHERE pr.created_at >= :a AND pr.created_at < :b),
               count(*) FILTER (WHERE pr.created_at >= :pa AND pr.created_at < :a)
        FROM profiles pr WHERE pr.deleted_at IS NULL AND pr.created_at >= :pa AND {SC_PROFILE}""",
                                **p, pa=_midnight(f.prev_start))
    # «ушёл» в этом периоде: с последнего визита прошло N дней, и этот рубеж пришёлся на период
    churn = (await _one(session, f"""
        WITH lv AS (SELECT a.profile_id, max(a.date) AS d FROM attendances a WHERE {SC_ATT} GROUP BY 1)
        SELECT count(*) FROM lv JOIN profiles pr ON pr.id = lv.profile_id
        WHERE pr.deleted_at IS NULL AND lv.d + CAST(:n AS integer) BETWEEN :s AND least(CAST(:e AS date), CAST(:today AS date))""",
                         **p))[0]
    ended, renewed = await _one(session, f"""
        SELECT count(DISTINCT m.profile_id),
               count(DISTINCT m.profile_id) FILTER (WHERE EXISTS (
                   SELECT 1 FROM memberships m2 WHERE m2.profile_id = m.profile_id AND m2.id <> m.id
                   AND m2.created_at > m.created_at
                   AND (m2.created_at AT TIME ZONE {LOCAL})::date <= m.ends_on + {RENEW_GRACE_DAYS}))
        FROM memberships m JOIN profiles pr ON pr.id = m.profile_id
        WHERE pr.deleted_at IS NULL AND m.ends_on BETWEEN :s AND :e AND {SC_MEM}""", **p)
    payers, paid_sum = await _one(session, f"""SELECT count(DISTINCT p.profile_id), coalesce(sum(p.amount), 0)
        FROM payments p WHERE p.status = 'paid' AND p.amount > 0 AND p.profile_id IS NOT NULL AND {SC_PAY}""", **p)
    return {"total": total, "kids": kids, "adults": total - kids, "active": active, "active_kids": active_kids,
            "active_adults": active - active_kids, "new": new, "new_prev": new_prev, "d_new": delta(new, new_prev),
            "churn": churn, "away_days": away_days, "ended": ended, "renewed": renewed,
            "renew_pct": pct(renewed, ended), "ltv": round(paid_sum / payers) if payers else 0, "payers": payers}


CLIENT_SORTS = {
    "name": "pr.name, pr.id", "new": "pr.created_at DESC, pr.id DESC", "last": "lv.d DESC NULLS LAST, pr.id",
    "away": "lv.d ASC NULLS FIRST, pr.id", "ltv": "coalesce(pd.ltv, 0) DESC, pr.id", "visits": "coalesce(lv.n, 0) DESC, pr.id",
}
CLIENT_STATES = {"": "Все", "active": "Абонемент активен", "none": "Без абонемента", "away": "Не ходит N дней",
                 "new": "Новые за период"}


async def clients_table(session: AsyncSession, f: Filters, *, q: str = "", kind: str = "", state: str = "",
                        sort: str = "name", away_days: int = 30, page: int = 1, limit: int | None = PAGE) -> Table:
    p = f.params(n=away_days, q=f"%{q.strip()}%", qd=f"%{''.join(ch for ch in q if ch.isdigit())}%")
    where = ["pr.deleted_at IS NULL", SC_PROFILE]
    if q.strip():
        where.append("(pr.name ILIKE :q" + (" OR u.phone LIKE :qd)" if any(ch.isdigit() for ch in q) else ")"))
    if kind == "kids":
        where.append("pr.is_child")
    elif kind == "adults":
        where.append("NOT pr.is_child")
    if state == "active":
        where.append("am.name IS NOT NULL")
    elif state == "none":
        where.append("am.name IS NULL")
    elif state == "away":
        where.append("(lv.d IS NULL OR lv.d <= CAST(:today AS date) - CAST(:n AS integer))")
    elif state == "new":
        where.append("pr.created_at >= :a AND pr.created_at < :b")
    order = CLIENT_SORTS.get(sort, CLIENT_SORTS["name"])
    base = f"""
        FROM profiles pr JOIN users u ON u.id = pr.user_id
        LEFT JOIN (SELECT a.profile_id, max(a.date) AS d,
                          count(*) FILTER (WHERE a.date BETWEEN :s AND :e) AS n
                   FROM attendances a GROUP BY 1) lv ON lv.profile_id = pr.id
        LEFT JOIN (SELECT profile_id, sum(amount) AS ltv FROM payments WHERE status = 'paid' GROUP BY 1) pd
               ON pd.profile_id = pr.id
        LEFT JOIN LATERAL (SELECT m.name, m.ends_on, m.visits_left FROM memberships m
                           WHERE m.profile_id = pr.id AND {ACTIVE_MEM}
                           ORDER BY m.ends_on NULLS LAST LIMIT 1) am ON true
        WHERE {' AND '.join(where)}"""
    total = (await _one(session, f"SELECT count(*) {base}", **p))[0]
    lim = f"LIMIT {int(limit)} OFFSET {int(limit) * (max(page, 1) - 1)}" if limit else ""
    rows = await _all(session, f"""SELECT pr.id, pr.name, u.phone, pr.is_child, pr.created_at, am.name, am.ends_on,
        am.visits_left, lv.d, coalesce(lv.n, 0), coalesce(pd.ltv, 0) {base} ORDER BY {order} {lim}""", **p)
    t = Table("clients", "Клиенты", [("Клиент", "text"), ("Телефон", "phone"), ("Тип", "text"), ("С нами с", "date"),
                                     ("Абонемент", "text"), ("До", "date"), ("Осталось", "text"),
                                     ("Последний визит", "date"), ("Визитов за период", "int"), ("Оплатил всего", "money")],
              total=total)
    for pid, name, phone, child, created, mname, ends, left, last, n, ltv in rows:
        t.rows.append([name or "(без имени)", phone, "ребёнок" if child else "взрослый", created, mname or "—", ends,
                       "∞" if mname and left is None else (left if left is not None else "—"), last, n, int(ltv)])
    t.links = [f"/admin/clients/{r[0]}" for r in rows]
    return t


# ---------- посещаемость ----------
async def attendance(session: AsyncSession, f: Filters) -> dict:
    p = f.params()
    rng = f"a.date BETWEEN :s AND :e AND {SC_ATT}"
    total, uniq = await _one(session, f"SELECT count(*), count(DISTINCT a.profile_id) FROM attendances a WHERE {rng}", **p)
    ptotal = (await _one(session, f"SELECT count(*) FROM attendances a WHERE a.date BETWEEN :ps AND :pe AND {SC_ATT}",
                         **p, ps=f.prev_start, pe=f.prev_end))[0]
    heat = [[0] * 24 for _ in range(7)]
    for wd, hr, c in await _all(session, f"""
            SELECT extract(isodow FROM a.checked_at AT TIME ZONE {LOCAL})::int - 1,
                   extract(hour FROM a.checked_at AT TIME ZONE {LOCAL})::int, count(*)
            FROM attendances a WHERE {rng} GROUP BY 1, 2""", **p):
        heat[wd][hr] = c
    busy = [h for h in range(24) if any(heat[d][h] for d in range(7))]
    hours = list(range(min(busy + [7]), max(busy + [21]) + 1))
    by_day = dict(await _all(session, f"SELECT a.date, count(*) FROM attendances a WHERE {rng} GROUP BY 1", **p))
    days = [f.start + timedelta(days=i) for i in range(f.days)]

    # месяц к месяцу — 12 месяцев, заканчивая месяцем конца периода
    m_end = f.end.replace(day=1)
    m_start = (m_end - timedelta(days=330)).replace(day=1)
    months = await _all(session, f"""
        SELECT date_trunc('month', a.date)::date, count(*), count(DISTINCT a.profile_id) FROM attendances a
        WHERE a.date >= :ms AND a.date <= :e AND {SC_ATT} GROUP BY 1 ORDER BY 1""", **p, ms=m_start)
    t_month = Table("att_months", "Месяц к месяцу", [("Месяц", "text"), ("Посещений", "int"), ("Клиентов", "int"),
                                                       ("К прошлому месяцу", "pct")])
    prev_v = None
    for m, c, u in months:
        t_month.rows.append([f"{m:%m.%Y}", c, u, delta(c, prev_v) if prev_v else None])
        prev_v = c

    load = await group_load(session, f)
    return {"total": total, "uniq": uniq, "prev_total": ptotal, "d_total": delta(total, ptotal),
            "per_day": round(total / f.days, 1), "heat": heat, "hours": hours,
            "heat_max": max((max(r) for r in heat), default=0) or 1,
            "chart_days": {"labels": [d.strftime("%d.%m") for d in days], "values": [by_day.get(d, 0) for d in days]},
            "chart_months": {"labels": [r[0] for r in t_month.rows], "values": [r[1] for r in t_month.rows]},
            "load_avg": load["avg_pct"], "tables": [load["table"], load["sections"], t_month]}


async def occurrences(session: AsyncSession, f: Filters) -> list[tuple]:
    """Прошедшие (включая сегодня) не отменённые занятия периода: (слот или вид с изменением, дата)."""
    end = min(f.end, f.today)
    if end < f.start:
        return []
    return [(s, d) for s, d, cancelled in await slots_for_range(session, f.start, end, section_ids=f.secs)
            if not cancelled]


async def group_load(session: AsyncSession, f: Filters) -> dict:
    """Загрузка = отметки на занятии / (число занятий × вместимость). Отметки привязаны к слоту при входе."""
    occ = await occurrences(session, f)
    held: dict[int, int] = defaultdict(int)
    info: dict[int, Any] = {}
    for s, _ in occ:
        held[s.id] += 1
        info.setdefault(s.id, s)
    p = f.params()
    visits = dict(await _all(session, f"""SELECT a.slot_id, count(*) FROM attendances a
        WHERE a.slot_id IS NOT NULL AND a.date BETWEEN :s AND :e AND {SC_ATT} GROUP BY 1""", **p))
    t = Table("att_load", "Загрузка групп", [("Секция", "text"), ("День", "text"), ("Время", "text"), ("Тренер", "text"),
                                             ("Занятий", "int"), ("Посещений", "int"), ("В среднем", "float"),
                                             ("Вместимость", "int"), ("Загрузка", "pct")])
    by_sec: dict[str, list[int]] = defaultdict(lambda: [0, 0, 0])
    from app.admin.common import WEEKDAYS
    for sid, s in sorted(info.items(), key=lambda kv: (kv[1].section.sort, kv[1].section_id, kv[1].weekday, kv[1].start_time)):
        cap = s.capacity or s.section.capacity or 1
        v = visits.get(sid, 0)
        t.rows.append([s.section.name, WEEKDAYS[s.weekday], f"{s.start_time:%H:%M}–{s.end_time:%H:%M}",
                       s.trainer.name if s.trainer else "—", held[sid], v, round(v / held[sid], 1),
                       cap, min(pct(v, held[sid] * cap) or 0, 999)])
        agg = by_sec[s.section.name]
        agg[0] += held[sid]
        agg[1] += v
        agg[2] += held[sid] * cap
    t_sec = Table("att_load_sections", "Загрузка по секциям", [("Секция", "text"), ("Занятий", "int"), ("Посещений", "int"),
                                                                ("В среднем", "float"), ("Загрузка", "pct")])
    for name, (h, v, c) in by_sec.items():
        t_sec.rows.append([name, h, v, round(v / h, 1) if h else 0, pct(v, c)])
    all_v = sum(r[2] for r in t_sec.rows)
    all_c = sum(c for _, _, c in by_sec.values())
    return {"table": t, "sections": t_sec, "avg_pct": pct(all_v, all_c)}


# ---------- тренеры ----------
ATT_TRAINER = f"""SELECT a.profile_id, a.date, coalesce(sc.trainer_id, sl.trainer_id) AS tid
    FROM attendances a JOIN schedule_slots sl ON sl.id = a.slot_id
    LEFT JOIN slot_cancellations sc ON sc.slot_id = a.slot_id AND sc.date = a.date AND sc.kind = 'change'
    WHERE a.date BETWEEN :rs AND :e AND {SC_ATT}"""


async def trainers(session: AsyncSession, f: Filters) -> dict:
    # удержание считаем к базе не короче 4 недель, иначе на периоде «сегодня» оно бессмысленно
    base_days = max(f.days, 28)
    rs = f.start - timedelta(days=base_days)
    p = f.params(rs=rs)
    stats = {r[0]: r[1:] for r in await _all(session, f"""
        WITH att AS ({ATT_TRAINER})
        SELECT tid, count(*) FILTER (WHERE date >= :s), count(DISTINCT profile_id) FILTER (WHERE date >= :s),
               count(DISTINCT profile_id) FILTER (WHERE date < :s)
        FROM att WHERE tid IS NOT NULL GROUP BY tid""", **p)}
    kept = dict(await _all(session, f"""
        WITH att AS ({ATT_TRAINER}),
             base AS (SELECT DISTINCT tid, profile_id FROM att WHERE date < :s AND tid IS NOT NULL)
        SELECT b.tid, count(*) FROM base b
        WHERE EXISTS (SELECT 1 FROM att x WHERE x.tid = b.tid AND x.profile_id = b.profile_id AND x.date >= :s)
        GROUP BY b.tid""", **p))
    ratings = {r[0]: (float(r[1]), r[2]) for r in await _all(session, f"""
        SELECT r.trainer_id, avg(r.stars), count(*) FROM class_ratings r
        WHERE r.trainer_id IS NOT NULL AND r.created_at >= :a AND r.created_at < :b
          AND {_scope('r.section_id = ANY(CAST(:secs AS integer[]))')} GROUP BY 1""", **p)}
    held: dict[int, int] = defaultdict(int)
    cap: dict[int, int] = defaultdict(int)
    for s, _ in await occurrences(session, f):
        if s.trainer_id:
            held[s.trainer_id] += 1
            cap[s.trainer_id] += s.capacity or s.section.capacity or 1
    tq = "SELECT id, name FROM trainers WHERE active OR id = ANY(CAST(:ids AS integer[])) ORDER BY sort, id"
    rows = await _all(session, tq, ids=list(set(stats) | set(held)))
    if f.trainer_id:
        rows = [r for r in rows if r[0] == f.trainer_id]
    t = Table("trainers", "Тренеры", [("Тренер", "text"), ("Занятий", "int"), ("Посещений", "int"),
                                      ("В среднем на занятии", "float"), ("Загрузка", "pct"), ("Клиентов", "int"),
                                      ("Удержание", "pct"), ("Оценка", "float"), ("Оценок", "int")],
              note=f"Удержание — доля клиентов, ходивших к тренеру за {base_days} дн. до периода, которые пришли и в периоде.")
    chart = {"labels": [], "values": []}
    for tid, name in rows:
        v, clients, base = stats.get(tid, (0, 0, 0))
        r = ratings.get(tid)
        t.rows.append([name, held.get(tid, 0), v, round(v / held[tid], 1) if held.get(tid) else 0,
                       pct(v, cap.get(tid, 0)), clients, pct(kept.get(tid, 0), base),
                       round(r[0], 2) if r else None, r[1] if r else 0])
        chart["labels"].append(name)
        chart["values"].append(v)
    # s18: оценки целиком — видит только владелец (тренер в журнале видит лишь свой средний балл)
    tr = Table("trainer_ratings", "Оценки тренировок", [("Когда", "dt"), ("Тренер", "text"), ("Секция", "text"),
                                                        ("Клиент", "text"), ("Оценка", "int"), ("Комментарий", "text")],
               note="Клиент ставит 1–5 звёзд через час после отметки. Тренеру имена и комментарии не показываются.")
    rq = f"""SELECT r.created_at, coalesce(t.name, '—'), s.name, pr.name, r.stars, r.comment, pr.id
        FROM class_ratings r LEFT JOIN trainers t ON t.id = r.trainer_id JOIN sections s ON s.id = r.section_id
        JOIN profiles pr ON pr.id = r.profile_id
        WHERE r.created_at >= :a AND r.created_at < :b AND {_scope('r.section_id = ANY(CAST(:secs AS integer[]))')}"""
    if f.trainer_id:
        rq += " AND r.trainer_id = :tid"
    rows_r = await _all(session, rq + " ORDER BY r.created_at DESC LIMIT 500", **p, **({"tid": f.trainer_id} if f.trainer_id else {}))
    tr.rows = [[r[0], r[1], r[2], r[3] or "—", r[4], r[5]] for r in rows_r]
    tr.links = [f"/admin/clients/{r[6]}" for r in rows_r]
    tr.link_col = 3
    return {"tables": [t, tr], "chart": chart}


# ---------- воронка ----------
async def funnel(session: AsyncSession, f: Filters) -> dict:
    p = f.params()
    tr_scope = _scope("t.section_id = ANY(CAST(:secs AS integer[]))")
    # заявка на пробное → клиент (по user_id или тому же номеру) → первая оплата после заявки → продление
    trial = await _one(session, f"""
        WITH tr AS MATERIALIZED (
            SELECT t.id, t.created_at, coalesce(t.user_id, (SELECT u.id FROM users u WHERE u.phone = {PHONE_T})) AS uid
            FROM trial_requests t WHERE t.created_at >= :a AND t.created_at < :b AND {tr_scope}),
        pc AS (SELECT tr.id, count(p.id) AS n FROM tr LEFT JOIN payments p
               ON p.user_id = tr.uid AND p.status = 'paid' AND p.paid_at >= tr.created_at GROUP BY tr.id)
        SELECT count(*), count(*) FILTER (WHERE n >= 1), count(*) FILTER (WHERE n >= 2) FROM pc""", **p)
    reg = await _one(session, f"""
        WITH nu AS (SELECT u.id FROM users u WHERE u.deleted_at IS NULL AND u.created_at >= :a AND u.created_at < :b),
        pc AS (SELECT nu.id, count(p.id) AS n FROM nu LEFT JOIN payments p
               ON p.user_id = nu.id AND p.status = 'paid' AND {SC_PAY} GROUP BY nu.id)
        SELECT count(*), count(*) FILTER (WHERE n >= 1), count(*) FILTER (WHERE n >= 2) FROM pc""", **p)

    def stages(row, first):
        return [{"name": first, "v": row[0], "pct": 100 if row[0] else None},
                {"name": "Первая покупка", "v": row[1], "pct": pct(row[1], row[0])},
                {"name": "Продление", "v": row[2], "pct": pct(row[2], row[0])}]

    ref_n, ref_ok, ref_bonus = await _one(session, """SELECT count(*), count(*) FILTER (WHERE status = 'rewarded'),
        coalesce(sum(bonus_visits) FILTER (WHERE status = 'rewarded'), 0) FROM referrals
        WHERE created_at >= :a AND created_at < :b""", **p)
    ref_paid = (await _one(session, """SELECT coalesce(sum(p.amount), 0) FROM referrals r JOIN payments p
        ON p.user_id = r.referred_user_id AND p.status = 'paid'
        WHERE r.created_at >= :a AND r.created_at < :b""", **p))[0]
    top = await _all(session, """
        SELECT r.referrer_user_id, coalesce(min(pr.name), ''), u.phone, count(*), count(*) FILTER (WHERE r.status = 'rewarded')
        FROM referrals r JOIN users u ON u.id = r.referrer_user_id
        LEFT JOIN profiles pr ON pr.user_id = u.id AND NOT pr.is_child
        WHERE r.created_at >= :a AND r.created_at < :b
        GROUP BY r.referrer_user_id, u.phone ORDER BY 4 DESC, 5 DESC LIMIT 50""", **p)
    t_ref = Table("referrers", "Кто приводит друзей", [("Клиент", "text"), ("Телефон", "phone"), ("Пригласил", "int"),
                                                       ("Купили", "int")],
                  rows=[[r[1] or "(без имени)", r[2], r[3], r[4]] for r in top])
    t_f = Table("funnel", "Воронка", [("Путь", "text"), ("Этап", "text"), ("Клиентов", "int"), ("Конверсия", "pct")])
    trial_st, reg_st = stages(trial, "Заявка на пробное"), stages(reg, "Регистрация в приложении")
    for title, st in (("Пробное", trial_st), ("Приложение", reg_st)):
        for s in st:
            t_f.rows.append([title, s["name"], s["v"], s["pct"]])
    return {"trial": trial_st, "reg": reg_st, "ref": {"n": ref_n, "ok": ref_ok, "bonus": ref_bonus, "paid": int(ref_paid),
                                                       "pct": pct(ref_ok, ref_n)},
            "tables": [t_f, t_ref]}


# ---------- контроль ----------
async def audit_table(session: AsyncSession, f: Filters, *, staff_id: int | None = None, action: str = "",
                      source: str = "", q: str = "", page: int = 1, limit: int | None = PAGE) -> Table:
    p = f.params(st=staff_id, act=action, src=source, q=f"%{q.strip()}%")
    where = ["l.created_at >= :a AND l.created_at < :b"]
    if staff_id:
        where.append("l.staff_id = :st")
    if action:
        where.append("l.action = :act")
    if source:
        where.append("l.source = :src")
    if q.strip():
        where.append("(l.details ILIKE :q OR l.target ILIKE :q OR tp.name ILIKE :q)")
    # «profile:12» → имя клиента: журнал читает человек, а не программист
    base = f"""FROM audit_log l LEFT JOIN staff s ON s.id = l.staff_id
        LEFT JOIN profiles tp ON tp.id = CASE WHEN l.target ~ '^profile:[0-9]{{1,9}}$' THEN substr(l.target, 9)::int END
        WHERE {' AND '.join(where)}"""
    total = (await _one(session, f"SELECT count(*) {base}", **p))[0]
    lim = f"LIMIT {int(limit)} OFFSET {int(limit) * (max(page, 1) - 1)}" if limit else ""
    rows = await _all(session, f"""SELECT l.created_at, coalesce(s.name, '—'), l.source, l.action, l.target, l.details,
        tp.name {base} ORDER BY l.id DESC {lim}""", **p)
    t = Table("audit", "Журнал действий", [("Когда", "dt"), ("Кто", "text"), ("Где", "text"), ("Действие", "text"),
                                           ("Объект", "text"), ("Детали", "text")], total=total)
    t.rows = [[r[0], r[1], "приложение" if r[2] == "staff_app" else "админка", ACTION_RU.get(r[3], r[3]),
               (r[6] or "(без имени)") if _target_link(r[4]) else r[4], r[5]] for r in rows]
    t.link_col = 4
    t.links = [_target_link(r[4]) for r in rows]
    return t


def _target_link(target: str) -> str | None:
    """«profile:12» в журнале → ссылка на карточку клиента."""
    kind, _, ident = (target or "").partition(":")
    return f"/admin/clients/{ident}" if kind == "profile" and ident.isdigit() else None


ACTION_RU = {
    "login": "вход", "logout": "выход", "checkin": "отметка по QR", "checkin_manual": "ручная отметка",
    "checkin_denied": "отказ при отметке", "attendance_delete": "отмена отметки", "sale": "продажа",
    "grant_visits": "начисление посещений", "membership_extend": "продление срока", "client_create": "новый клиент",
    "client_edit": "правка клиента", "child_add": "добавлен ребёнок", "note_add": "заметка", "trial_status": "статус заявки",
    "call_mark": "обзвон", "section_save": "секция", "slot_save": "слот расписания", "slot_delete": "удаление слота",
    "slot_cancel": "отмена занятия", "slot_restore": "возврат занятия", "slot_change": "изменение занятия",
    "slot_change_reset": "сброс изменения", "plan_save": "тариф", "trainer_save": "тренер", "brand_save": "бренд",
    "photo_slot": "фото", "photo_slot_reset": "сброс фото", "texts_save": "тексты", "achievements_save": "ачивки",
    "templates_save": "шаблоны", "equipment_save": "тренажёр", "equipment_delete": "удаление тренажёра",
    "room_save": "зал", "news_save": "новость", "news_delete": "удаление новости", "broadcast": "рассылка",
    "settings_save": "настройки", "staff_save": "сотрудник", "tg_link": "привязка Telegram",
    "tg_link_create": "ссылка Telegram", "tg_unlink": "отключение Telegram", "tg_prefs": "уведомления Telegram",
    "tg_settings": "время отчёта Telegram", "export": "выгрузка в Excel",
}


async def suspicious(session: AsyncSession, f: Filters) -> dict:
    p = f.params(early=EARLY_MIN, late=LATE_MIN)
    snames = await names(session, "staff")
    # 1) отметка вне расписания: в этот день и время у секции не было занятия (с учётом разовых изменений)
    off_where = f"""a.date BETWEEN :s AND :e AND {SC_ATT}
        AND NOT EXISTS (SELECT 1 FROM schedule_slots sl
            LEFT JOIN slot_cancellations sc ON sc.slot_id = sl.id AND sc.date = a.date AND sc.kind = 'change'
            WHERE sl.section_id = a.section_id AND sl.weekday = extract(isodow FROM a.date)::int - 1
              AND sl.valid_from <= a.date AND (sl.valid_to IS NULL OR sl.valid_to >= a.date)
              AND (a.checked_at AT TIME ZONE {LOCAL})::time
                  BETWEEN coalesce(sc.start_time, sl.start_time) - make_interval(mins => CAST(:early AS integer))
                      AND coalesce(sc.end_time, sl.end_time) + make_interval(mins => CAST(:late AS integer)))"""
    off_n = (await _one(session, f"SELECT count(*) FROM attendances a WHERE {off_where}", **p))[0]
    off = await _all(session, f"""SELECT a.profile_id, a.checked_at, pr.name, sec.name, a.method, a.staff_id
        FROM attendances a JOIN profiles pr ON pr.id = a.profile_id JOIN sections sec ON sec.id = a.section_id
        WHERE {off_where} ORDER BY a.checked_at DESC LIMIT 300""", **p)
    t_off = Table("susp_offschedule", "Отметки вне расписания", [("Клиент", "text"), ("Когда", "dt"), ("Секция", "text"),
                                                                 ("Как", "text"), ("Кто отметил", "text")], total=off_n,
                  note=f"Нет занятия секции в это время (окно: за {EARLY_MIN} мин до начала и {LATE_MIN} мин после конца).")
    t_off.rows = [[r[2] or "—", r[1], r[3], "вручную" if r[4] == "manual" else "QR", snames.get(r[5], "сам (QR)")] for r in off]
    t_off.links = [f"/admin/clients/{r[0]}" for r in off]

    # 2) много ручных отметок у сотрудника
    man = await _all(session, f"""SELECT a.staff_id, count(*), count(*) FILTER (WHERE a.method = 'manual')
        FROM attendances a WHERE a.date BETWEEN :s AND :e AND a.staff_id IS NOT NULL AND {SC_ATT}
        GROUP BY 1 ORDER BY 3 DESC""", **p)
    t_man = Table("susp_manual", "Ручные отметки по сотрудникам", [("Сотрудник", "text"), ("Отметок", "int"),
                                                                   ("Вручную", "int"), ("Доля ручных", "pct"), ("Флаг", "text")],
                  note=f"Флаг — больше {MANUAL_SHARE_FLAG} % ручных и не меньше {MANUAL_MIN_FLAG} за период: "
                       "QR не сканируют, клиента можно «провести» без него.")
    flagged_manual = 0
    for sid, n, m in man:
        share = pct(m, n) or 0
        flag = share >= MANUAL_SHARE_FLAG and m >= MANUAL_MIN_FLAG
        flagged_manual += flag
        t_man.rows.append([snames.get(sid, "—"), n, m, share, "проверить" if flag else ""])

    # 3) продажи без оплаты: ноль, неоплаченный статус, большая скидка; бесплатные начисления посещений
    sales = await _all(session, f"""
        SELECT p.profile_id, p.created_at, pr.name, coalesce(pl.name, '—'), p.amount, pl.price, p.method, p.status, p.staff_id, p.comment
        FROM payments p LEFT JOIN plans pl ON pl.id = p.plan_id LEFT JOIN profiles pr ON pr.id = p.profile_id
        WHERE p.staff_id IS NOT NULL AND p.created_at >= :a AND p.created_at < :b AND {SC_PAY}
          AND (p.amount = 0 OR p.status <> 'paid'
               OR (pl.price > 0 AND p.amount < pl.price * (100 - CAST(:disc AS integer)) / 100.0))
        ORDER BY p.created_at DESC LIMIT 300""", **p, disc=DISCOUNT_FLAG)
    grants = await _all(session, """SELECT l.created_at, l.staff_id, l.action, l.target, l.details FROM audit_log l
        WHERE l.action IN ('grant_visits', 'membership_extend') AND l.created_at >= :a AND l.created_at < :b
        ORDER BY l.created_at DESC LIMIT 300""", **p)
    t_sales = Table("susp_sales", "Продажи без оплаты и бесплатные начисления",
                    [("Когда", "dt"), ("Клиент", "text"), ("Что", "text"), ("Сумма", "money"), ("Цена тарифа", "money"),
                     ("Причина", "text"), ("Сотрудник", "text"), ("Комментарий", "text")])
    items = []
    for r in sales:
        why = ("сумма 0" if r[4] == 0 else f"статус «{r[7]}»" if r[7] != "paid"
               else f"скидка {round(100 - 100 * r[4] / r[5])} %")
        items.append((r[1], [r[1], r[2] or "—", r[3], r[4], r[5], why, snames.get(r[8], "—"), r[9]],
                      f"/admin/clients/{r[0]}" if r[0] else None))
    for created, sid, action, target, details in grants:
        if details.startswith("-"):
            continue  # списание посещений/срока — не подарок
        what = "посещения " if action == "grant_visits" else "срок "
        items.append((created, [created, target, what + details, 0, None, "без оплаты", snames.get(sid, "—"), ""], None))
    items.sort(key=lambda x: x[0], reverse=True)
    t_sales.rows = [i[1] for i in items]
    t_sales.links = [i[2] for i in items]

    # 4) один клиент отмечен дважды за день (в разных секциях — уникальный индекс не даёт отметить в одной)
    dbl = await _all(session, f"""SELECT a.profile_id, a.date, pr.name, count(*), string_agg(sec.name, ', ' ORDER BY a.checked_at),
            string_agg(to_char(a.checked_at AT TIME ZONE {LOCAL}, 'HH24:MI'), ', ' ORDER BY a.checked_at)
        FROM attendances a JOIN profiles pr ON pr.id = a.profile_id JOIN sections sec ON sec.id = a.section_id
        WHERE a.date BETWEEN :s AND :e AND {SC_ATT}
        GROUP BY a.profile_id, a.date, pr.name HAVING count(*) > 1 ORDER BY a.date DESC LIMIT 300""", **p)
    t_dbl = Table("susp_double", "Отмечен дважды за день", [("Клиент", "text"), ("День", "date"), ("Отметок", "int"),
                                                            ("Секции", "text"), ("Время", "text")],
                  note="Бывает честно (два вида спорта в один день), но стоит проверить, если время почти одно и то же.")
    t_dbl.rows = [[r[2] or "—", r[1], r[3], r[4], r[5]] for r in dbl]
    t_dbl.links = [f"/admin/clients/{r[0]}" for r in dbl]
    denied = (await _one(session, """SELECT count(*) FROM audit_log WHERE action = 'checkin_denied'
        AND created_at >= :a AND created_at < :b""", **p))[0]
    return {"off": off_n, "manual": flagged_manual, "sales": len(t_sales.rows), "double": len(t_dbl.rows), "denied": denied,
            "tables": [t_off, t_man, t_sales, t_dbl]}


# ---------- списки на обзвон ----------
CALL_KINDS = {"ending": "Заканчивается абонемент", "away": "Не ходит", "trial": "Пробное без покупки"}
MARK_FRESH_DAYS = 7  # отметка «обзвонен» в списках абонементов действует неделю, потом клиента снова надо звонить


def _mark_join(kind: str, ref: str) -> str:
    since = "" if kind == "trial" else f"AND cm.created_at >= CAST(:today AS date) - {MARK_FRESH_DAYS}"
    return f"""LEFT JOIN LATERAL (SELECT cm.created_at, s.name FROM call_marks cm LEFT JOIN staff s ON s.id = cm.staff_id
        WHERE cm.kind = '{kind}' AND cm.ref_id = {ref} {since} ORDER BY cm.id DESC LIMIT 1) mk ON true"""


async def calls(session: AsyncSession, f: Filters, *, away_days: int = 14, limit: int | None = 300) -> dict:
    p = f.params(n=away_days)
    lim = f"LIMIT {int(limit)}" if limit else ""
    ending = await _all(session, f"""
        SELECT DISTINCT ON (pr.id) pr.id, pr.name, u.phone, m.name, m.ends_on, m.visits_left, mk.created_at, mk.name
        FROM memberships m JOIN profiles pr ON pr.id = m.profile_id JOIN users u ON u.id = pr.user_id
        {_mark_join('ending', 'pr.id')}
        WHERE pr.deleted_at IS NULL AND {ACTIVE_MEM} AND {SC_MEM}
          AND (m.ends_on <= CAST(:today AS date) + 3 OR m.visits_left BETWEEN 1 AND 2)
        ORDER BY pr.id, m.ends_on NULLS LAST""", **p)
    ending = sorted(ending, key=lambda r: (r[6] is not None, r[4] or date.max, r[5] if r[5] is not None else 99))
    # «не ходит»: есть действующий абонемент (или кончился за последние 30 дней), а последний визит — N+ дней назад;
    # кто купил и ещё не приходил — отсчёт от покупки
    away = await _all(session, f"""
        WITH mem AS (SELECT m.profile_id, bool_or({ACTIVE_MEM}) AS live, min(m.created_at) AS since
                     FROM memberships m WHERE m.status <> 'closed' AND {SC_MEM}
                       AND (({ACTIVE_MEM}) OR m.ends_on >= CAST(:today AS date) - 30) GROUP BY 1),
             lv AS (SELECT a.profile_id, max(a.date) AS d FROM attendances a
                    WHERE a.profile_id IN (SELECT profile_id FROM mem) GROUP BY 1)
        SELECT pr.id, pr.name, u.phone, lv.d, mem.live, mk.created_at, mk.name
        FROM mem JOIN profiles pr ON pr.id = mem.profile_id JOIN users u ON u.id = pr.user_id
        LEFT JOIN lv ON lv.profile_id = pr.id {_mark_join('away', 'pr.id')}
        WHERE pr.deleted_at IS NULL
          AND coalesce(lv.d, (mem.since AT TIME ZONE {LOCAL})::date) <= CAST(:today AS date) - CAST(:n AS integer)
        ORDER BY (mk.created_at IS NOT NULL), lv.d NULLS FIRST {lim}""", **p)
    trial = await _all(session, f"""
        SELECT t.id, t.name, t.phone, t.created_at, sec.name, t.status, mk.created_at, mk.name, t.comment
        FROM trial_requests t LEFT JOIN sections sec ON sec.id = t.section_id
        {_mark_join('trial', 't.id')}
        WHERE t.status <> 'rejected' AND t.created_at >= :a AND t.created_at < :b
          AND {_scope('t.section_id = ANY(CAST(:secs AS integer[]))')}
          AND NOT EXISTS (SELECT 1 FROM payments p JOIN users u ON u.id = p.user_id WHERE p.status = 'paid'
                          AND (u.id = t.user_id OR u.phone = {PHONE_T}))
        ORDER BY (mk.created_at IS NOT NULL OR t.status <> 'new'), t.created_at DESC {lim}""", **p)

    def mark(at, by):
        return {"at": at, "by": by} if at else None

    out = {
        "ending": [{"kind": "ending", "ref": r[0], "url": f"/admin/clients/{r[0]}", "name": r[1] or "(без имени)",
                    "phone": r[2], "what": r[3], "ends_on": r[4], "left": r[5], "mark": mark(r[6], r[7])}
                   for r in ending[: limit or None]],
        "away": [{"kind": "away", "ref": r[0], "url": f"/admin/clients/{r[0]}", "name": r[1] or "(без имени)",
                  "phone": r[2], "last": r[3], "live": r[4], "mark": mark(r[5], r[6])} for r in away],
        "trial": [{"kind": "trial", "ref": r[0], "url": "/admin/requests", "name": r[1], "phone": r[2], "created": r[3],
                   "section": r[4], "status": r[5], "mark": mark(r[6], r[7]), "comment": r[8]} for r in trial],
        "away_days": away_days,
    }
    out["tables"] = [
        Table("calls_ending", "Заканчивается абонемент (≤ 3 дней или 1–2 посещения)",
              [("Клиент", "text"), ("Телефон", "phone"), ("Абонемент", "text"), ("До", "date"), ("Осталось", "text"),
               ("Обзвонен", "dt")],
              rows=[[r["name"], r["phone"], r["what"], r["ends_on"], "∞" if r["left"] is None else r["left"],
                     r["mark"]["at"] if r["mark"] else None] for r in out["ending"]]),
        Table("calls_away", f"Не ходит {away_days}+ дней",
              [("Клиент", "text"), ("Телефон", "phone"), ("Последний визит", "date"), ("Абонемент", "text"), ("Обзвонен", "dt")],
              rows=[[r["name"], r["phone"], r["last"], "действует" if r["live"] else "кончился",
                     r["mark"]["at"] if r["mark"] else None] for r in out["away"]]),
        Table("calls_trial", "Пробное без покупки",
              [("Имя", "text"), ("Телефон", "phone"), ("Заявка", "dt"), ("Секция", "text"), ("Обзвонен", "dt")],
              rows=[[r["name"], r["phone"], r["created"], r["section"] or "—", r["mark"]["at"] if r["mark"] else None]
                    for r in out["trial"]]),
    ]
    return out


def wa_link(phone: str) -> str:
    digits = "".join(ch for ch in phone or "" if ch.isdigit())
    if len(digits) == 11 and digits.startswith("8"):
        digits = "7" + digits[1:]
    return f"https://wa.me/{digits}"


# ---------- сводка для главной ----------
async def summary(session: AsyncSession, f: Filters, *, with_money: bool) -> dict:
    """KPI-плитки дашборда: те же функции, что и в разделе «Аналитика», — цифры совпадают."""
    c = await client_kpis(session, f)
    p = f.params()
    att = (await _one(session, f"SELECT count(*) FROM attendances a WHERE a.date BETWEEN :s AND :e AND {SC_ATT}", **p))[0]
    patt = (await _one(session, f"SELECT count(*) FROM attendances a WHERE a.date BETWEEN :ps AND :pe AND {SC_ATT}",
                       **p, ps=f.prev_start, pe=f.prev_end))[0]
    out = {"clients": c, "attendance": att, "d_attendance": delta(att, patt)}
    if with_money:
        paid = f"p.status = 'paid' AND p.paid_at >= :a AND p.paid_at < :b AND {SC_PAY}"
        n, total = await _one(session, f"SELECT count(*), coalesce(sum(p.amount), 0) FROM payments p WHERE {paid}", **p)
        pn, ptotal = await _one(session, f"SELECT count(*), coalesce(sum(p.amount), 0) FROM payments p WHERE {paid}",
                                **{**p, "a": _midnight(f.prev_start), "b": _midnight(f.start)})
        out.update(revenue=int(total), d_revenue=delta(total, ptotal), sales=n, avg=round(total / n) if n else 0)
    return out
