"""Перенос текущих клиентов зала из Excel/CSV (s13).

Предпросмотр и применение — одна и та же функция `run_import`: предпросмотр выполняет её и откатывает
транзакцию, поэтому отчёт «что будет» всегда совпадает с тем, что реально произойдёт."""
import csv
import io
import re
import secrets
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta
from typing import Any

from openpyxl import Workbook, load_workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import (AiPlan, Attendance, Booking, FoodEntry, ImportBatch, Membership, Payment, Plan, Profile,
                        Section, TrainerNote, User)
from app.services.memberships import effective_status
from app.timeutil import local_today, now_utc

MAX_BYTES = 5 * 1024 * 1024
MAX_ROWS = 5000
# допустимая «Абонемент до»: не старше 5 лет и не дальше 3 лет вперёд (самый длинный тариф — год)
ENDS_PAST_DAYS = 5 * 366
ENDS_FUTURE_DAYS = 3 * 366

# поле → (заголовок в шаблоне, подсказка, синонимы заголовков в чужих файлах)
FIELDS: dict[str, tuple[str, str, tuple[str, ...]]] = {
    "name": ("ФИО", "Фамилия Имя", ("фио", "имя", "клиент", "фамилия имя", "name", "full name", "ф.и.о.", "ученик")),
    "phone": ("Телефон", "+7 777 123 45 67", ("телефон", "тел", "номер", "номер телефона", "phone", "мобильный", "тел.")),
    "birth_date": ("Дата рождения", "ДД.ММ.ГГГГ, можно пусто",
                   ("дата рождения", "рождения", "др", "birth", "birthday", "д.р.", "дата р.")),
    "section": ("Секция", "как в админке: Бокс, ММА…", ("секция", "направление", "section", "группа", "вид спорта")),
    "plan": ("Тариф", "название тарифа, можно пусто", ("тариф", "абонемент", "plan", "пакет")),
    "visits_left": ("Осталось посещений", "число или «безлимит»",
                    ("осталось посещений", "осталось", "остаток", "посещений", "занятий", "visits", "остаток занятий")),
    "ends_on": ("Абонемент до", "ДД.ММ.ГГГГ", ("абонемент до", "дата окончания", "окончание", "до", "действует до",
                                               "истекает", "ends", "срок", "конец")),
    "parent_phone": ("Телефон родителя", "только для детей", ("телефон родителя", "родитель", "тел родителя",
                                                               "parent", "parent phone", "тел. родителя")),
    "note": ("Заметка", "любой комментарий", ("заметка", "комментарий", "примечание", "note", "comment")),
}
FIELD_LABELS = {k: v[0] for k, v in FIELDS.items()}
UNLIMITED = {"безлимит", "безлимитный", "безлим", "∞", "неограничено", "unlimited", "без лимита", "inf"}


def _norm_header(s: Any) -> str:
    return re.sub(r"[\s_*]+", " ", str(s or "").strip().lower()).strip(" :.")


# ───────────────────────── чтение файла ─────────────────────────

class ImportFileError(Exception):
    """Файл не удалось прочитать — текст показывается сотруднику как есть."""


@dataclass
class Parsed:
    headers: list[str]
    rows: list[list[Any]]       # строки данных без заголовка
    first_row_no: int = 2        # номер первой строки данных в исходном файле


def _clean_cell(v: Any) -> Any:
    if isinstance(v, str):
        v = v.replace("\xa0", " ").strip()
        return v or None
    return v


def parse_file(data: bytes, filename: str) -> Parsed:
    if len(data) > MAX_BYTES:
        raise ImportFileError("Файл больше 5 МБ — разбейте его на несколько частей")
    if not data:
        raise ImportFileError("Файл пустой")
    name = (filename or "").lower()
    if data[:4] == b"PK\x03\x04":
        raw = _read_xlsx(data)
    elif data[:8] == b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1":
        raise ImportFileError("Старый формат .xls не поддерживается — сохраните файл как .xlsx или .csv")
    elif name.endswith((".xlsx", ".xlsm")):
        raise ImportFileError("Файл повреждён или это не Excel (.xlsx). Сохраните таблицу заново")
    else:
        raw = _read_csv(data)
    raw = [[_clean_cell(c) for c in r] for r in raw]
    # шапка — первая непустая строка; пустые строки выше неё пропускаем
    start = next((i for i, r in enumerate(raw) if any(c is not None for c in r)), None)
    if start is None:
        raise ImportFileError("В файле нет данных")
    width = max(len(r) for r in raw[start:])
    headers = [str(c) if c is not None else "" for c in raw[start]] + [""] * (width - len(raw[start]))
    rows = []
    for off, r in enumerate(raw[start + 1:]):
        if all(c is None for c in r):
            rows.append(None)  # пустая строка: номера остальных строк не сбиваем
            continue
        rows.append(r + [None] * (width - len(r)))
    while rows and rows[-1] is None:
        rows.pop()
    if not rows:
        raise ImportFileError("В файле есть только строка заголовков, клиентов нет")
    if len([r for r in rows if r is not None]) > MAX_ROWS:
        raise ImportFileError(f"В файле больше {MAX_ROWS} строк — разбейте на части")
    return Parsed(headers=headers, rows=rows, first_row_no=start + 2)


