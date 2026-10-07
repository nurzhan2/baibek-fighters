"""Боевой режим веб-сборки против запущенного бэкенда: вход → главная → расписание → QR → тарифы.

    flutter build web --release --dart-define=API_URL=http://127.0.0.1:8011 --output build/web_live
    python tool/live_check.py            # скриншоты → docs/screens/live-*.png
Бэкенд с сидом должен быть запущен (CORS включён по умолчанию), вход +77011000001, код 0000.
"""
import os
import subprocess
import sys
import time

from playwright.sync_api import sync_playwright

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
WEB = os.path.join(ROOT, 'build', 'web_live')
OUT = os.path.abspath(os.path.join(ROOT, '..', 'docs', 'screens'))
PORT = 8079

server = subprocess.Popen([sys.executable, '-m', 'http.server', str(PORT), '--bind', '127.0.0.1', '-d', WEB],
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(1.5)
try:
    with sync_playwright() as p:
        b = p.chromium.launch()
        ctx = b.new_context(viewport={'width': 390, 'height': 844}, device_scale_factor=2, locale='ru-RU')
        page = ctx.new_page()
        failed = []
        page.on('response', lambda r: failed.append(f'{r.status} {r.url}') if '/api/v1/' in r.url and r.status >= 400 else None)
        seen = []
        page.on('response', lambda r: seen.append(r.url.split('/api/v1')[-1]) if '/api/v1/' in r.url and r.status < 400 else None)
        page.goto(f'http://127.0.0.1:{PORT}/')
        page.wait_for_selector('flt-glass-pane', state='attached', timeout=60000)
        time.sleep(7)
        page.evaluate("document.querySelector('flt-semantics-placeholder')?.click()")
        time.sleep(0.6)
        page.get_by_role('textbox').first.click(force=True)
        page.keyboard.type('7011000001', delay=50)
        time.sleep(0.8)
        page.get_by_text('Получить код').click(force=True)
        time.sleep(2.5)
        page.keyboard.type('0000', delay=150)
        time.sleep(1)
        if page.get_by_text('Привет').count() == 0:
            page.keyboard.type('0', delay=150)
        page.get_by_text('Привет').first.wait_for(state='attached', timeout=20000)
        time.sleep(2.5)
        page.screenshot(path=os.path.join(OUT, 'live-01-home.png'))
        for route, name in (('/schedule', 'live-02-schedule'), ('/qr', 'live-03-qr'), ('/plans', 'live-04-plans'), ('/achievements', 'live-05-achievements')):
            page.evaluate(f"window.location.hash = '#{route}'")
            time.sleep(2.5)
            page.screenshot(path=os.path.join(OUT, name + '.png'))
        print('API-вызовы:', sorted(set(seen)))
        print('ошибочные ответы:', failed)
        b.close()
finally:
    server.terminate()
