from app.config import settings


async def test_cors_preflight_for_flutter_web(client):
    """Веб-сборка мобильного приложения ходит на API с другого origin — preflight должен проходить."""
    r = await client.options(
        "/api/v1/config",
        headers={"Origin": "http://localhost:5555", "Access-Control-Request-Method": "GET",
                 "Access-Control-Request-Headers": "authorization,content-type"},
    )
    assert r.status_code == 200
    assert r.headers["access-control-allow-origin"] in ("*", "http://localhost:5555")
    assert "authorization" in r.headers["access-control-allow-headers"].lower()


async def test_cors_header_on_simple_request(client):
    r = await client.get("/api/v1/config", headers={"Origin": "http://localhost:5555"})
    assert r.status_code == 200
    assert r.headers["access-control-allow-origin"] in ("*", "http://localhost:5555")


def test_cors_origin_list_parsing():
    assert settings.cors_origin_list  # по умолчанию «*»
