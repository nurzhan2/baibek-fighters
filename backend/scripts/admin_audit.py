"""Динамический аудит админки в браузере (s8): телефон 390×844 и десктоп 1280×800, три роли.

Проверяет: ошибки JS/консоли, 4xx/5xx у ресурсов, горизонтальную прокрутку страницы (на телефоне это баг вёрстки),
битые картинки, доступ ролей к чужим разделам. Скриншоты — docs/screens/s8/admin-*.png.
Запуск: бэкенд на :8010 с сидом, затем `python scripts/admin_audit.py`.
"""
import os
import sys

from playwright.sync_api import sync_playwright

BASE = os.environ.get('ADMIN_URL', 'http://127.0.0.1:8010')
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens', 's8'))
os.makedirs(OUT, exist_ok=True)
PAGES = ['/admin/', '/admin/scanner', '/admin/journal', '/admin/clients', '/admin/clients/1', '/admin/requests',
         '/admin/schedule', '/admin/sections', '/admin/plans', '/admin/trainers', '/admin/news', '/admin/broadcast',
         '/admin/payments', '/admin/staff', '/admin/settings', '/admin/audit']
OWNER_ONLY = ['/admin/plans', '/admin/payments', '/admin/staff', '/admin/settings', '/admin/audit']
ADMIN_UP = ['/admin/scanner', '/admin/sections', '/admin/trainers', '/admin/news', '/admin/broadcast', '/admin/requests']
ROLES = [('owner', 'owner123'), ('admin', 'admin123'), ('trainer1', 'trainer123')]
VIEWPORTS = {'phone': (390, 844), 'desktop': (1280, 800)}
problems = []


with sync_playwright() as p:
    b = p.chromium.launch()
    for vp_name, (w, h) in VIEWPORTS.items():
        for login, pw in ROLES:
            ctx = b.new_context(viewport={'width': w, 'height': h}, locale='ru-RU')
            page = ctx.new_page()
            page.goto(BASE + '/admin/login')
            page.fill('input[name=login]', login)
            page.fill('input[name=password]', pw)
            page.click('button')
            page.wait_for_load_state('networkidle')
            for url in PAGES:
                errs = []
                page.on('pageerror', lambda e, errs=errs: errs.append(f'JS: {e}'))
                page.on('console', lambda m, errs=errs: errs.append(f'console: {m.text}') if m.type == 'error' else None)
                resp = page.goto(BASE + url)
                page.wait_for_load_state('networkidle')
                status = resp.status if resp else 0
                final = page.url
                tag = f'{vp_name}/{login}{url}'
                allowed = not ((login == 'trainer1' and url in OWNER_ONLY + ADMIN_UP) or (login == 'admin' and url in OWNER_ONLY))
                if allowed:
                    if status >= 400:
                        problems.append(f'{tag}: статус {status}')
                    ov = page.evaluate('document.documentElement.scrollWidth - window.innerWidth')
                    if ov > 2 and vp_name == 'phone':
                        problems.append(f'{tag}: горизонтальная прокрутка +{ov}px')
                    broken = page.evaluate("[...document.images].filter(i => i.complete && i.naturalWidth === 0).map(i => i.src)")
                    if broken:
                        problems.append(f'{tag}: битые картинки {broken}')
                    if errs:
                        problems.append(f'{tag}: {errs[:3]}')
                    if login == 'owner' and vp_name == 'phone':
                        page.screenshot(path=f"{OUT}/admin-phone-{url.strip('/').replace('/', '_') or 'home'}.png", full_page=True)
                else:
                    if status < 400 and '/admin/login' not in final and not final.rstrip('/').endswith('/admin'):
                        problems.append(f'{tag}: роль {login} открыла закрытый раздел (статус {status}, url {final})')
            ctx.close()
    b.close()

print('\n'.join(problems) or 'проблем нет')
sys.exit(1 if problems else 0)
