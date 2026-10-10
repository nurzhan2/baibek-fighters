"""Скриншоты CMS-разделов админки (s9) в docs/screens/s9/: десктоп 1280×800 и телефон 390×844.
Бэкенд должен работать на :8010 с dev-сидом (owner / owner123)."""
import os
import sys

from playwright.sync_api import sync_playwright

BASE = os.environ.get('ADMIN_URL', 'http://127.0.0.1:8010')
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens', 's9'))
os.makedirs(OUT, exist_ok=True)
PAGES = [('brand', '/admin/brand'), ('brand-contacts', '/admin/brand?tab=contacts'), ('brand-legal', '/admin/brand?tab=legal'),
         ('brand-texts', '/admin/brand?tab=texts'), ('photos', '/admin/photos'), ('texts', '/admin/texts'),
         ('sections', '/admin/sections'), ('trainers', '/admin/trainers'), ('plans', '/admin/plans'), ('news', '/admin/news'),
         ('schedule', '/admin/schedule'), ('equipment', '/admin/equipment'), ('gamification', '/admin/gamification'),
         ('templates', '/admin/templates'), ('staff', '/admin/staff')]
PHONE = {'brand', 'photos', 'schedule'}


def login(page):
    page.goto(BASE + '/admin/login')
    page.fill('input[name=login]', 'owner')
    page.fill('input[name=password]', 'owner123')
    page.click('button')
    page.wait_for_load_state('networkidle')


with sync_playwright() as p:
    b = p.chromium.launch()
    desk = b.new_context(viewport={'width': 1280, 'height': 800}, locale='ru-RU').new_page()
    phone = b.new_context(viewport={'width': 390, 'height': 844}, device_scale_factor=2, locale='ru-RU', is_mobile=True).new_page()
    login(desk)
    login(phone)
    for name, url in PAGES:
        desk.goto(BASE + url)
        desk.wait_for_load_state('networkidle')
        if name in ('sections', 'plans', 'news', 'trainers'):
            desk.locator('details summary').first.click()  # раскрыть форму первой записи
        desk.screenshot(path=f'{OUT}/admin-{name}.png', full_page=name in ('photos', 'templates'))
        if name in PHONE:
            phone.goto(BASE + url)
            phone.wait_for_load_state('networkidle')
            phone.screenshot(path=f'{OUT}/admin-{name}-phone.png')
        print('shot', name, file=sys.stderr)
    b.close()
