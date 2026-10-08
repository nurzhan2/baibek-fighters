"""Скриншоты админки (1280×800) в docs/screens/v3/admin-*.png. Бэкенд должен работать на :8010 с сидом (owner / owner123)."""
import os
import sys

from playwright.sync_api import sync_playwright

BASE = os.environ.get('ADMIN_URL', 'http://127.0.0.1:8010')
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens', 'v3'))
PAGES = [('login', None), ('dashboard', '/admin'), ('clients', '/admin/clients'), ('schedule', '/admin/schedule'),
         ('plans', '/admin/plans'), ('journal', '/admin/journal'), ('news', '/admin/news'), ('scanner', '/admin/scanner')]

with sync_playwright() as p:
    b = p.chromium.launch()
    page = b.new_context(viewport={'width': 1280, 'height': 800}, locale='ru-RU').new_page()
    page.goto(BASE + '/admin/login')
    page.screenshot(path=f'{OUT}/admin-login.png')
    page.fill('input[name=login]', 'owner')
    page.fill('input[name=password]', 'owner123')
    page.click('button')
    page.wait_for_load_state('networkidle')
    for name, url in PAGES[1:]:
        page.goto(BASE + url)
        page.wait_for_load_state('networkidle')
        page.screenshot(path=f'{OUT}/admin-{name}.png')
        print('shot', name, file=sys.stderr)
    b.close()
