"""Аудит админки: GET всех страниц и POST форм с пустыми/невалидными значениями. Любой 5xx — баг.

Запуск: python scripts/admin_fuzz.py http://127.0.0.1:8010 [логин пароль]
"""
import re
import sys

import httpx

BASE = sys.argv[1] if len(sys.argv) > 1 else "http://127.0.0.1:8010"
LOGIN = sys.argv[2] if len(sys.argv) > 2 else "owner"
PASSWORD = sys.argv[3] if len(sys.argv) > 3 else "owner123"

c = httpx.Client(base_url=BASE, follow_redirects=False, timeout=30)
bad: list[str] = []


def csrf(html: str) -> str:
    for pat in (r'name="csrf"\s+value="([^"]+)"', r'csrf-token"\s+content="([^"]+)"', r'"csrf":\s*"([^"]+)"',
                r'value="([^"]+)"\s+name="csrf"'):
        m = re.search(pat, html)
        if m:
            return m.group(1)
    return ""


r = c.get("/admin/login")
tok = csrf(r.text)
r = c.post("/admin/login", data={"login": LOGIN, "password": PASSWORD, "csrf": tok})
assert r.status_code == 303, (r.status_code, r.text[:200])

pages = ["/admin/", "/admin/scanner", "/admin/journal", "/admin/clients", "/admin/clients?status=expiring",
         "/admin/clients?q=%27%3Cscript%3E", "/admin/clients?status=zzz", "/admin/clients?section_id=abc",
         "/admin/sections", "/admin/schedule", "/admin/plans", "/admin/trainers", "/admin/requests", "/admin/news",
         "/admin/broadcast", "/admin/settings", "/admin/staff", "/admin/payments", "/admin/audit",
         "/admin/journal?date=zzzz", "/admin/journal?date=2026-02-31", "/admin/clients/999999", "/admin/clients/abc",
         "/admin/scanner/search?q=", "/admin/scanner/search?q=%25", "/admin/scanner/today", "/admin/schedule?week=zzz",
         "/admin/payments?page=-1", "/admin/audit?page=zzz", "/admin/payments?date_from=bad"]
html = {}
for p in pages:
    r = c.get(p)
    html[p] = r.text
    flag = "!!" if r.status_code >= 500 else "  "
    print(flag, r.status_code, "GET", p)
    if r.status_code >= 500:
        bad.append(f"GET {p} -> {r.status_code}")

tok = csrf(html["/admin/"]) or csrf(html["/admin/plans"]) or csrf(html["/admin/sections"])
print("csrf:", bool(tok))


def post(path, data=None):
    d = {"csrf": tok, **(data or {})}
    r = c.post(path, data=d)
    flag = "!!" if r.status_code >= 500 else "  "
    print(flag, r.status_code, "POST", path, data)
    if r.status_code >= 500:
        bad.append(f"POST {path} {data} -> {r.status_code}")
    return r


