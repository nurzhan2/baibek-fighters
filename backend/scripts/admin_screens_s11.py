"""Скриншоты раздела «Аналитика» (s11) в docs/screens/s11/: десктоп 1280×800 и телефон 390×844.
Данные — синтетика из scripts/analytics_bench.py --keep (тестовая БД), бэкенд на ADMIN_URL, вход owner / pass1234."""
import os

from playwright.sync_api import sync_playwright

BASE = os.environ.get('ADMIN_URL', 'http://127.0.0.1:8011')
USER, PASSWORD = os.environ.get('ADMIN_LOGIN', 'owner'), os.environ.get('ADMIN_PASSWORD', 'pass1234')
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens', 's11'))
os.makedirs(OUT, exist_ok=True)
PAGES = [('dashboard', '/admin/'), ('money', '/admin/analytics/money'), ('clients', '/admin/analytics/clients?sort=ltv'),
         ('attendance', '/admin/analytics/attendance?period=custom&start=2026-01-01'),
         ('trainers', '/admin/analytics/trainers'), ('funnel', '/admin/analytics/funnel?period=custom&start=2026-06-01'),
         ('control', '/admin/analytics/control'), ('calls', '/admin/analytics/calls')]
PHONE = {'dashboard', 'money', 'clients', 'calls', 'attendance'}


def login(page):
    page.goto(BASE + '/admin/login')
    page.fill('input[name=login]', USER)
    page.fill('input[name=password]', PASSWORD)
    page.click('button')
    page.wait_for_load_state('networkidle')


with sync_playwright() as p:
    b = p.chromium.launch()
    desk = b.new_context(viewport={'width': 1280, 'height': 800}, locale='ru-RU').new_page()
    phone = b.new_context(viewport={'width': 390, 'height': 844}, device_scale_factor=2, locale='ru-RU', is_mobile=True).new_page()
    errors = []
    for pg in (desk, phone):
        pg.on('pageerror', lambda e: errors.append(str(e)))
        login(pg)
    for name, url in PAGES:
        desk.goto(BASE + url)
        desk.wait_for_load_state('networkidle')
        desk.wait_for_timeout(700)  # анимация Chart.js
        desk.screenshot(path=f'{OUT}/admin-{name}.png', full_page=True)
        if name in PHONE:
            phone.goto(BASE + url)
            phone.wait_for_load_state('networkidle')
            phone.wait_for_timeout(700)
            phone.screenshot(path=f'{OUT}/phone-{name}.png')
    b.close()
    print('JS errors:', errors or 'нет')
