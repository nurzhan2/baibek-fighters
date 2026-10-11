"""Тексты для Telegram-бота (s17): отчёты /today, /week, ежедневный, /expiring, карточка клиента. Parse mode — HTML.

Права: деньги (выручка, способы оплаты, суммы продаж, «оплатил всего») видит только владелец; администратор видит
операционные цифры (посещения, новые, загрузка, продажи штуками); тренер — только свои секции и без денег.
Цифры берём из тех же функций analytics, что и веб-админка, — расхождений между ботом и админкой быть не может."""
from datetime import timedelta
from html import escape

from sqlalchemy.ext.asyncio import AsyncSession

from app.models import Staff
from app.services import analytics as an
from app.timeutil import local_today

MAX_LIST = 10  # длинные списки в сообщении обрезаем: «и ещё N»


def kzt(n: int | float) -> str:
    """20 000 ₸ — пробел-разделитель тысяч, как в приложении."""
    return f"{int(round(n)):,}".replace(",", " ") + " ₸"


def esc(v) -> str:
    return escape(str(v if v is not None else "—"), quote=False)


def sees_money(staff: Staff) -> bool:
    return staff.role == "owner"


async def scoped_filters(session: AsyncSession, staff: Staff, period: str) -> an.Filters:
    """Фильтры аналитики с учётом роли: тренер — только секции, где он ведёт занятия (без карточки тренера — ничего)."""
    f = await an.make_filters(session, period, trainer_id=staff.trainer_id if staff.role == "trainer" else None)
    if staff.role == "trainer" and not staff.trainer_id:
        f.secs = []
    return f


def _more(items: list, shown: int) -> str:
    return f"\n… и ещё {len(items) - shown}" if len(items) > shown else ""


def _phone(p: str | None) -> str:
    return esc(p or "")


async def build_report(session: AsyncSession, staff: Staff, period: str, *, title: str, tomorrow: bool = False) -> str:
    """Сводка за period (today / week) для сотрудника: набор блоков зависит от роли."""
    f = await scoped_filters(session, staff, period)
    money = sees_money(staff)
    head = f"<b>{esc(title)}</b>\n{f.label}"
    lines = [head, ""]

    sales = await an.money(session, f)  # для не-владельца берём только штуки, суммы не показываем
    if staff.role != "trainer":
        if money:
            lines.append(f"💰 <b>Выручка: {kzt(sales['total'])}</b> · продаж: {sales['count']}")
            meth = next(t for t in sales["tables"] if t.key == "money_methods")
            for name, cnt, v, *_ in meth.rows:
                lines.append(f"   • {esc(name)}: {kzt(v)} ({cnt})")
        else:
            lines.append(f"💰 Продаж абонементов: {sales['count']}")
        lines.append("")

    att = await an.attendance(session, f)
    lines.append(f"🥊 Посещений: <b>{att['total']}</b>")
    kp = await an.client_kpis(session, f)
    if staff.role != "trainer":
        lines.append(f"🆕 Новых клиентов: <b>{kp['new']}</b>")
    lines.append(f"👥 С активным абонементом: {kp['active']}")

    if staff.role != "trainer":
        by = next(t for t in sales["tables"] if t.key == "money_staff")
        if by.rows:
            lines += ["", "<b>Продажи по сотрудникам</b>"]
            for name, cnt, v, *_ in by.rows[:MAX_LIST]:
                lines.append(f"   • {esc(name)}: {cnt}" + (f" · {kzt(v)}" if money else ""))

    load = await an.group_load(session, f)
    rows = sorted(load["table"].rows, key=lambda r: -(r[8] or 0))
    if rows:
        lines += ["", f"<b>Загрузка групп</b> (в среднем {load['avg_pct'] or 0:.0f} %)"]
        for r in rows[:5]:
            lines.append(f"   • {esc(r[0])} {esc(r[2])}: {r[5]} из {r[4] * r[7]} ({r[8]:.0f} %)")

    calls = await an.calls(session, f, limit=None)
    if tomorrow:
        day = f.today + timedelta(days=1)
        ending = [r for r in calls["ending"] if r["ends_on"] == day]
        lines += ["", f"⏰ <b>Завтра кончается абонемент</b> ({len(ending)})"]
        for r in ending[:MAX_LIST]:
            lines.append(f"   • {esc(r['name'])} {_phone(r['phone'])} — {esc(r['what'])}")
        if len(ending) > MAX_LIST:
            lines.append(_more(ending, MAX_LIST).lstrip("\n"))
    away = calls["away"]
    lines += ["", f"💤 <b>Перестали ходить</b> ({calls['away_days']}+ дней): {len(away)}"]
    for r in away[:MAX_LIST]:
        last = f"{r['last']:%d.%m}" if r["last"] else "не приходил"
        lines.append(f"   • {esc(r['name'])} {_phone(r['phone'])} — {last}")
    if len(away) > MAX_LIST:
        lines.append(_more(away, MAX_LIST).lstrip("\n"))
    return "\n".join(x for x in lines if x is not None).replace("\n\n\n", "\n\n").strip()