def _read_xlsx(data: bytes) -> list[list[Any]]:
    try:
        wb = load_workbook(io.BytesIO(data), read_only=True, data_only=True)
    except Exception as e:  # noqa: BLE001 — openpyxl бросает разные исключения на битые файлы
        raise ImportFileError("Не удалось открыть Excel-файл: он повреждён или защищён паролем") from e
    try:
        # первый лист с данными (в нашем шаблоне «Клиенты» первый, «Инструкция» — второй)
        for ws in wb.worksheets:
            rows = [list(r) for r in ws.iter_rows(values_only=True, max_row=MAX_ROWS + 50)]
            if any(c is not None and str(c).strip() for r in rows for c in r):
                return rows
    finally:
        wb.close()
    raise ImportFileError("В файле нет данных")


def _read_csv(data: bytes) -> list[list[Any]]:
    text = None
    for enc in ("utf-8-sig", "cp1251"):
        try:
            text = data.decode(enc)
            break
        except UnicodeDecodeError:
            continue
    if text is None or "\x00" in text:
        raise ImportFileError("Не удалось прочитать файл. Подходят .xlsx или .csv (UTF-8 / Windows-1251)")
    sample = "\n".join(text.splitlines()[:10])
    try:
        dialect = csv.Sniffer().sniff(sample, delimiters=";,\t")
    except csv.Error:
        dialect = csv.excel
        dialect.delimiter = ";" if sample.count(";") >= sample.count(",") else ","
    try:
        return [list(r) for r in csv.reader(io.StringIO(text), dialect)]
    except csv.Error as e:
        raise ImportFileError(f"Не удалось разобрать CSV: {e}") from e


# мягкое совпадение заголовка: порядок важен — «Телефон родителя» должен достаться parent_phone раньше phone
SOFT = [("parent_phone", r"родител|parent"), ("birth_date", r"рожд|birth"),
        ("ends_on", r"окончан|действует до|истека|срок|конец"), ("visits_left", r"осталось|остаток|посещен"),
        ("phone", r"телефон|^тел\.?$|номер|phone|моб"), ("name", r"фио|ф\.и\.о|имя|клиент|name"),
        ("section", r"секци|направлен"), ("plan", r"^тариф|^абонемент$"), ("note", r"заметк|коммент|примеч")]


def auto_mapping(headers: list[str]) -> dict[str, int]:
    """Поле → индекс колонки по заголовку: сначала точное совпадение с синонимом, потом по ключевым словам."""
    norm = [_norm_header(h) for h in headers]
    out: dict[str, int] = {}
    used: set[int] = set()
    for key, (_, _, syn) in FIELDS.items():
        for i, h in enumerate(norm):
            if i not in used and h in syn:
                out[key] = i
                used.add(i)
                break
    for key, rx in SOFT:
        if key in out:
            continue
        for i, h in enumerate(norm):
            if i not in used and h and re.search(rx, h):
                out[key] = i
                used.add(i)
                break
    return out


# ───────────────────────── нормализация значений ─────────────────────────

def clean_phone(v: Any) -> str | None:
    """+7XXXXXXXXXX или None, если номер не разобрать. Excel хранит номер числом (7.77e9, 87771234567.0)."""
    if v is None:
        return None
    if isinstance(v, float) and v == int(v):
        v = int(v)
    s = str(v).strip()
    s = re.sub(r"(?i)e\+?\d+$", "", s) if re.fullmatch(r"\d\.\d+[eE]\+?\d+", s) else s
    # добавочные («доб. 12», «ext»), номера через запятую/слэш — берём первый
    s = re.split(r"(?i)\s*(?:доб|ext|вн)\b|[,;/]", s)[0]
    digits = re.sub(r"\D", "", s)
    if len(digits) == 11 and digits[0] in "78":
        digits = "7" + digits[1:]
    elif len(digits) == 10:
        digits = "7" + digits
    if len(digits) != 11 or digits[0] != "7":
        return None
    return "+" + digits


