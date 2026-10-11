"""Скриншоты импорта клиентов (s13) в docs/screens/s13/. Бэкенд на :8010 с dev-сидом (owner / owner123).
Загружает синтетический файл (имена «Тестов Клиент N»), снимает страницы и откатывает импорт — база остаётся чистой."""
import io
import os
import sys
from datetime import date, timedelta

from openpyxl import Workbook
from playwright.sync_api import sync_playwright

BASE = os.environ.get('ADMIN_URL', 'http://127.0.0.1:8010')
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens', 's13'))
os.makedirs(OUT, exist_ok=True)


def fake_file(path: str) -> None:
    end = (date.today() + timedelta(days=20)).strftime('%d.%m.%Y')
    wb = Workbook()
    ws = wb.active
    ws.title = 'Клиенты'
    ws.append(['ФИО', 'Телефон', 'Дата рождения', 'Секция', 'Тариф', 'Осталось посещений', 'Абонемент до',
               'Телефон родителя', 'Заметка'])
    ws.append(['Тестов Клиент 1', '8 700 000 00 01', '01.02.1990', 'Бокс', None, 5, end, None, 'после травмы'])
    ws.append(['Тестов Клиент 2', 87000000002, None, 'ММА', None, 'безлимит', end, None, None])
    ws.append(['Тестов Ребёнок 3', None, '10.05.2015', 'Бокс', None, 8, end, '+7 700 000 00 01', None])
    ws.append(['Тестов Кривой 4', '12345', None, 'Карате', None, 3, end, None, None])
    ws.append(['Тестов Клиент 1', '87000000001', None, None, None, None, None, None, None])
    wb.save(path)


def login(page):
    page.goto(BASE + '/admin/login')
    page.fill('input[name=login]', 'owner')
    page.fill('input[name=password]', 'owner123')
    page.click('button')
    page.wait_for_load_state('networkidle')


with sync_playwright() as p:
    b = p.chromium.launch()
    page = b.new_context(viewport={'width': 1280, 'height': 900}, locale='ru-RU').new_page()
    login(page)
    page.goto(BASE + '/admin/import')
    page.wait_for_load_state('networkidle')
    page.screenshot(path=f'{OUT}/import-start.png')
    tmp = os.path.join(os.environ.get('TEMP', '.'), 's13_fake.xlsx')
    fake_file(tmp)
    page.set_input_files('input[name=file]', tmp)
    page.click('text=Загрузить и проверить')
    page.wait_for_load_state('networkidle')
    page.screenshot(path=f'{OUT}/import-preview.png', full_page=True)
    page.once('dialog', lambda d: d.accept())
    page.click('text=Импортировать')
    page.wait_for_load_state('networkidle')
    page.screenshot(path=f'{OUT}/import-report.png', full_page=True)
    page.once('dialog', lambda d: d.accept())
    page.click('text=Откатить импорт')
    page.wait_for_load_state('networkidle')
    page.screenshot(path=f'{OUT}/import-rolled-back.png', full_page=True)
    phone = b.new_context(viewport={'width': 390, 'height': 844}, device_scale_factor=2, locale='ru-RU',
                          is_mobile=True).new_page()
    login(phone)
    phone.goto(BASE + '/admin/import')
    phone.wait_for_load_state('networkidle')
    phone.screenshot(path=f'{OUT}/import-start-phone.png')
    b.close()
    print('ok', file=sys.stderr)
os.remove(tmp)
