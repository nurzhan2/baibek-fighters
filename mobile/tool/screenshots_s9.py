"""Скриншоты s9 (плавающий таб-бар, «О зале», документы, тарифы) веб-демо в docs/screens/s9/.

Запуск (после `flutter build web --release --dart-define=DEMO=true`): python tool/screenshots_s9.py
Размеры: 390×844 (основной), 360×640 и 430×932 (проверка таб-бара), казахский язык.
"""
import os
import subprocess
import sys
import time

from playwright.sync_api import sync_playwright

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
WEB = os.path.join(ROOT, 'build', 'web')
OUT = os.path.abspath(os.path.join(ROOT, '..', 'docs', 'screens', 's9'))
PORT = 8077
BASE = f'http://127.0.0.1:{PORT}/'
os.makedirs(OUT, exist_ok=True)


ONLY = os.environ.get('ONLY')  # 'kk' — только казахский прогон


def run(p, size, lang, shots):
    if ONLY and ONLY != lang:
        return
    w, h = size
    ctx = p.chromium.launch().new_context(viewport={'width': w, 'height': h}, device_scale_factor=2, locale='ru-RU')
    # язык приложения хранится в shared_preferences (на вебе — localStorage)
    page = ctx.new_page()
    page.goto(BASE)
    page.wait_for_selector('flt-glass-pane', state='attached', timeout=60000)
    time.sleep(6)

    def sem():
        try:
            page.evaluate("document.querySelector('flt-semantics-placeholder')?.click()")
        except Exception:
            pass
        time.sleep(0.5)

    def click(text):
        loc = page.get_by_text(text, exact=True)
        for _ in range(12):
            if loc.count():
                break
            sem()
            time.sleep(1)
        loc.first.click(force=True, timeout=10000)
        time.sleep(1)

    sem()
    page.get_by_role('textbox').first.click(force=True)
    page.keyboard.type('7001234567', delay=40)
    time.sleep(0.5)
    click('Получить код')
    time.sleep(2)
    skip = 'Пропустить'  # язык аккаунта демо — ru; казахский включаем в профиле после входа
    # поле кода: в веб-сборке фокус теряется после 3-й цифры — тапаем по полю снова (как tool/screenshots.py)
    field = page.get_by_role('textbox').first
    field.click(force=True)
    page.keyboard.type('000', delay=200)
    time.sleep(0.4)
    field.click(force=True)
    page.keyboard.type('0', delay=200)
    for _ in range(8):
        time.sleep(1)
        sem()
        if page.get_by_text(skip).count():
            break
        page.keyboard.type('0', delay=300)
    click(skip)
    time.sleep(3)
    if lang == 'kk':
        page.evaluate("window.location.hash = '#/profile'")
        time.sleep(2)
        page.mouse.move(w // 2, h // 2)
        page.mouse.wheel(0, 1600)  # переключатель языка ниже первого экрана — ListView строит его только при прокрутке
        time.sleep(1.5)
        click('Қазақша')
        time.sleep(1.5)
    for name, route in shots:
        page.evaluate(f"window.location.hash = '#{route}'")
        time.sleep(2.2)
        page.screenshot(path=os.path.join(OUT, f'{name}.png'))
        print('shot', name, file=sys.stderr)
    ctx.browser.close()


server = subprocess.Popen([sys.executable, '-m', 'http.server', str(PORT), '--bind', '127.0.0.1', '-d', WEB],
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(1.5)
try:
    with sync_playwright() as p:
        run(p, (390, 844), 'ru', [('app-01-home-tabbar', '/home'), ('app-02-schedule', '/schedule'),
                                   ('app-03-assistant', '/assistant'), ('app-04-progress', '/progress'),
                                   ('app-05-plans', '/plans'), ('app-06-profile', '/profile'),
                                   ('app-07-about', '/about'), ('app-08-doc-rules', '/doc/rules')])
        run(p, (360, 640), 'ru', [('app-small-home', '/home'), ('app-small-schedule', '/schedule')])
        run(p, (430, 932), 'ru', [('app-large-home', '/home')])
        run(p, (360, 640), 'kk', [('app-kk-small-home', '/home'), ('app-kk-about', '/about')])
finally:
    server.terminate()