def parse_date(v: Any) -> date | None:
    """Дата из ячейки Excel (date/datetime/серийное число) или строки ДД.ММ.ГГГГ / ГГГГ-ММ-ДД. Кривое → ValueError."""
    if v is None:
        return None
    if isinstance(v, datetime):
        return v.date()
    if isinstance(v, date):
        return v
    if isinstance(v, (int, float)) and not isinstance(v, bool):
        if 20000 < v < 80000:  # серийная дата Excel (1954…2119)
            return date(1899, 12, 30) + timedelta(days=int(v))
        raise ValueError("число не похоже на дату")
    s = str(v).strip()
    m = re.fullmatch(r"(\d{1,2})[./\- ](\d{1,2})[./\- ](\d{2}|\d{4})\.?", s)
    if m:
        d, mo, y = int(m[1]), int(m[2]), int(m[3])
        if y < 100:
            y += 2000 if y < 50 else 1900
        return date(y, mo, d)  # ValueError на 31.02
    m = re.fullmatch(r"(\d{4})-(\d{1,2})-(\d{1,2})(?:[ T].*)?", s)
    if m:
        return date(int(m[1]), int(m[2]), int(m[3]))
    raise ValueError("не дата")


def parse_visits(v: Any) -> tuple[bool, int | None]:
    """(задано, число) — число None = безлимит. Кривое → ValueError."""
    if v is None:
        return False, None
    if isinstance(v, bool):
        raise ValueError("не число")
    if isinstance(v, (int, float)):
        if v != int(v) or v < 0 or v > 1000:
            raise ValueError("ожидается целое число 0–1000")
        return True, int(v)
    s = str(v).strip().lower()
    if s in UNLIMITED:
        return True, None
    if re.fullmatch(r"\d{1,4}", s):
        n = int(s)
        if n > 1000:
            raise ValueError("ожидается целое число 0–1000")
        return True, n
    raise ValueError("ожидается число или «безлимит»")


# ───────────────────────── обработка ─────────────────────────

@dataclass
class RowResult:
    no: int                      # номер строки в исходном файле
    status: str = "pending"      # create / update / skip / error
    name: str = ""
    phone: str = ""
    parent_phone: str = ""
    section: str = ""
    tariff: str = ""
    left: str = ""
    ends: str = ""
    errors: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)
    actions: list[str] = field(default_factory=list)


@dataclass
class ImportResult:
    rows: list[RowResult]
    undo: dict

    def counts(self) -> dict:
        c = {"create": 0, "update": 0, "skip": 0, "error": 0}
        for r in self.rows:
            c[r.status] = c.get(r.status, 0) + 1
        c["total"] = len(self.rows)
        c["memberships_created"] = len(self.undo["memberships"])
        c["memberships_updated"] = len(self.undo["mem_prev"])
        c["children"] = sum(1 for r in self.rows if r.parent_phone and r.status in ("create", "update"))
        return c

    def report(self, limit: int = 300) -> dict:
        bad = [r for r in self.rows if r.status in ("error", "skip") or r.warnings]
        return {"counts": self.counts(), "problems": [
            {"no": r.no, "status": r.status, "name": r.name, "phone": r.phone,
             "messages": r.errors + r.warnings} for r in bad[:limit]]}


def _cell(row: list, mapping: dict[str, int], key: str) -> Any:
    i = mapping.get(key)
    return row[i] if i is not None and i < len(row) else None


def _new_code() -> str:
    return "BF" + secrets.token_hex(4).upper()


def _split_sections(raw: str) -> list[str]:
    return [p.strip() for p in re.split(r"[,;/+&]|\s+и\s+", raw) if p.strip()]


