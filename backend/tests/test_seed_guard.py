"""s8b: демо-сид не должен случайно создать фейковых клиентов на проде."""
import asyncio
import sys

import pytest

from app import seed
from app.config import settings


def test_seed_refuses_outside_dev(monkeypatch):
    monkeypatch.setattr(settings, "app_env", "prod")
    monkeypatch.setattr(sys, "argv", ["app.seed"])
    called = []

    async def fake_seed(force=False):
        called.append(force)

    monkeypatch.setattr(seed, "seed", fake_seed)
    with pytest.raises(SystemExit):
        asyncio.run(seed.main())
    assert called == []


def test_seed_allowed_with_explicit_flag(monkeypatch):
    monkeypatch.setattr(settings, "app_env", "prod")
    monkeypatch.setattr(sys, "argv", ["app.seed", "--i-know-this-is-demo"])
    called = []

    async def fake_seed(force=False):
        called.append(force)

    monkeypatch.setattr(seed, "seed", fake_seed)
    asyncio.run(seed.main())
    assert called == [False]
