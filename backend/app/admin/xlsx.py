"""Экспорт любой таблицы аналитики в Excel. Числа и даты пишутся типизированными ячейками —
в Excel по ним можно сразу считать и сортировать."""
import io
from datetime import date, datetime

from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill
from openpyxl.utils import get_column_letter

from app.services.analytics import Table
from app.timeutil import to_local

FORMATS = {"money": '#,##0 "₸"', "pct": '0.0"%"', "float": "0.0", "int": "0", "date": "DD.MM.YYYY",
           "dt": "DD.MM.YYYY HH:MM"}


def _cell(v, fmt: str):
    if isinstance(v, datetime):
        return to_local(v).replace(tzinfo=None)  # Excel не умеет часовые пояса — пишем местное время
    if fmt == "phone" and v:
        return str(v)
    return v


def build(tables: list[Table], subtitle: str) -> bytes:
    wb = Workbook()
    wb.remove(wb.active)
    head_fill = PatternFill("solid", fgColor="51D33A")
    for t in tables:
        ws = wb.create_sheet(t.title[:31].replace("/", "-").replace(":", " "))
        ws.append([t.title])
        ws["A1"].font = Font(bold=True, size=13)
        ws.append([subtitle])
        ws.append([h for h, _ in t.cols])
        for c in ws[3]:
            c.font = Font(bold=True)
            c.fill = head_fill
        for row in t.rows:
            ws.append([_cell(v, fmt) for v, (_, fmt) in zip(row, t.cols)])
        for i, (h, fmt) in enumerate(t.cols, start=1):
            letter = get_column_letter(i)
            if fmt in FORMATS:
                for (c,) in ws.iter_rows(min_row=4, min_col=i, max_col=i):
                    c.number_format = FORMATS[fmt]
            width = max([len(h)] + [len(str(r[i - 1])) for r in t.rows[:500] if r[i - 1] is not None])
            ws.column_dimensions[letter].width = min(max(width + 2, 10), 60)
        ws.freeze_panes = "A4"
    buf = io.BytesIO()
    wb.save(buf)
    return buf.getvalue()


def stamp(v) -> str:
    return v.strftime("%Y%m%d") if isinstance(v, date) else str(v)