async def run_import(session: AsyncSession, parsed: Parsed, mapping: dict[str, int], *, staff_id: int | None,
                     batch_id: int | None = None) -> ImportResult:
    """Разбирает строки и пишет в сессию (flush). Коммит/откат — на вызывающем."""
    today = local_today()
    sections = (await session.execute(select(Section))).scalars().all()
    by_section = {}
    for s in sections:
        for nm in (s.name, s.name_kk):
            if nm:
                by_section.setdefault(_norm_header(nm), s)
    plans = (await session.execute(select(Plan).order_by(Plan.active.desc(), Plan.id))).scalars().all()
    by_plan: dict[str, Plan] = {}
    for p in plans:
        for nm in (p.name, p.name_kk):
            if nm:
                by_plan.setdefault(_norm_header(nm), p)

    undo = {"users": [], "profiles": [], "memberships": [], "notes": [], "mem_prev": [], "profile_prev": []}
    results: list[RowResult] = []
    seen_adult: dict[str, tuple[int, str]] = {}      # телефон → (строка, имя)
    seen_child: set[tuple[str, str]] = set()
    parents_done: dict[str, Profile] = {}
    prof_touched: set[int] = set()

    # 1) разбор значений без обращения к БД
    prepared: list[tuple[RowResult, dict] | None] = []
    for idx, row in enumerate(parsed.rows):
        no = parsed.first_row_no + idx
        if row is None:
            continue
        r = RowResult(no=no)
        results.append(r)
        d = _parse_row(r, row, mapping, by_section, by_plan, today)
        prepared.append((r, d) if r.status != "error" else None)
        if r.status != "error":
            r.status = "pending"

    # 2) взрослые первыми, чтобы дети находили родителя из этого же файла
    todo = [x for x in prepared if x]
    todo.sort(key=lambda x: 1 if x[1]["parent_phone"] else 0)
    for r, d in todo:
        # дубли внутри файла
        if d["parent_phone"]:
            key = (d["parent_phone"], d["name"].casefold())
            if key in seen_child:
                r.status = "skip"
                r.warnings.append("Дубль в файле: этот ребёнок уже есть выше — строка пропущена")
                continue
            seen_child.add(key)
        else:
            prev = seen_adult.get(d["phone"])
            if prev:
                if prev[1].casefold() == d["name"].casefold():
                    r.status = "skip"
                    r.warnings.append(f"Дубль в файле: тот же клиент уже в строке {prev[0]} — строка пропущена")
                else:
                    r.status = "error"
                    r.errors.append(f"Телефон уже указан в строке {prev[0]} для другого человека ({prev[1]})."
                                    " Для ребёнка укажите телефон родителя")
                continue
            seen_adult[d["phone"]] = (r.no, d["name"])
        try:
            async with session.begin_nested():  # сбой одной строки не ломает остальные
                await _apply_row(session, r, d, today, staff_id, batch_id, undo, parents_done, prof_touched)
        except Exception as e:  # noqa: BLE001
            r.status = "error"
            r.errors.append(f"Не удалось записать строку: {type(e).__name__}")
            r.actions.clear()
    for r in results:
        if r.status == "pending":
            r.status = "skip"
    return ImportResult(rows=results, undo=undo)


