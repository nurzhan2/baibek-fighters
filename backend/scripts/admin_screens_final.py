"""Финальные скрины всех страниц админки (s14) в docs/screens/final/: admin-<page>.png (десктоп 1280) и
admin-phone-<page>.png (390×844). Бэкенд на :8010 с dev-сидом (owner / owner123).
Импорт снимается до применения: синтетический файл («Тестов Клиент N») только загружается в предпросмотр."""
import os
import sys
from datetime import date, timedelta

from openpyxl import Workbook
from playwright.sync_api import sync_playwright

sys.stdout.reconfigure(encoding="utf-8")
BASE = os.environ.get('ADMIN_URL', 'http://127.0.0.1:8010')
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens', 'final'))
os.makedirs(OUT, exist_ok=True)

PAGES = [
    ('dashboard', '/admin/'), ('scanner', '/admin/scanner'), ('clients', '/admin/clients'),
    ('client', '/admin/clients/1'), ('requests', '/admin/requests'), ('schedule', '/admin/schedule'),
    ('journal', '/admin/journal'), ('broadcast', '/admin/broadcast'), ('sections', '/admin/sections'),
    ('trainers', '/admin/trainers'), ('plans', '/admin/plans'), ('news', '/admin/news'), ('photos', '/admin/photos'),
    ('texts', '/admin/texts'), ('equipment', '/admin/equipment'), ('brand', '/admin/brand'),
    ('brand-contacts', '/admin/brand?tab=contacts'), ('brand-legal', '/admin/brand?tab=legal'),
    ('brand-texts', '/admin/brand?tab=texts'), ('gamification', '/admin/gamification'),
    ('templates', '/admin/templates'), ('payments', '/admin/payments'), ('staff', '/admin/staff'),
    ('settings', '/admin/settings'), ('audit', '/admin/audit'),
    ('analytics-money', '/admin/analytics/money'), ('analytics-clients', '/admin/analytics/clients'),
    ('analytics-attendance', '/admin/analytics/attendance'), ('analytics-trainers', '/admin/analytics/trainers'),
    ('analytics-funnel', '/admin/analytics/funnel'), ('analytics-control', '/admin/analytics/control'),
    ('analytics-calls', '/admin/analytics/calls'),
    ('analytics-empty', '/admin/analytics/money?period=custom&start=2001-01-01&end=2001-01-02'),
    ('import', '/admin/import'), ('error-404', '/admin/clients/999999'),
]


def fake_file(path: str) -> None:
    end = (date.today() + timedelta(days=20)).strftime('%d.%m.%Y')
    wb = Workbook()
    ws = wb.active
    ws.title = 'Клиенты'
    ws.append(['ФИО', 'Телефон', 'Дата рождения', 'Секция', 'Тариф', 'Осталось посещений', 'Абонемент до',
               'Телефон родителя', 'Заметка'])
    ws.append(['Тестов Клиент 1', '8 700 000 00 01', '01.02.1990', 'Бокс', None, 5, end, None, None])
    ws.append(['Тестов Ребёнок 2', None, '10.05.2015', 'Бокс', None, 8, end, '+7 700 000 00 01', None])
    ws.append(['Тестов Кривой 3', '12345', None, 'Карате', None, 3, '01.01.2205', None, None])
    wb.save(path)


def login(page, user='owner', pw='owner123'):
    page.goto(BASE + '/admin/login')
    page.fill('input[name=login]', user)
    page.fill('input[name=password]', pw)
    page.click('button')
    page.wait_for_load_state('networkidle')


with sync_playwright() as p:
    b = p.chromium.launch()
    for prefix, vp in (('admin', {'width': 1280, 'height': 900}), ('admin-phone', {'width': 390, 'height': 844})):
        ctx = b.new_context(viewport=vp, locale='ru-RU', device_scale_factor=1 if prefix == 'admin' else 2)
        page = ctx.new_page()
        page.goto(BASE + '/admin/login')
        page.wait_for_load_state('networkidle')
        page.screenshot(path=f'{OUT}/{prefix}-login.png')
        login(page)
        for name, url in PAGES:
            page.goto(BASE + url)
            page.wait_for_load_state('networkidle')
            page.wait_for_timeout(400)  # графики Chart.js дорисовываются анимацией
            page.screenshot(path=f'{OUT}/{prefix}-{name}.png', full_page=True)
        tmp = os.path.join(os.environ.get('TEMP', '.'), 's14_fake.xlsx')
        fake_file(tmp)
        page.goto(BASE + '/admin/import')
        page.set_input_files('input[name=file]', tmp)
        page.click('text=Загрузить и проверить')
        page.wait_for_load_state('networkidle')
        page.screenshot(path=f'{OUT}/{prefix}-import-preview.png', full_page=True)
        if prefix == 'admin-phone':  # меню на телефоне
            page.goto(BASE + '/admin/')
            page.click('.top button')
            page.wait_for_timeout(300)
            page.screenshot(path=f'{OUT}/{prefix}-menu.png')
        ctx.close()
    # роль администратора: закрытый раздел — понятная страница
    ctx = b.new_context(viewport={'width': 1280, 'height': 900}, locale='ru-RU')
    page = ctx.new_page()
    login(page, 'admin', 'admin123')
    page.goto(BASE + '/admin/analytics/money')
    page.screenshot(path=f'{OUT}/admin-error-403.png', full_page=True)
    b.close()
print('готово:', len([f for f in os.listdir(OUT) if f.startswith('admin')]), 'файлов в', OUT)
