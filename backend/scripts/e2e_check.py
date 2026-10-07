"""Сквозная проверка на живом сервере: клиент покупает абонемент → получает QR →
администратор «сканирует» токен в эндпоинт сканера → посещение списано.
Запуск: python scripts/e2e_check.py [http://localhost:8000]"""
import re
import sys

import httpx

BASE = sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8000"
PHONE = "+77019998877"


def main() -> int:
    api = httpx.Client(base_url=BASE + "/api/v1", timeout=20)
    api.post("/auth/otp/request", json={"phone": PHONE}).raise_for_status()
    tokens = api.post("/auth/otp/verify", json={"phone": PHONE, "code": "0000"}).json()
    h = {"Authorization": "Bearer " + tokens["access_token"]}
    plans = api.get("/plans", headers=h).json()["items"]
    plan = next(p for p in plans if len(p["section_ids"]) == 1)
    buy = api.post("/payments", json={"plan_id": plan["id"]}, headers=h).json()
    before = buy["membership"]["visits_left"]
    print("куплен абонемент:", buy["membership"]["name"], "посещений:", before)

    qr = api.get("/me/qr", headers=h).json()
    print("QR-токен:", qr["token"][:30] + "…", "ttl", qr["ttl_seconds"])

    admin = httpx.Client(base_url=BASE, timeout=20, follow_redirects=True)
    page = admin.post("/admin/login", data={"login": "admin", "password": "admin123"})
    assert "Сканер" in page.text, "не удалось войти в админку"
    csrf = re.search(r'name="csrf" value="([^"]+)"', page.text).group(1)
    res = admin.post("/admin/scanner/scan", json={"token": qr["token"]},
                     headers={"x-csrf-token": csrf, "x-requested-with": "fetch"}).json()
    print("ответ сканера:", res["code"], res["message"])
    assert res["ok"] or res["code"] == "choose_section", res
    if res["code"] == "choose_section":
        sid = res["options"][0]["section_id"]
        res = admin.post("/admin/scanner/scan", json={"token": qr["token"], "section_id": sid},
                         headers={"x-csrf-token": csrf, "x-requested-with": "fetch"}).json()
    assert res["ok"], res
    assert res["membership"]["visits_left"] == before - 1, "посещение не списано"

    again = admin.post("/admin/scanner/scan", json={"token": qr["token"], "section_id": res["section"]["id"]},
                       headers={"x-csrf-token": csrf, "x-requested-with": "fetch"}).json()
    assert again["code"] == "already_checked_in", again
    home = api.get("/home", headers=h).json()
    assert home["membership"]["visits_left"] == before - 1 and home["streak"]["current"] >= 1
    print("OK: посещение списано, повторная отметка заблокирована, стрик", home["streak"]["current"])

    # все страницы админки открываются
    owner = httpx.Client(base_url=BASE, timeout=30, follow_redirects=True)
    owner.post("/admin/login", data={"login": "owner", "password": "owner123"})
    for path in ["/admin/", "/admin/scanner", "/admin/clients", "/admin/clients/1", "/admin/requests",
                 "/admin/schedule", "/admin/journal", "/admin/sections", "/admin/plans", "/admin/trainers",
                 "/admin/news", "/admin/broadcast", "/admin/payments", "/admin/staff", "/admin/settings",
                 "/admin/audit"]:
        r = owner.get(path)
        print(r.status_code, path)
        assert r.status_code == 200, path
    return 0


if __name__ == "__main__":
    sys.exit(main())