def _parse_row(r: RowResult, row: list, mapping: dict[str, int], by_section: dict, by_plan: dict,
               today: date) -> dict:
    g = lambda k: _cell(row, mapping, k)  # noqa: E731
    name = re.sub(r"\s+", " ", str(g("name") or "")).strip()
    r.name = name
    d: dict[str, Any] = {"name": name, "phone": None, "parent_phone": None, "birth": None, "section_ids": [],
                         "plan": None, "tariff": "", "has_mem": False, "visits_set": False, "visits": None,
                         "ends": None, "note": str(g("note")).strip() if g("note") is not None else ""}
    if not name:
        r.errors.append("Нет ФИО")
    elif len(name) > 120:
        r.errors.append("ФИО длиннее 120 символов")

    pp_raw = g("parent_phone")
    if pp_raw is not None:
        pp = clean_phone(pp_raw)
        r.parent_phone = pp or str(pp_raw)
        if pp is None:
            r.errors.append(f"Кривой телефон родителя «{pp_raw}»")
        d["parent_phone"] = pp
    ph_raw = g("phone")
    phone = clean_phone(ph_raw) if ph_raw is not None else None
    if d["parent_phone"]:
        # ребёнок: свой телефон не нужен — вход идёт через родителя
        if ph_raw is not None and phone and phone != d["parent_phone"]:
            r.warnings.append("Свой телефон ребёнка не используется: он входит через родителя")
        r.phone = d["parent_phone"]
    else:
        r.phone = phone or (str(ph_raw) if ph_raw is not None else "")
        if ph_raw is None:
            if pp_raw is None:
                r.errors.append("Нет телефона (для ребёнка укажите телефон родителя)")
        elif phone is None:
            r.errors.append(f"Кривой телефон «{ph_raw}»: нужен формат +7 7XX XXX XX XX")
        d["phone"] = phone

    try:
        d["birth"] = parse_date(g("birth_date"))
        if d["birth"] and not (date(1930, 1, 1) <= d["birth"] <= today):
            r.errors.append(f"Дата рождения {d['birth']:%d.%m.%Y} выглядит неверно")
    except ValueError:
        r.errors.append(f"Кривая дата рождения «{g('birth_date')}»")

    sec_raw = g("section")
    if sec_raw is not None:
        r.section = str(sec_raw)
        for part in _split_sections(str(sec_raw)):
            s = by_section.get(_norm_header(part))
            if s is None:
                r.errors.append(f"Неизвестная секция «{part}»")
            elif s.id not in d["section_ids"]:
                d["section_ids"].append(s.id)
    plan_raw = g("plan")
    if plan_raw is not None:
        d["tariff"] = r.tariff = str(plan_raw).strip()[:120]
        d["plan"] = by_plan.get(_norm_header(plan_raw))
    try:
        d["visits_set"], d["visits"] = parse_visits(g("visits_left"))
        r.left = "∞" if d["visits_set"] and d["visits"] is None else ("" if not d["visits_set"] else str(d["visits"]))
    except ValueError as e:
        r.errors.append(f"Осталось посещений «{g('visits_left')}»: {e}")
    try:
        d["ends"] = parse_date(g("ends_on"))
        r.ends = d["ends"].strftime("%d.%m.%Y") if d["ends"] else ""
        # опечатка в годе (2205 вместо 2025) дала бы абонемент на 180 лет — такие даты не принимаем
        if d["ends"] and not (today - timedelta(days=ENDS_PAST_DAYS) <= d["ends"] <= today + timedelta(days=ENDS_FUTURE_DAYS)):
            r.errors.append(f"Дата окончания {r.ends} выглядит неверно (проверьте год)")
    except ValueError:
        r.errors.append(f"Кривая дата окончания «{g('ends_on')}»")
        r.ends = str(g("ends_on"))

    d["has_mem"] = bool(d["tariff"] or d["visits_set"] or d["ends"] or d["section_ids"])
    if d["has_mem"] and not r.errors:
        if not d["plan"] and not d["section_ids"]:
            r.errors.append("Тариф не найден в админке — укажите секцию, чтобы создать абонемент")
        elif d["tariff"] and not d["plan"]:
            r.warnings.append(f"Тариф «{d['tariff']}» не найден — абонемент создан с этим названием по указанной секции")
        if d["plan"] and d["section_ids"] and set(d["section_ids"]) != set(d["plan"].section_ids):
            r.warnings.append("Секция в файле не совпадает с секциями тарифа — взяты секции тарифа")
        if d["ends"] and d["ends"] < today:
            r.warnings.append("Абонемент уже истёк — будет создан как истёкший (клиент увидит продление)")
        if d["visits_set"] and d["visits"] == 0:
            r.warnings.append("Осталось 0 посещений — абонемент будет создан закончившимся")
    if r.errors:
        r.status = "error"
    return d