async def expiring_text(session: AsyncSession, staff: Staff) -> str:
    """/expiring: абонемент кончается за ≤ 3 дня или осталось 1–2 посещения (тот же список, что «на обзвон»)."""
    f = await scoped_filters(session, staff, "today")
    calls = await an.calls(session, f, limit=None)
    items = calls["ending"]
    if not items:
        return "✅ Скоро заканчивающихся абонементов нет."
    out = [f"⏰ <b>Заканчиваются абонементы</b> ({len(items)})", ""]
    for r in items[:25]:
        left = "∞" if r["left"] is None else f"{r['left']} пос."
        until = f"{r['ends_on']:%d.%m}" if r["ends_on"] else "—"
        out.append(f"• {esc(r['name'])} {_phone(r['phone'])}\n   {esc(r['what'])} · до {until} · осталось {left}")
    if len(items) > 25:
        out.append(f"\n… и ещё {len(items) - 25} (полный список — в админке, «Обзвон»)")
    return "\n".join(out)


# ---------- клиенты ----------
async def find_clients(session: AsyncSession, staff: Staff, query: str, limit: int = 8) -> list[tuple[int, str, str]]:
    """Поиск по телефону (любые цифры) или имени в пределах доступных роли секций: [(profile_id, имя, телефон)]."""
    query = query.strip()
    if len(query) < 2:
        return []
    digits = "".join(ch for ch in query if ch.isdigit())
    if len(digits) >= 5 and not any(ch.isalpha() for ch in query):  # телефон: «8 701…» и «+7 701…» — один и тот же номер
        query = ("7" + digits[1:]) if digits.startswith("8") and len(digits) == 11 else digits
    f = await scoped_filters(session, staff, "today")
    t = await an.clients_table(session, f, q=query, limit=limit)
    return [(int(link.rsplit("/", 1)[1]), r[0], r[1]) for r, link in zip(t.rows, t.links or [])]


class Card:
    def __init__(self, text: str, name: str, phone: str):
        self.text, self.name, self.phone = text, name, phone
        self.wa_url = an.wa_link(phone)


async def client_card(session: AsyncSession, staff: Staff, profile_id: int) -> Card | None:
    f = await scoped_filters(session, staff, "today")
    p = f.params(pid=profile_id)
    row = (await an._all(session, f"""
        SELECT pr.name, u.phone, pr.is_child, pr.created_at, pr.birth_date,
               (SELECT max(a.date) FROM attendances a WHERE a.profile_id = pr.id),
               (SELECT count(*) FROM attendances a WHERE a.profile_id = pr.id),
               (SELECT coalesce(sum(amount), 0) FROM payments WHERE profile_id = pr.id AND status = 'paid'),
               (SELECT current FROM streak_state WHERE profile_id = pr.id)
        FROM profiles pr JOIN users u ON u.id = pr.user_id
        WHERE pr.id = :pid AND pr.deleted_at IS NULL AND {an.SC_PROFILE}""", **p))
    if not row:
        return None
    name, phone, child, created, birth, last, visits, paid, streak = row[0]
    mems = await an._all(session, f"""SELECT m.name, m.ends_on, m.visits_left FROM memberships m
        WHERE m.profile_id = :pid AND {an.ACTIVE_MEM} ORDER BY m.ends_on NULLS LAST""", **p)
    lines = [f"<b>{esc(name or '(без имени)')}</b>" + (" · ребёнок" if child else ""), f"📞 {_phone(phone)}", ""]
    if mems:
        for mname, ends, left in mems:
            tail = (f"до {ends:%d.%m.%Y}" if ends else "срок со дня первого визита")
            lines.append(f"🎫 {esc(mname)} · {tail} · осталось {'∞' if left is None else left}")
    else:
        lines.append("🎫 Активного абонемента нет")
    lines.append(f"🥊 Посещений всего: {visits}" + (f" · последний: {last:%d.%m.%Y}" if last else " · ещё не приходил"))
    if streak:
        lines.append(f"🔥 Серия: {streak} дн.")
    lines.append(f"С нами с {created:%d.%m.%Y}" if created else "")
    if sees_money(staff):
        lines.append(f"💳 Оплатил всего: {kzt(paid)}")
    return Card("\n".join(x for x in lines if x is not None), name or "", phone)


def help_text(staff: Staff) -> str:
    base = ["/today — сводка за сегодня", "/week — сводка за 7 дней", "/client <телефон или имя> — карточка клиента",
            "/expiring — у кого кончается абонемент"]
    scope = {"owner": "Вы видите всё, включая деньги.",
             "admin": "Вы видите посещения, клиентов и продажи (без сумм выручки).",
             "trainer": "Вы видите только свои секции и клиентов, без денег."}[staff.role]
    return (f"<b>Baibek Fighters · бот для сотрудников</b>\nВы: {esc(staff.name)} ({staff.role})\n{scope}\n\n"
            + "\n".join(esc(x) for x in base) + "\n\nЕжедневный отчёт и уведомления приходят сами; "
            "что именно присылать — настраивает владелец в админке («Сотрудники»).")


def parse_hhmm(v: str, default: str = "22:00") -> tuple[int, int]:
    try:
        h, m = (int(x) for x in str(v).strip().split(":"))
        if 0 <= h < 24 and 0 <= m < 60:
            return h, m
    except (ValueError, TypeError):
        pass
    return parse_hhmm(default) if v != default else (22, 0)


def report_due(now_local, report_time: str, last_sent: str | None, max_late_hours: int = 4) -> bool:
    """Пора ли слать ежедневный отчёт: время наступило, сегодня ещё не слали и не опоздали больше чем на N часов
    (отчёт «за вчера» в три часа ночи — шум)."""
    h, m = parse_hhmm(report_time)
    due = now_local.replace(hour=h, minute=m, second=0, microsecond=0)
    return due <= now_local < due + timedelta(hours=max_late_hours) and last_sent != now_local.date().isoformat()


def today_str() -> str:
    return local_today().isoformat()
