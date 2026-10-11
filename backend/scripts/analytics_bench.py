r"""Нагрузочный стенд аналитики (s11): заполняет ТЕСТОВУЮ БД синтетикой (5 000 клиентов / 100 000 посещений)
и замеряет каждую вкладку. Запуск: .venv\Scripts\python -m scripts.analytics_bench [--keep]
--keep — оставить данные (для скриншотов: uvicorn с DATABASE_URL = TEST_DATABASE_URL)."""
import asyncio
import sys
import time

from sqlalchemy import text
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from app.config import settings
from app.db import Base
from app import models  # noqa: F401
from app.services import analytics as an
from tests.loadgen import generate


async def main(keep: bool, visits: int) -> None:
    eng = create_async_engine(settings.test_database_url)
    async with eng.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)
        await conn.run_sync(Base.metadata.create_all)
    S = async_sessionmaker(eng, expire_on_commit=False)
    async with S() as s:
        t = time.perf_counter()
        print("генерация:", await generate(s, visits=visits), f"{time.perf_counter() - t:.1f} с")
        for period, start in (("month", None), ("custom", an.local_today().replace(year=2000))):
            f = await an.make_filters(s, period, start)
            for name, fn in (("money", an.money), ("clients", an.client_kpis), ("clients_table", an.clients_table),
                             ("attendance", an.attendance), ("trainers", an.trainers), ("funnel", an.funnel),
                             ("suspicious", an.suspicious), ("audit", an.audit_table), ("calls", an.calls)):
                t = time.perf_counter()
                await fn(s, f)
                print(f"{period:7} {name:14} {time.perf_counter() - t:.2f} с")
    if not keep:
        async with eng.begin() as conn:
            await conn.run_sync(Base.metadata.drop_all)
            await conn.run_sync(Base.metadata.create_all)
    await eng.dispose()


if __name__ == "__main__":
    # --visits=N: для скриншотов реалистичнее ~15 000 (100 000 на 22 занятия в неделю — это 600 % загрузки)
    n = next((int(a.split("=")[1]) for a in sys.argv if a.startswith("--visits=")), 100_000)
    asyncio.run(main("--keep" in sys.argv, n))