async def _apply_row(session: AsyncSession, r: RowResult, d: dict, today: date, staff_id: int | None,
                     batch_id: int | None, undo: dict, parents_done: dict, prof_touched: set) -> None:
    created_client = False
    changed = False
    # пользователь (владелец номера)
    owner_phone = d["parent_phone"] or d["phone"]
    user = (await session.execute(select(User).where(User.phone == owner_phone))).scalar_one_or_none()
    if user is not None and user.deleted_at is not None:
        r.status = "error"
        r.errors.append("Аккаунт с этим номером удалён — восстановите его вручную")
        return
    if user is None:
        user = User(phone=owner_phone, referral_code=_new_code())
        session.add(user)
        await session.flush()
        undo["users"].append(user.id)
        # взрослый профиль владельца номера есть всегда: у родителя он без имени, пока не появится его строка
        new_adult = Profile(user_id=user.id, is_child=False, name="" if d["parent_phone"] else d["name"],
                            birth_date=None if d["parent_phone"] else d["birth"])
        session.add(new_adult)
        await session.flush()
        undo["profiles"].append(new_adult.id)
        if d["parent_phone"]:
            r.warnings.append("Родителя нет в базе и в файле — создан без имени, имя заполнится при входе")
        else:
            created_client = True
            r.actions.append("создан клиент")
    adult = (await session.execute(select(Profile).where(
        Profile.user_id == user.id, Profile.is_child.is_(False), Profile.deleted_at.is_(None))
        .order_by(Profile.id))).scalars().first()
    if adult is None:  # у существующего пользователя нет взрослого профиля (удалён) — восстановим пустой
        adult = Profile(user_id=user.id, is_child=False, name="" if d["parent_phone"] else d["name"])
        session.add(adult)
        await session.flush()
        undo["profiles"].append(adult.id)

    if d["parent_phone"]:
        # имя сравниваем в Python (casefold): lower() в PostgreSQL зависит от локали базы — в локали C он не
        # понимает кириллицу, а «İ»/«ß» и в en_US даёт не то же, что Python, и повторный импорт плодил детей
        kids = (await session.execute(select(Profile).where(
            Profile.user_id == user.id, Profile.is_child.is_(True), Profile.deleted_at.is_(None))
            .order_by(Profile.id))).scalars().all()
        child = next((k for k in kids if (k.name or "").casefold() == d["name"].casefold()), None)
        if child is None:
            child = Profile(user_id=user.id, is_child=True, name=d["name"], birth_date=d["birth"])
            session.add(child)
            await session.flush()
            undo["profiles"].append(child.id)
            created_client = True
            r.actions.append("создан ребёнок, привязан к родителю")
        profile = child
    else:
        profile = adult
        if not created_client:
            if not profile.name and d["name"]:
                _remember_profile(undo, profile, prof_touched)
                profile.name = d["name"]
                changed = True
                r.actions.append("заполнено имя")
            elif profile.name and profile.name.casefold() != d["name"].casefold():
                r.warnings.append(f"В базе клиент записан как «{profile.name}» — имя оставлено")
    if not created_client and d["birth"] and profile.birth_date is None:
        _remember_profile(undo, profile, prof_touched)
        profile.birth_date = d["birth"]
        changed = True
        r.actions.append("добавлена дата рождения")
    elif created_client and d["birth"] and profile.birth_date is None:
        profile.birth_date = d["birth"]

    if d["has_mem"]:
        res = await _upsert_membership(session, r, d, profile, today, batch_id, undo)
        changed = changed or res
    if d["note"]:
        text = ("Импорт: " + d["note"])[:2000]
        exists = (await session.execute(select(TrainerNote.id).where(
            TrainerNote.profile_id == profile.id, TrainerNote.text == text))).first()
        if not exists:
            note = TrainerNote(profile_id=profile.id, staff_id=staff_id, text=text)
            session.add(note)
            await session.flush()
            undo["notes"].append(note.id)
            changed = True
            r.actions.append("добавлена заметка")

    if created_client:
        r.status = "create"
    elif changed:
        r.status = "update"
    else:
        r.status = "skip"
        r.warnings.append("Клиент уже в базе, менять нечего")


def _remember_profile(undo: dict, profile: Profile, touched: set) -> None:
    if profile.id in touched or profile.id in undo["profiles"]:
        return
    touched.add(profile.id)
    undo["profile_prev"].append({"id": profile.id, "name": profile.name,
                                 "birth_date": profile.birth_date.isoformat() if profile.birth_date else None})


