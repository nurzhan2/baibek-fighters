"""Безопасность аккаунта: двухфакторная защита (TOTP) и сброс 2FA сотрудника владельцем."""
from fastapi import APIRouter, Depends, Form, Request
from fastapi.responses import RedirectResponse
from sqlalchemy.ext.asyncio import AsyncSession

from app.admin.common import current_staff, flash, render, require
from app.db import get_session
from app.models import Staff
from app.security import verify_password
from app.services import app_settings, ratelimit, totp
from app.services.audit import audit

router = APIRouter()


def _redir(url: str) -> RedirectResponse:
    return RedirectResponse(url, status_code=303)


@router.get("/security")
async def security_page(request: Request, staff: Staff = Depends(current_staff),
                        session: AsyncSession = Depends(get_session)):
    setup = None
    if not staff.totp_enabled:
        # секрет живёт в сессии до подтверждения кодом — в базу попадает только рабочий
        secret = request.session.get("totp_setup")
        if not secret:
            secret = request.session["totp_setup"] = totp.new_secret()
        cfg = await app_settings.get_all(session)
        uri = totp.provisioning_uri(secret, staff.login, cfg.get("gym_name") or "Baibek Fighters")
        setup = {"secret": secret, "svg": totp.qr_svg(uri)}
    return await render(request, "security.html", staff, session, active="security", setup=setup)


@router.post("/security/enable")
async def security_enable(request: Request, code: str = Form(...), staff: Staff = Depends(current_staff),
                          session: AsyncSession = Depends(get_session)):
    secret = request.session.get("totp_setup")
    key = f"2fa-setup:{staff.id}"
    if ratelimit.blocked(key, 8, 900):
        flash(request, "Слишком много попыток, подождите 15 минут", "err")
        return _redir("/admin/security")
    step = totp.verify(secret, code) if secret else None
    if step is None:
        ratelimit.hit(key, 10**6, 900)
        flash(request, "Код не подошёл. Проверьте время на телефоне и попробуйте ещё раз", "err")
        return _redir("/admin/security")
    staff.totp_secret, staff.totp_enabled, staff.totp_last_step = secret, True, step
    request.session.pop("totp_setup", None)
    audit(session, staff.id, "2fa_enable", f"staff:{staff.id}")
    await session.commit()
    flash(request, "Двухфакторная защита включена")
    return _redir("/admin/security")


@router.post("/security/disable")
async def security_disable(request: Request, code: str = Form(...), password: str = Form(...),
                           staff: Staff = Depends(current_staff), session: AsyncSession = Depends(get_session)):
    """Отключить можно только с паролем и текущим кодом — украденная сессия не снимает защиту."""
    key = f"2fa-off:{staff.id}"
    if ratelimit.blocked(key, 8, 900):
        flash(request, "Слишком много попыток, подождите 15 минут", "err")
        return _redir("/admin/security")
    step = totp.verify(staff.totp_secret or "", code, staff.totp_last_step) if staff.totp_enabled else None
    if step is None or not verify_password(password, staff.password_hash):
        ratelimit.hit(key, 10**6, 900)
        flash(request, "Неверный пароль или код", "err")
        return _redir("/admin/security")
    staff.totp_secret, staff.totp_enabled, staff.totp_last_step = None, False, 0
    audit(session, staff.id, "2fa_disable", f"staff:{staff.id}")
    await session.commit()
    flash(request, "Двухфакторная защита отключена")
    return _redir("/admin/security")


@router.post("/staff/{staff_id}/reset-2fa")
async def reset_2fa(staff_id: int, request: Request, owner: Staff = Depends(require()),
                    session: AsyncSession = Depends(get_session)):
    """Сотрудник потерял телефон: владелец сбрасывает 2FA, при следующем входе нужно настроить заново."""
    s = await session.get(Staff, staff_id)
    if s is None:
        flash(request, "Сотрудник не найден", "err")
        return _redir("/admin/staff")
    s.totp_secret, s.totp_enabled, s.totp_last_step = None, False, 0
    audit(session, owner.id, "2fa_reset", f"staff:{s.id}", s.login)
    await session.commit()
    flash(request, f"2FA сотрудника «{s.name}» сброшена")
    return _redir("/admin/staff")
