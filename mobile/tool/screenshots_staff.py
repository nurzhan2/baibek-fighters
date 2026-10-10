"""Скриншоты Baibek Staff (s10) из веб-демо в docs/screens/s10/.

Сборка: flutter build web --release -t lib/main_staff.dart --dart-define=DEMO=true -o build/web_staff
Запуск: python tool/screenshots_staff.py   (390×844, ×2; администратор, тренер, казахский)
"""
import os
import subprocess
import sys
import time

from playwright.sync_api import sync_playwright

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
WEB = os.path.join(ROOT, 'build', 'web_staff')
OUT = os.path.abspath(os.path.join(ROOT, '..', 'docs', 'screens', 's10'))
PORT = 8078
BASE = f'http://127.0.0.1:{PORT}/'
os.makedirs(OUT, exist_ok=True)


def session(p, login, w=390, h=844, lang='ru'):
    ctx = p.chromium.launch().new_context(viewport={'width': w, 'height': h}, device_scale_factor=2, locale='ru-RU')
    page = ctx.new_page()
    if lang == 'kk':
        # язык Staff хранится в shared_preferences → на вебе localStorage с префиксом flutter.
        page.add_init_script("localStorage.setItem('flutter.staff_lang', JSON.stringify('kk'))")
    page.goto(BASE)
    page.wait_for_selector('flt-glass-pane', state='attached', timeout=60000)
    time.sleep(6)

    def sem():
        try:
            page.evaluate("document.querySelector('flt-semantics-placeholder')?.click()")
        except Exception:
            pass
        time.sleep(0.4)

    def click(text, exact=True, last=False):
        loc = page.get_by_text(text, exact=exact)
        for _ in range(12):
            if loc.count():
                break
            sem()
            time.sleep(1)
        (loc.last if last else loc.first).click(force=True, timeout=10000)
        time.sleep(1.2)

    def shot(name, wait=1.2):
        time.sleep(wait)
        page.screenshot(path=os.path.join(OUT, f'{name}.png'))
        print('  ', name)

    def go(path, wait=2.0):
        page.evaluate(f"window.location.hash = '#{path}'")
        time.sleep(wait)

    sem()
    boxes = page.get_by_role('textbox')
    boxes.nth(0).click(force=True)
    page.keyboard.type(login, delay=40)
    boxes.nth(1).click(force=True)
    page.keyboard.type('demo', delay=40)
    time.sleep(0.5)
    return ctx, page, click, shot, go, sem


def main():
    server = subprocess.Popen([sys.executable, '-m', 'http.server', str(PORT), '--directory', WEB],
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        time.sleep(1.5)
        with sync_playwright() as p:
            print('admin')
            ctx, page, click, shot, go, sem = session(p, 'admin')
            shot('01-login', 0.3)
            page.keyboard.press('Enter')
            time.sleep(3)
            shot('02-today-admin')
            page.mouse.move(195, 500)
            page.mouse.wheel(0, 700)
            shot('03-today-cash')
            go('/scan')
            shot('04-scanner')
            click('Демо: успешный скан')
            shot('05-scan-ok', 0.6)
            time.sleep(3.5)
            click('Демо: отказ')
            shot('06-scan-denied', 0.6)
            time.sleep(3.5)
            go('/clients')
            sem()
            page.get_by_role('textbox').first.click(force=True)
            page.keyboard.type('Демо', delay=60)
            shot('07-clients-search', 1.8)
            go('/client/3')
            shot('08-client-card', 2.0)
            page.mouse.move(195, 500)
            page.mouse.wheel(0, 900)
            shot('09-client-card-history')
            go('/client/1')
            time.sleep(1.5)
            click('Отметить', exact=True)
            shot('10-manual-confirm', 1.0)
            click('Отметить', exact=True, last=True)
            shot('11-manual-ok', 0.8)
            time.sleep(3.5)
            go('/sell')
            time.sleep(1.5)
            click('Выбрать клиента')
            sem()
            page.get_by_role('textbox').first.click(force=True)
            page.keyboard.type('Демо-клиент 6', delay=60)
            time.sleep(1.8)
            click('Демо-клиент 6', last=True)
            click('Бокс · 12 занятий')
            page.mouse.move(195, 500)
            page.mouse.wheel(0, 900)
            time.sleep(0.8)
            click('Kaspi QR')
            shot('12-sale')
            click('Принять оплату', exact=False, last=True)
            shot('13-sale-confirm', 0.8)
            click('Принять оплату', exact=False, last=True)
            shot('14-receipt', 1.5)
            go('/groups')
            shot('15-groups', 1.5)
            ctx.close()

            print('trainer')
            ctx, page, click, shot, go, sem = session(p, 'trainer')
            page.keyboard.press('Enter')
            time.sleep(3)
            shot('16-today-trainer')
            go('/groups')
            shot('17-groups-trainer', 1.5)
            try:
                click('СЕЙЧАС')
            except Exception:
                page.mouse.click(195, 260)
            shot('18-roster', 1.8)
            go('/more')
            shot('19-profile-trainer')
            ctx.close()

            print('kk')
            ctx, page, click, shot, go, sem = session(p, 'admin', lang='kk')
            page.keyboard.press('Enter')
            time.sleep(3)
            shot('20-today-kk')
            go('/scan')
            click('Демо: сәтті сканер')
            shot('21-scan-ok-kk', 0.6)
            ctx.close()
    finally:
        server.terminate()


if __name__ == '__main__':
    main()
