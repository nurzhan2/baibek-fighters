"""Импорт клиентов из Excel/CSV: загрузка → предпросмотр с ошибками и сопоставлением колонок → применение → откат."""
import re
import secrets
from pathlib import Path

from fastapi import APIRouter, Depends, File, HTTPException, Request, UploadFile
from fastapi.responses import RedirectResponse, Response
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import flash, render, require
from app.db import get_session
from app.models import ImportBatch, Plan, Section, Staff
from app.services import client_import as ci
from app.services.audit import audit
from app.services.uploads import upload_root

router = APIRouter()
SHOW_ROWS = 500
TOKEN_RE = re.compile(r"[0-9a-f]{32}")


def _draft_paths(token: str) -> tuple[Path, Path]:
    if not TOKEN_RE.fullmatch(token):
        raise HTTPException(404)
    folder = upload_root() / "imports"
    folder.mkdir(parents=True, exist_ok=True)
    return folder / f"{token}.bin", folder / f"{token}.name"


STALE = "Черновик импорта устарел или уже применён — проверьте список импортов ниже или загрузите файл заново"


def _load_draft(token: str, data_p: Path | None = None) -> tuple[ci.Parsed, str]:
    draft_p, name_p = _draft_paths(token)
    data_p = data_p or draft_p
    if not data_p.exists():
        # ImportFileError, а не 404: сотрудник видит плашку на странице импорта, а не JSON
        raise ci.ImportFileError(STALE)
    name = name_p.read_text(encoding="utf-8") if name_p.exists() else "import"
    return ci.parse_file(data_p.read_bytes(), name), name


def _mapping_from_form(form, parsed: ci.Parsed) -> dict[str, int]:
    if not any(k.startswith("map_") for k in form.keys()):
        return ci.auto_mapping(parsed.headers)
    out = {}
    for key in ci.FIELDS:
        v = str(form.get(f"map_{key}", "")).strip()
        if v.isdigit() and int(v) < len(parsed.headers):
            out[key] = int(v)
    return out


def _mapping_problem(mapping: dict[str, int]) -> str:
    if "name" not in mapping:
        return "Укажите, в какой колонке ФИО"
    if "phone" not in mapping and "parent_phone" not in mapping:
        return "Укажите, в какой колонке телефон"
    if len(set(mapping.values())) != len(mapping):
        return "Одна и та же колонка выбрана для двух полей"
    return ""


@router.get("/import")
async def import_page(request: Request, staff: Staff = Depends(require("admin")),
                      session: AsyncSession = Depends(get_session)):
    batches = (await session.execute(select(ImportBatch).order_by(ImportBatch.id.desc()).limit(20))).scalars().all()
    last = await ci.last_active_batch(session)
    return await render(request, "import.html", staff, session, active="import", batches=batches,
                        last_id=last.id if last else None)


@router.get("/import/template")
async def import_template(staff: Staff = Depends(require("admin")), session: AsyncSession = Depends(get_session)):
    secs = (await session.execute(
        select(Section).where(Section.active.is_(True)).order_by(Section.sort, Section.id))).scalars().all()
    plans = (await session.execute(
        select(Plan).where(Plan.active.is_(True)).order_by(Plan.sort, Plan.id))).scalars().all()
    data = ci.build_template([s.name for s in secs], [p.name for p in plans])
    return Response(data, media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                    headers={"Content-Disposition": 'attachment; filename="import_template.xlsx"'})


@router.post("/import/upload")
async def import_upload(request: Request, file: UploadFile = File(...), staff: Staff = Depends(require("admin"))):
    data = await file.read(ci.MAX_BYTES + 1)
    try:
        ci.parse_file(data, file.filename or "")
    except ci.ImportFileError as e:
        flash(request, str(e), "err")
        return RedirectResponse("/admin/import", status_code=303)
    token = secrets.token_hex(16)
    data_p, name_p = _draft_paths(token)
    data_p.write_bytes(data)
    name_p.write_text((file.filename or "import")[:200], encoding="utf-8")
    return RedirectResponse(f"/admin/import/preview/{token}", status_code=303)


async def _preview(request: Request, token: str, staff: Staff, session: AsyncSession, from_form: bool):
    try:
        parsed, name = _load_draft(token)
    except ci.ImportFileError as e:
        flash(request, str(e), "err")
        return RedirectResponse("/admin/import", status_code=303)
    mapping = _mapping_from_form(await request.form(), parsed) if from_form else ci.auto_mapping(parsed.headers)
    problem = _mapping_problem(mapping)
    result = None if problem else await ci.preview_import(session, parsed, mapping)
    if result is not None:
        await session.refresh(staff)  # откат предпросмотра сбросил состояние объектов сессии
    return await render(
        request, "import_preview.html", staff, session, active="import", token=token, filename=name,
        headers=parsed.headers, mapping=mapping, fields=ci.FIELD_LABELS, problem=problem,
        result=result, counts=result.counts() if result else None,
        rows=(result.rows[:SHOW_ROWS] if result else []),
        hidden=max(0, len(result.rows) - SHOW_ROWS) if result else 0)


