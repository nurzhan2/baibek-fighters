"""Скриншоты для магазинов из веб-демо клиентского приложения.

Запуск (из корня репозитория, нужен системный Python с playwright + chromium и Pillow):
    cd mobile && flutter build web --release --dart-define=DEMO=true && cd ..
    python docs/store/screenshots/make_screens.py            # все наборы
    ONLY=android-phone python docs/store/screenshots/make_screens.py   # один набор
Статический сервер поднимается сам на порту 8123 (8000 и 8010 заняты).
Результат: docs/store/screenshots/<набор>/<ru|kk>/NN-name.png, плюс play-icon-512.png.
Фича-график делает make_feature_graphic.py (использует кадры android-phone/ru).
"""
import os
import subprocess
import sys
import time
from datetime import datetime, timedelta, timezone

from PIL import Image
from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
WEB = os.path.join(ROOT, 'mobile', 'build', 'web')
PORT = 8123
BASE = f'http://127.0.0.1:{PORT}/'

# набор -> (viewport CSS-px, итоговый размер при dsf=3)
SETS = {
    'iphone-6.7': (430, 932),
    'iphone-6.5': (414, 896),
    'android-phone': (360, 640),
}
SHOTS = [
    ('01-home', '/home'),
    ('02-qr', '/qr'),
    ('03-schedule', '/schedule'),
    ('04-plans', '/plans'),
    ('05-achievements', '/achievements'),
    ('06-progress', '/progress'),
    ('07-timer', '/timer'),
    ('08-ai', '/assistant'),
]
PROGRESS_STEPS = 4
ONLY = os.environ.get('ONLY')


def helpers(page):
    def sem():
        try:
            page.evaluate("document.querySelector('flt-semantics-placeholder')?.click()")
        except Exception:
            pass
        time.sleep(0.5)

    def click(text, idx=0):
        loc = page.get_by_text(text, exact=True)
        for _ in range(12):
            if loc.count() > idx:
                break
            sem()
            time.sleep(1)
        loc.nth(idx).click(force=True, timeout=10000)
        time.sleep(1)

    def tap(x, y, wait=0.8):
        page.mouse.click(x, y)
        time.sleep(wait)

    return sem, click, tap


def login(page, sem, click):
    # вход в демо как в tool/screenshots_s9.py (онбординг пропускаем: профиль остаётся «как есть»)
    sem()
    page.get_by_role('textbox').first.click(force=True)
    page.keyboard.type('7001234567', delay=40)
    time.sleep(0.5)
    click('Получить код')
    time.sleep(2)
    field = page.get_by_role('textbox').first
    field.click(force=True)
    page.keyboard.type('000', delay=200)
    time.sleep(0.4)
    field.click(force=True)
    page.keyboard.type('0', delay=200)
    for _ in range(8):
        time.sleep(1)
        sem()
        if page.get_by_text('Пропустить').count():
            break
        page.keyboard.type('0', delay=300)
    click('Пропустить')
    time.sleep(3)