async def _upsert_membership(session: AsyncSession, r: RowResult, d: dict, profile: Profile, today: date,
                             batch_id: int | None, undo: dict) -> bool:
    plan: Plan | None = d["plan"]
    sec_ids = list(plan.section_ids) if plan else list(d["section_ids"])
    name = plan.name if plan else (d["tariff"] or "Импорт")
    duration = plan.duration_days if plan else 30
    plan_visits = plan.visits if plan else None
    if d["visits_set"]:
        left = d["visits"]
        total = left if (plan_visits is None or left is None or left > plan_visits) else plan_visits
        if plan and plan_visits is None:
            total = None
        if left is None:
            total = None
    else:
        left = total = plan_visits  # остаток не указан: считаем, что абонемент целый
        if plan_visits is not None:
            r.warnings.append("Остаток не указан — поставлено полное число посещений тарифа")
    ends = d["ends"] or (today + timedelta(days=duration))
    if not d["ends"]:
        r.warnings.append(f"Дата окончания не указана — поставлено {duration} дн. от сегодняшнего дня")
    starts = min(today, ends - timedelta(days=duration))

    existing = (await session.execute(select(Membership).where(
        Membership.profile_id == profile.id, Membership.status != "closed"))).scalars().all()
    mine = next((m for m in existing if m.source_batch_id is not None and m.name.casefold() == name.casefold()
                 and set(m.section_ids) == set(sec_ids)), None)
    if mine is not None:
        if (mine.visits_left, mine.visits_total, mine.ends_on) == (left, total, ends):
            return False
        undo["mem_prev"].append({
            "id": mine.id, "visits_left": mine.visits_left, "visits_total": mine.visits_total,
            "ends_on": mine.ends_on.isoformat() if mine.ends_on else None,
            "starts_on": mine.starts_on.isoformat() if mine.starts_on else None, "source_batch_id": mine.source_batch_id})
        mine.visits_left, mine.visits_total, mine.ends_on, mine.starts_on = left, total, ends, starts
        mine.source_batch_id = batch_id
        mine.expiry_notified = False
        await session.flush()
        r.actions.append("обновлён абонемент (повторный импорт)")
        return True
    live = [m for m in existing if m.source_batch_id is None and effective_status(m, today) == "active"
            and set(m.section_ids) & set(sec_ids)]
    if live:
        r.warnings.append("У клиента уже есть действующий абонемент по этой секции — не тронут")
        return False
    m = Membership(profile_id=profile.id, plan_id=plan.id if plan else None, name=name, section_ids=sec_ids,
                   visits_total=total, visits_left=left, duration_days=duration, starts_on=starts, ends_on=ends,
                   status="active", source_batch_id=batch_id)
    session.add(m)
    await session.flush()
    undo["memberships"].append(m.id)
    r.actions.append("создан абонемент")
    return True


# ───────────────────────── применение и откат ─────────────────────────

async def apply_import(session: AsyncSession, parsed: Parsed, mapping: dict[str, int], *, staff_id: int | None,
                       filename: str) -> tuple[ImportBatch, ImportResult]:
    """Всё в одной транзакции: любой сбой — в базе ничего не меняется."""
    batch = ImportBatch(staff_id=staff_id, filename=filename[:200], report={}, undo={})
    session.add(batch)
    await session.flush()
    result = await run_import(session, parsed, mapping, staff_id=staff_id, batch_id=batch.id)
    batch.report = result.report()
    batch.undo = result.undo
    await session.commit()
    return batch, result


async def preview_import(session: AsyncSession, parsed: Parsed, mapping: dict[str, int]) -> ImportResult:
    try:
        return await run_import(session, parsed, mapping, staff_id=None, batch_id=None)
    finally:
        await session.rollback()  # предпросмотр ничего не сохраняет


async def last_active_batch(session: AsyncSession) -> ImportBatch | None:
    return (await session.execute(select(ImportBatch).where(ImportBatch.rolled_back_at.is_(None))
                                  .order_by(ImportBatch.id.desc()))).scalars().first()


async def rollback_batch(session: AsyncSession, batch: ImportBatch) -> dict:
    """Возвращает базу к состоянию до импорта. То, к чему клиент уже успел прикоснуться
    (посещения, платежи, вход в приложение), не удаляем — только сообщаем."""
    u = batch.undo or {}
    kept: list[str] = []
    out = {"memberships_removed": 0, "memberships_restored": 0, "profiles_removed": 0, "users_removed": 0,
           "kept": kept}
    for prev in u.get("mem_prev", []):
        m = await session.get(Membership, prev["id"])
        if m is None:
            continue
        m.visits_left, m.visits_total = prev["visits_left"], prev["visits_total"]
        m.ends_on = date.fromisoformat(prev["ends_on"]) if prev["ends_on"] else None
        m.starts_on = date.fromisoformat(prev["starts_on"]) if prev["starts_on"] else None
        m.source_batch_id = prev.get("source_batch_id")
        out["memberships_restored"] += 1
    for pr in u.get("profile_prev", []):
        p = await session.get(Profile, pr["id"])
        if p is not None:
            p.name = pr["name"]
            p.birth_date = date.fromisoformat(pr["birth_date"]) if pr["birth_date"] else None
    for nid in u.get("notes", []):
        n = await session.get(TrainerNote, nid)
        if n is not None:
            await session.delete(n)
    profile_ids = list(u.get("profiles", []))
    busy: set[int] = set()
    for pid in profile_ids:
        # «активность» — всё, что клиент/родитель/тренер успели сделать после импорта: удалить профиль с этим
        # значит молча стереть чужие данные (s14: раньше откат удалял ребёнка вместе с записями на занятия)
        for model in (Attendance, Payment, Booking, TrainerNote, AiPlan, FoodEntry):
            if (await session.execute(select(model.id).where(model.profile_id == pid).limit(1))).first():
                busy.add(pid)
                break
    for mid in u.get("memberships", []):
        m = await session.get(Membership, mid)
        if m is None:
            continue
        if m.profile_id in busy:
            m.source_batch_id = None  # остаётся обычным абонементом клиента
            kept.append(f"абонемент «{m.name}» оставлен: у клиента уже есть посещения, платежи или записи")
            continue
        await session.delete(m)
        out["memberships_removed"] += 1
    await session.flush()
    for pid in profile_ids:
        p = await session.get(Profile, pid)
        if p is None:
            continue
        user = await session.get(User, p.user_id)
        logged_in = bool(user and user.onboarded and not p.is_child)
        if pid in busy or logged_in:
            kept.append(f"клиент «{p.name or (user.phone if user else '')}» оставлен: уже пользуется приложением")
            continue
        await session.delete(p)
        out["profiles_removed"] += 1
    await session.flush()
    for uid in u.get("users", []):
        user = await session.get(User, uid)
        if user is None:
            continue
        left = (await session.execute(select(func.count()).select_from(Profile).where(Profile.user_id == uid))).scalar_one()
        if left == 0:
            await session.delete(user)
            out["users_removed"] += 1
    batch.rolled_back_at = now_utc()
    await session.commit()
    return out


