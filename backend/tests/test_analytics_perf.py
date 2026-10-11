"""Производительность аналитики (s11): 5 000 клиентов и 100 000 посещений в тестовой БД.
Каждая вкладка и экспорт должны укладываться в пару секунд — значит, всё агрегируется в SQL,
а не тянется в память."""
import time

import pytest

from tests.loadgen import generate
from tests.test_admin import admin_login

LIMIT_S = 5.0  # с запасом на медленный CI; на локальной машине вкладка — 0,1–1 с
EXPORT_LIMIT_S = 10.0  # выгрузка всего журнала (20 000 строк) в xlsx — 1,5–4 с


@pytest.mark.slow
async def test_analytics_on_100k_visits(client, db):
    t0 = time.perf_counter()
    stats = await generate(db, clients=5000, visits=100_000)
    gen_s = time.perf_counter() - t0
    assert stats == {"profiles": 5000, "attendances": 100_000}
    await admin_login(client, "owner")
    timings = {}
    for tab in ("money", "clients", "attendance", "trainers", "funnel", "control", "calls"):
        for q in ("?period=month", "?period=custom&start=2000-01-01"):  # месяц и «за всё время» (обрежется до 3 лет)
            t = time.perf_counter()
            r = await client.get(f"/admin/analytics/{tab}{q}")
            timings[f"{tab}{q}"] = round(time.perf_counter() - t, 2)
            assert r.status_code == 200
    for url in ("/admin/", "/admin/?days=90", "/admin/analytics/clients/export?period=custom&start=2000-01-01",
                "/admin/analytics/control/export?period=custom&start=2000-01-01&table=audit"):
        t = time.perf_counter()
        r = await client.get(url)
        timings[url] = round(time.perf_counter() - t, 2)
        assert r.status_code == 200
    print(f"\nгенерация: {gen_s:.1f} с; время страниц: {timings}")
    slow = {k: v for k, v in timings.items() if v > (EXPORT_LIMIT_S if "/export" in k else LIMIT_S)}
    assert not slow, slow