def prepare(page, sem, click, w, h):
    """Наполняет демо тем, что в нём есть штатно: покупка тарифа, отметка по QR, записи веса.

    Время браузера фиксируется на утре понедельника (Алматы, UTC+5): у расписания будут ближайшие занятия,
    а записи веса получат разные даты (форма веса пишет «сегодня», поэтому часы переводятся по неделям).
    """
    tz = timezone(timedelta(hours=5))
    today = datetime.now(tz).date()
    monday = today - timedelta(days=today.weekday())
    base = datetime(monday.year, monday.month, monday.day, 9, 0, tzinfo=tz)

    def go(route, wait=2.5):
        page.evaluate(f"window.location.hash = '#{route}'")
        time.sleep(wait)

    for weeks, minus in ((3, 0), (2, 6), (1, 5), (0, 7)):
        page.clock.set_system_time(base - timedelta(weeks=weeks))
        go('/progress')
        page.mouse.click(w - 40, 50)  # круглая «+» в шапке
        time.sleep(1.5)
        for _ in range(minus):
            page.mouse.click(57, h - 293)  # «−» у поля веса (шаг 0,1 кг), лист прижат к низу
            time.sleep(0.12)
        page.mouse.click(w // 2, h - 50)  # «Сохранить»
        time.sleep(1.5)
    page.clock.set_system_time(base + timedelta(minutes=30))
    go('/checkout/11')
    page.mouse.click(w // 2, h - 40)  # «Оплатить»
    time.sleep(4.5)
    go('/qr', 2.5)
    page.mouse.move(w // 2, h * 0.45)
    page.mouse.down()  # демо-скан: долгое нажатие на QR
    time.sleep(1.4)
    page.mouse.up()
    time.sleep(3.5)
    go('/home', 2.5)
    page.mouse.click(w // 2, h - 20)
    time.sleep(2.5)
    try:  # лист оценки тренировки — «Позже»
        page.get_by_text('Позже', exact=True).first.click(force=True, timeout=3000)
    except Exception:
        page.keyboard.press('Escape')
    time.sleep(1)


def run(p, name, size):
    w, h = size
    b = p.chromium.launch()
    ctx = b.new_context(viewport={'width': w, 'height': h}, device_scale_factor=3, locale='ru-RU', timezone_id='Asia/Almaty')
    page = ctx.new_page()
    errors = []
    page.on('pageerror', lambda e: errors.append(str(e)))
    page.goto(BASE)
    page.wait_for_selector('flt-glass-pane', state='attached', timeout=60000)
    time.sleep(6)

    sem, click, tap = helpers(page)
    login(page, sem, click)
    prepare(page, sem, click, w, h)

    def snap(lang):
        out = os.path.join(HERE, name, lang)
        os.makedirs(out, exist_ok=True)
        for fn, route in SHOTS:
            page.evaluate(f"window.location.hash = '#{route}'")
            time.sleep(3.0)
            if fn == '03-schedule':
                # в расписании выбран «сегодняшний» день с момента загрузки — выбираем понедельник (дата фиктивных часов)
                page.mouse.click(16 + (w - 32) / 14, 152)  # ячейка «пн» в полосе дат
                time.sleep(1.5)
            elif fn == '06-progress':
                page.mouse.move(w // 2, h // 2)
                for _ in range(PROGRESS_STEPS):  # колесо мыши: Flutter web не скроллит перетаскиванием мышью
                    page.mouse.wheel(0, 1200)
                    time.sleep(0.6)
                time.sleep(1.0)
            path = os.path.join(out, fn + '.png')
            page.screenshot(path=path)
            # без альфа-канала (требование сторов)
            Image.open(path).convert('RGB').save(path)
            print('shot', name, lang, fn, file=sys.stderr)

    snap('ru')
    # казахский включается в профиле; переключатель ниже первого экрана — ListView строит его при прокрутке
    page.evaluate("window.location.hash = '#/profile'")
    time.sleep(2)
    page.mouse.move(w // 2, h // 2)
    for _ in range(12):
        page.mouse.wheel(0, 500)
        time.sleep(1.0)
        sem()
        loc = page.get_by_text('Қазақша', exact=True)
        bb = loc.first.bounding_box() if loc.count() else None
        if bb and 0 < bb['y'] < h - 90:
            break
    click('Қазақша')
    time.sleep(1.5)
    snap('kk')
    print(name, 'page errors:', errors[:5], file=sys.stderr)
    b.close()


if __name__ == '__main__':
    server = subprocess.Popen([sys.executable, '-m', 'http.server', str(PORT), '--bind', '127.0.0.1', '-d', WEB],
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(1.5)
    try:
        with sync_playwright() as p:
            for n, s in SETS.items():
                if not ONLY or ONLY == n:
                    run(p, n, s)
    finally:
        server.terminate()
    # иконка Play 512×512 без прозрачности
    ic = Image.open(os.path.join(ROOT, 'mobile', 'assets', 'icon', 'icon.png')).convert('RGBA')
    bg = Image.new('RGBA', ic.size, (0, 0, 0, 255))
    bg.alpha_composite(ic)
    bg.convert('RGB').resize((512, 512), Image.LANCZOS).save(os.path.join(HERE, 'play-icon-512.png'))