# ───────────────────────── шаблон ─────────────────────────

def build_template(sections: list[str] | None = None, plans: list[str] | None = None) -> bytes:
    """Шаблон Excel: лист «Клиенты» (только шапка), «Инструкция», при наличии данных — «Справочник»
    с названиями секций и тарифов из админки."""
    wb = Workbook()
    ws = wb.active
    ws.title = "Клиенты"
    head = PatternFill("solid", fgColor="51D33A")
    keys = list(FIELDS)
    for i, k in enumerate(keys, start=1):
        c = ws.cell(row=1, column=i, value=FIELDS[k][0])
        c.font = Font(bold=True)
        c.fill = head
        c.alignment = Alignment(wrap_text=True, vertical="center")
        ws.column_dimensions[get_column_letter(i)].width = 24 if k in ("name", "note") else 18
    ws.freeze_panes = "A2"
    for col in (2, 8):  # телефоны — текстом, чтобы Excel не превращал в 7,77E+09
        for row in range(2, 1002):
            ws.cell(row=row, column=col).number_format = "@"
    for col in (3, 7):
        for row in range(2, 1002):
            ws.cell(row=row, column=col).number_format = "DD.MM.YYYY"

    info = wb.create_sheet("Инструкция")
    lines = [
        "Как заполнять лист «Клиенты» (одна строка — один человек)",
        "",
        "• Не меняйте названия колонок. Пустые колонки можно оставить пустыми.",
        "• ФИО и Телефон обязательны. Телефон: +7 777 123 45 67, 8 777 123 45 67 или 777 123 45 67.",
        "• Секция — как в админке (Бокс, ММА…). Несколько секций — через запятую.",
        "• Тариф — название тарифа из админки. Если такого нет, укажите Секцию — абонемент создастся с вашим названием.",
        "• Осталось посещений — число; для безлимитного абонемента напишите «безлимит».",
        "• Абонемент до — дата окончания ДД.ММ.ГГГГ.",
        "• Ребёнок: в колонке «Телефон родителя» укажите телефон родителя — ребёнок привяжется к его аккаунту.",
        "  Колонку «Телефон» у ребёнка можно оставить пустой.",
        "• Повторная загрузка того же файла не создаёт дублей: клиенты ищутся по телефону.",
    ]
    for i, t in enumerate(lines, start=1):
        c = info.cell(row=i, column=1, value=t)
        if i == 1:
            c.font = Font(bold=True, size=13)
    info.column_dimensions["A"].width = 110
    if sections or plans:
        ref = wb.create_sheet("Справочник")
        ref.cell(row=1, column=1, value="Секции").font = Font(bold=True)
        ref.cell(row=1, column=2, value="Тарифы").font = Font(bold=True)
        for i, s in enumerate(sections or [], start=2):
            ref.cell(row=i, column=1, value=s)
        for i, p in enumerate(plans or [], start=2):
            ref.cell(row=i, column=2, value=p)
        ref.column_dimensions["A"].width = 28
        ref.column_dimensions["B"].width = 40
    buf = io.BytesIO()
    wb.save(buf)
    return buf.getvalue()