@router.get("/import/preview/{token}")
async def import_preview_get(request: Request, token: str, staff: Staff = Depends(require("admin")),
                             session: AsyncSession = Depends(get_session)):
    return await _preview(request, token, staff, session, False)


@router.post("/import/preview/{token}")
async def import_preview_post(request: Request, token: str, staff: Staff = Depends(require("admin")),
                              session: AsyncSession = Depends(get_session)):
    return await _preview(request, token, staff, session, True)


@router.post("/import/apply/{token}")
async def import_apply(request: Request, token: str, staff: Staff = Depends(require("admin")),
                       session: AsyncSession = Depends(get_session)):
    data_p, name_p = _draft_paths(token)
    claim = data_p.with_suffix(".applying")
    try:
        # двойной клик «Применить» / две вкладки: черновик забирает только первый запрос (rename атомарен),
        # второй получает понятное сообщение, а не второй импорт того же файла
        data_p.rename(claim)
    except FileNotFoundError:
        flash(request, STALE, "err")
        return RedirectResponse("/admin/import", status_code=303)
    done = False
    try:
        try:
            parsed, name = _load_draft(token, claim)
        except ci.ImportFileError as e:
            flash(request, str(e), "err")
            return RedirectResponse("/admin/import", status_code=303)
        mapping = _mapping_from_form(await request.form(), parsed)
        problem = _mapping_problem(mapping)
        if problem:
            flash(request, problem, "err")
            return RedirectResponse(f"/admin/import/preview/{token}", status_code=303)
        batch, result = await ci.apply_import(session, parsed, mapping, staff_id=staff.id, filename=name)
        c = result.counts()
        audit(session, staff.id, "import_clients", f"batch:{batch.id}",
              f"{name}: создано {c['create']}, обновлено {c['update']}, пропущено {c['skip']}, ошибок {c['error']}")
        await session.commit()
        done = True
    finally:
        if done:
            claim.unlink(missing_ok=True)
            name_p.unlink(missing_ok=True)
        elif claim.exists():
            claim.rename(data_p)  # не применили (ошибка сопоставления/сбой) — черновик остаётся для исправления
    flash(request, f"Импорт выполнен: создано {c['create']}, обновлено {c['update']}, "
                   f"пропущено {c['skip']}, с ошибками {c['error']}")
    return RedirectResponse(f"/admin/import/batch/{batch.id}", status_code=303)


@router.get("/import/batch/{batch_id}")
async def import_batch(request: Request, batch_id: int, staff: Staff = Depends(require("admin")),
                       session: AsyncSession = Depends(get_session)):
    batch = await session.get(ImportBatch, batch_id)
    if batch is None:
        raise HTTPException(404, detail={"code": "not_found", "message": "Импорт не найден"})
    last = await ci.last_active_batch(session)
    return await render(request, "import_batch.html", staff, session, active="import", batch=batch,
                        report=batch.report or {}, can_rollback=bool(last and last.id == batch.id))


@router.post("/import/batch/{batch_id}/rollback")
async def import_rollback(request: Request, batch_id: int, staff: Staff = Depends(require("admin")),
                          session: AsyncSession = Depends(get_session)):
    batch = await session.get(ImportBatch, batch_id)
    last = await ci.last_active_batch(session)
    if batch is None or batch.rolled_back_at is not None or last is None or last.id != batch.id:
        flash(request, "Откатить можно только последний не отменённый импорт", "err")
        return RedirectResponse("/admin/import", status_code=303)
    out = await ci.rollback_batch(session, batch)
    audit(session, staff.id, "import_rollback", f"batch:{batch.id}",
          f"удалено абонементов {out['memberships_removed']}, клиентов {out['profiles_removed']}")
    await session.commit()
    msg = (f"Импорт отменён: удалено клиентов {out['profiles_removed']}, абонементов {out['memberships_removed']}, "
           f"возвращено прежних значений {out['memberships_restored']}")
    if out["kept"]:
        msg += ". Оставлено: " + "; ".join(out["kept"][:5])
    flash(request, msg)
    return RedirectResponse(f"/admin/import/batch/{batch.id}", status_code=303)
