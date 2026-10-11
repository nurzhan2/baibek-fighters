from sqlalchemy.ext.asyncio import AsyncSession

from app.models import AuditLog


def audit(session: AsyncSession, staff_id: int | None, action: str, target: str = "", details: str = "",
          source: str = "admin") -> None:
    """source: admin — веб-админка, staff_app — приложение Baibek Staff."""
    session.add(AuditLog(staff_id=staff_id, action=action, target=target, details=details[:2000], source=source))
    from app.services.tg_events import on_audit  # лениво: tg_events тянет аналитику
    on_audit(session, staff_id, action, target, details)