P = {"name": "P", "section_ids": "1", "price": "1000"}
cases = [
    ("/admin/sections/save", {"name": ""}), ("/admin/sections/save", {"name": "   "}),
    ("/admin/sections/save", {"name": "T", "capacity": "-5"}), ("/admin/sections/save", {"name": "T", "capacity": "abc"}),
    ("/admin/sections/save", {"name": "T", "capacity": "99999999999999"}),
    ("/admin/sections/save", {"name": "T", "id": "999999"}), ("/admin/sections/save", {"name": "T", "trainer_ids": "999999"}),
    ("/admin/plans/save", {**P, "price": "abc"}), ("/admin/plans/save", {**P, "price": "-1"}),
    ("/admin/plans/save", {**P, "visits": "abc"}), ("/admin/plans/save", {**P, "visits": "-3"}),
    ("/admin/plans/save", {**P, "visits": "0"}), ("/admin/plans/save", {**P, "duration_days": "0"}),
    ("/admin/plans/save", {**P, "duration_days": "-30"}), ("/admin/plans/save", {**P, "duration_days": "99999999"}),
    ("/admin/plans/save", {**P, "section_ids": "999999"}), ("/admin/plans/save", {**P, "price": "99999999999999999999"}),
    ("/admin/plans/save", {**P, "id": "999999"}),
    ("/admin/trainers/save", {"name": ""}), ("/admin/trainers/save", {"name": "T", "id": "999999"}),
    ("/admin/schedule/slot/save", {}),
    ("/admin/schedule/slot/save", {"section_id": "1", "weekday": "9", "start": "25:99", "end": "x"}),
    ("/admin/schedule/slot/save", {"section_id": "1", "weekday": "1", "start_time": "12:00", "end_time": "11:00"}),
    ("/admin/schedule/slot/save", {"section_id": "999999", "weekday": "1", "start_time": "12:00", "end_time": "13:00"}),
    ("/admin/schedule/slot/999999/delete", {}), ("/admin/schedule/slot/999999/cancel", {"date": "2026-10-12"}),
    ("/admin/schedule/slot/1/cancel", {"date": "bad"}), ("/admin/schedule/slot/1/cancel", {}),
    ("/admin/schedule/slot/999999/restore", {"date": "2026-10-12"}),
    ("/admin/clients/create", {}), ("/admin/clients/create", {"phone": "abc", "name": "x"}),
    ("/admin/clients/create", {"phone": "+7701", "name": ""}), ("/admin/clients/create", {"phone": "+77011000001", "name": "dup"}),
    ("/admin/clients/create", {"phone": "+7" + "9" * 40, "name": "long"}),
    ("/admin/clients/999999/edit", {"name": "x"}), ("/admin/clients/999999/sell", {"plan_id": "1", "method": "cash"}),
    ("/admin/clients/1/sell", {"plan_id": "999999", "method": "cash"}), ("/admin/clients/1/sell", {"plan_id": "1", "method": "bitcoin"}),
    ("/admin/clients/1/sell", {"plan_id": "abc"}), ("/admin/clients/1/grant", {"visits": "-9999"}),
    ("/admin/clients/1/grant", {"visits": "abc"}), ("/admin/clients/1/grant", {"visits": "999999999999"}),
    ("/admin/clients/1/grant", {"visits": "0"}),
    ("/admin/clients/999999/checkin", {}), ("/admin/clients/1/checkin", {"section_id": "999999"}),
    ("/admin/clients/1/note", {"text": ""}), ("/admin/clients/999999/note", {"text": "x"}),
    ("/admin/memberships/999999/extend", {"days": "5"}), ("/admin/memberships/1/extend", {"days": "-500"}),
    ("/admin/memberships/1/extend", {"days": "abc"}),
    ("/admin/trials/999999/status", {"status": "done"}), ("/admin/trials/1/status", {"status": "zzz"}),
    ("/admin/news/save", {}), ("/admin/news/save", {"title": ""}), ("/admin/news/save", {"title": "t", "starts_at": "bad"}),
    ("/admin/news/save", {"title": "t", "id": "999999"}), ("/admin/news/999999/delete", {}),
    ("/admin/broadcast/send", {}), ("/admin/broadcast/send", {"title": "", "body": ""}),
    ("/admin/broadcast/send", {"title": "t", "body": "b", "target": "phones", "phones": "abc"}),
    ("/admin/broadcast/send", {"title": "t", "body": "b", "target": "section", "section_id": "999999"}),
    ("/admin/settings/save", {}), ("/admin/settings/save", {"weekly_streak_norm": "-1", "ai_daily_limit": "abc"}),
    # s9 CMS
    ("/admin/brand/save", {}), ("/admin/brand/save", {"part": "brand", "gym_name": "", "brand_accent": "zzz"}),
    ("/admin/brand/save", {"part": "contacts", "phones": "x" * 500, "geo_lat": "abc", "hours_0": "x" * 200}),
    ("/admin/brand/save", {"part": "legal", "bin": "abc", "iban": "123"}), ("/admin/brand/save", {"part": "evil"}),
    ("/admin/photos/evil/upload", {}), ("/admin/photos/qr_bg/reset", {}), ("/admin/texts/save", {"loginTitle__ru": "x" * 5000}),
    ("/admin/templates/save", {"low_visits__title": "{"}), ("/admin/belts/save", {"visits_1": "abc"}),
    ("/admin/achievements/save", {"sort_1": "abc"}), ("/admin/equipment/save", {"quantity": "abc"}),
    ("/admin/equipment/999999/delete", {}), ("/admin/rooms/save", {"name": "", "sort": "-1"}),
    ("/admin/schedule/slot/1/change", {"day": "bad"}), ("/admin/schedule/slot/1/change", {"day": "2099-01-01", "start_time": "xx"}),
    ("/admin/schedule/slot/999999/change", {"day": "2099-01-01"}),
    ("/admin/staff/save", {}), ("/admin/staff/save", {"login": "", "password": "", "role": "owner"}),
    ("/admin/staff/save", {"login": "x", "password": "1", "role": "zzz", "name": "x"}),
    ("/admin/staff/save", {"id": "999999", "login": "x", "name": "x", "role": "admin"}),
    ("/admin/scanner/manual", {"profile_id": "999999"}), ("/admin/scanner/manual", {"profile_id": "abc"}),
    ("/admin/journal/999999/delete", {}),
]
for path, data in cases:
    post(path, data)

# JSON-эндпоинт сканера
for body in ({}, {"token": ""}, {"token": "x" * 5000}, {"token": None}, []):
    r = c.post("/admin/scanner/scan", json=body, headers={"x-csrf-token": tok})
    print("!!" if r.status_code >= 500 else "  ", r.status_code, "POST scan json", str(body)[:40])
    if r.status_code >= 500:
        bad.append(f"scan json {body} -> {r.status_code}")

print("\nFAILS:", len(bad))
for b in bad:
    print(" ", b)
