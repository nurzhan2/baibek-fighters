from app.config import settings

# тесты идут на отдельной БД baibek_test в том же контейнере
settings.database_url = settings.test_database_url
settings.scheduler_enabled = False
settings.upload_dir = "test_uploads"

import asyncio

import pytest_asyncio  # noqa: E402
from httpx import ASGITransport, AsyncClient  # noqa: E402
from sqlalchemy import text  # noqa: E402
from sqlalchemy.pool import NullPool  # noqa: E402
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine  # noqa: E402

from app import models  # noqa: E402,F401
from app.db import Base, get_session  # noqa: E402
from app.main import app  # noqa: E402

engine = create_async_engine(settings.test_database_url, poolclass=NullPool)
Session = async_sessionmaker(engine, expire_on_commit=False)


async def _create_schema():
    eng = create_async_engine(settings.test_database_url, poolclass=NullPool)
    async with eng.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)
        await conn.run_sync(Base.metadata.create_all)
    await eng.dispose()


def pytest_sessionstart(session):
    asyncio.run(_create_schema())


@pytest_asyncio.fixture(autouse=True)
async def _clean():
    from app import security
    security._used_qr.clear()  # id профилей в тестах повторяются, одинаковый токен в ту же секунду — не повтор
    yield
    async with engine.begin() as conn:
        tables = ", ".join(f'"{t.name}"' for t in Base.metadata.sorted_tables)
        await conn.execute(text(f"TRUNCATE {tables} RESTART IDENTITY CASCADE"))


async def _override():
    async with Session() as s:
        yield s


app.dependency_overrides[get_session] = _override


@pytest_asyncio.fixture
async def db():
    async with Session() as s:
        yield s


@pytest_asyncio.fixture
async def client():
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as c:
        yield c
