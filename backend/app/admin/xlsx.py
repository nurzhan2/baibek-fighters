"""Экспорт любой таблицы аналитики в Excel. Числа и даты пишутся типизированными ячейками —
в Excel по ним можно сразу считать и сортировать."""
import io
from datetime import date, datetime

from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill
from openpyxl.cell import WriteOnlyCell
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
    # write_only: потоковая запись — журнал на десятки тысяч строк выгружается за секунды
    wb = Workbook(write_only=True)
    head_fill = PatternFill("solid", fgColor="51D33A")
    for t in tables:
        ws = wb.create_sheet(t.title[:31].replace("/", "-").replace(":", " "))
        for i, (h, fmt) in enumerate(t.cols, start=1):
            width = max([len(h)] + [len(str(r[i - 1])) for r in t.rows[:500] if r[i - 1] is not None])
            ws.column_dimensions[get_column_letter(i)].width = min(max(width + 2, 10), 60)
        ws.freeze_panes = "A4"

        def styled(v, font=None, fill=None, number_format=None):
            c = WriteOnlyCell(ws, value=v)
            if font:
                c.font = font
            if fill:
                c.fill = fill
            if number_format:
                c.number_format = number_format
            return c

        ws.append([styled(t.title, font=Font(bold=True, size=13))])
        ws.append([subtitle])
        ws.append([styled(h, font=Font(bold=True), fill=head_fill) for h, _ in t.cols])
        fmts = [FORMATS.get(fmt) for _, fmt in t.cols]
        for row in t.rows:
            ws.append([styled(_cell(v, kind), number_format=nf) if nf and v is not None else _cell(v, kind)
                       for v, (_, kind), nf in zip(row, t.cols, fmts)])
    buf = io.BytesIO()
    wb.save(buf)
    return buf.getvalue()


def stamp(v) -> str:
    return v.strftime("%Y%m%d") if isinstance(v, date) else str(v)
