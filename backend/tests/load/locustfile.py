"""Нагрузочный тест (s15): час пик в зале — 300 одновременных клиентов.
Каждый виртуальный клиент: вход по SMS-коду → главная → расписание → QR для входа; QR тут же «сканирует» ресепшен.
Запуск (сервер на 8011, база baibek_load, см. docs/LOADTEST.md):
    locust -f tests/load/locustfile.py --host http://127.0.0.1:8011 --headless -u 300 -r 30 -t 3m --csv ../logs/load
Переменные: WAIT_MIN/WAIT_MAX (пауза между действиями, с; по умолчанию 5–12 — час пик; 1–4 — стресс), STAFF_LOGIN / STAFF_PASSWORD — сотрудник для сканера (по умолчанию admin / admin123 из app.seed)."""
import itertools
import os
import random

from locust import HttpUser, between, events, task

API = "/api/v1"
_counter = itertools.count(1)
_staff_headers: dict = {}


def _phone(n: int) -> str:
    return f"+7700{n:07d}"  # синтетические номера +7 700 xxx xx xx


@events.test_start.add_listener
def _staff_login(environment, **_):
    """Один общий вход ресепшена: на пике сканируют с нескольких телефонов, но токен — один и тот же админ."""
    import requests
    r = requests.post(environment.host + f"{API}/staff/auth/login",
                      json={"login": os.getenv("STAFF_LOGIN", "admin"), "password": os.getenv("STAFF_PASSWORD", "admin123")},
                      timeout=15)
    r.raise_for_status()
    _staff_headers["Authorization"] = "Bearer " + r.json()["access_token"]


class Client(HttpUser):
    # реальный час пик: человек открыл приложение, посмотрел экран, через 5–12 с перешёл дальше (WAIT_MIN/WAIT_MAX — для стресс-прогона)
    wait_time = between(float(os.getenv("WAIT_MIN", 5)), float(os.getenv("WAIT_MAX", 12)))

    def on_start(self):
        phone = _phone(next(_counter))
        self.client.post(f"{API}/auth/otp/request", json={"phone": phone}, name="auth/otp/request")
        r = self.client.post(f"{API}/auth/otp/verify", json={"phone": phone, "code": os.getenv("OTP_CODE", "0000"),
                                                             "consent": True}, name="auth/otp/verify")
        data = r.json() if r.ok else {}
        self.h = {"Authorization": "Bearer " + data.get("access_token", "")}
        me = self.client.get(f"{API}/me", headers=self.h, name="me").json() if r.ok else {}
        self.pid = (me.get("profiles") or [{}])[0].get("id")

    @task(5)
    def home(self):
        self.client.get(f"{API}/home", headers=self.h, name="home")

    @task(4)
    def schedule(self):
        self.client.get(f"{API}/schedule", headers=self.h, name="schedule")

    @task(2)
    def memberships_and_plans(self):
        self.client.get(f"{API}/plans", headers=self.h, name="plans")
        self.client.get(f"{API}/memberships", headers=self.h, name="memberships")

    @task(1)
    def misc(self):
        self.client.get(random.choice([f"{API}/news", f"{API}/streak", f"{API}/achievements", f"{API}/leaderboard"]),
                        headers=self.h, name="news|streak|achievements|leaderboard")

    @task(3)
    def qr_and_scan(self):
        """Самый горячий сценарий: показал QR → сотрудник сканирует. Токен одноразовый, живёт 60 с."""
        r = self.client.get(f"{API}/me/qr", headers=self.h, name="me/qr")
        if not r.ok:
            return
        token = r.json().get("token")
        # 200 с ok=false (нет абонемента у синтетического клиента) — это штатный ответ сканера, не ошибка сервера
        self.client.post(f"{API}/staff/scan", json={"token": token}, headers=_staff_headers, name="staff/scan")

    # ---- s19: функции s16–s18 в том же профиле нагрузки ----
    @task(2)
    def s18_screens(self):
        """Соревнования, доска результатов, семья, подарки — новые экраны клиента."""
        self.client.get(random.choice([f"{API}/tournaments", f"{API}/results", f"{API}/family", f"{API}/gifts",
                                       f"{API}/medals"]), headers=self.h, name="s18 screens")

    @task(1)
    def promo_check(self):
        plans = self.client.get(f"{API}/plans", headers=self.h, name="plans").json().get("items") or []
        if plans:  # промокода нет — 404 штатный ответ, нам важна цена проверки
            with self.client.post(f"{API}/promo/check", json={"code": "LOADTEST", "plan_id": plans[0]["id"]},
                                  headers=self.h, name="promo/check", catch_response=True) as r:
                r.success() if r.status_code in (200, 404, 409) else r.failure(str(r.status_code))

    @task(1)
    def public_site(self):
        """Сайт зала (SSR) открывают с телефонов параллельно с приложением."""
        self.client.get(random.choice(["/", "/kk"]), name="site")
