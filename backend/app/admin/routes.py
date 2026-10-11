from fastapi import APIRouter, Depends
from fastapi.staticfiles import StaticFiles

from app.admin import (pages_analytics, pages_catalog, pages_clients, pages_cms, pages_content, pages_core, pages_import,
                       pages_offers, pages_security, pages_site, pages_tournaments)
from app.admin.common import BASE, verify_csrf

# CSRF-проверка на все POST внутри админки (логин исключён внутри verify_csrf)
router = APIRouter(dependencies=[Depends(verify_csrf)], include_in_schema=False)
for module in (pages_core, pages_clients, pages_catalog, pages_content, pages_cms, pages_analytics, pages_import, pages_security, pages_site,
               pages_offers, pages_tournaments):
    router.include_router(module.router)
