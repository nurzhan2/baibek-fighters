"""Скриншоты ключевых экранов веб-демо (390×844) в docs/screens/.

Запуск (после `flutter build web --release --dart-define=DEMO=true`):
    python tool/screenshots.py
Сервер поднимается сам на порту 8077 (8000 и 8010 заняты бэкендами).
"""
import os
import subprocess
import sys
import time

from playwright.sync_api import sync_playwright

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
WEB = os.path.join(ROOT, 'build', 'web')
OUT = os.path.abspath(os.path.join(ROOT, '..', 'docs', 'screens', os.environ.get('SHOTS', 'v4')))
PORT = 8077
BASE = f'http://127.0.0.1:{PORT}/'
os.makedirs(OUT, exist_ok=True)

server = subprocess.Popen([sys.executable, '-m', 'http.server', str(PORT), '--bind', '127.0.0.1', '-d', WEB],
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(1.5)


def main():
    with sync_playwright() as p:
        b = p.chromium.launch()
        ctx = b.new_context(viewport={'width': 390, 'height': 844}, device_scale_factor=2, locale='ru-RU')
        page = ctx.new_page()
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))
        page.on('console', lambda m: errors.append(m.text + ' @ ' + str(m.location)) if m.type == 'error' else None)
        page.goto(BASE)
        page.wait_for_selector('flt-glass-pane', state='attached', timeout=60000)
        time.sleep(7)

        def shot(name, wait=1.2):
            time.sleep(wait)
            page.screenshot(path=os.path.join(OUT, f'{name}.png'))
            print('shot', name)

        def enable_semantics():
            try:
                page.evaluate("document.querySelector('flt-semantics-placeholder')?.click()")
            except Exception:
                pass
            time.sleep(0.6)

        def click_text(text, exact=True, idx=0, wait=0.8):
            # семантическое дерево Flutter web достраивается с задержкой — ждём элемент до 20 с
            loc = page.get_by_text(text, exact=exact)
            for _ in range(10):
                if loc.count() > idx:
                    break
                enable_semantics()
                time.sleep(1.0)
            loc.nth(idx).click(force=True, timeout=10000)
            time.sleep(wait)

        def goto(route, wait=1.5):
            page.evaluate(f"window.location.hash = '#{route}'")
            time.sleep(wait)

        def tap(x, y, wait=0.8):
            page.mouse.click(x, y)
            time.sleep(wait)

        enable_semantics()
        shot('01-login', 0.5)

        # --- вход: новый номер → онбординг ---
        page.get_by_role('textbox').first.click(force=True)
        page.keyboard.type('7001234567', delay=40)
        time.sleep(0.5)
        shot('02-login-phone', 0.3)
        time.sleep(0.5)
        click_text('Получить код')
        time.sleep(2)
        shot('03-login-code', 0.4)
        page.mouse.click(195, 470)
        time.sleep(0.5)
        page.keyboard.type('000', delay=200)
        time.sleep(0.4)
        page.mouse.click(195, 470)  # в веб-сборке фокус теряется после 3-й цифры — тапаем по полю снова
        time.sleep(0.4)
        page.keyboard.type('0', delay=200)
        time.sleep(1)
        for _ in range(3):
            if page.get_by_text('Далее').count() > 0:
                break
            page.keyboard.type('0', delay=300)  # веб-ввод иногда теряет нажатие (таймер повторной отправки перерисовывает поле)
            time.sleep(1.0)
        enable_semantics()
        try:
            page.get_by_text('Далее').first.wait_for(state='attached', timeout=20000)
        except Exception:
            shot('dbg', 0.1)
            raise
        time.sleep(1.0)
        enable_semantics()
        shot('04-onboarding-welcome', 0.6)
        click_text('Далее')
        page.get_by_role('textbox').first.click(force=True)
        page.keyboard.type('Ерлан Ахметов', delay=30)
        shot('05-onboarding-name', 0.6)
        for i in range(2):
            click_text('Далее')
        shot('06-onboarding-body', 0.6)
        click_text('Далее')
        click_text('Новичок')
        shot('07-onboarding-experience', 0.4)
        click_text('Далее')
        click_text('Соревнования')
        shot('08-onboarding-goal', 0.4)
        click_text('Далее')
        click_text('ММА')
        click_text('Бокс')
        shot('09-onboarding-sections', 0.4)
        click_text('Далее')
        shot('10-onboarding-finish', 1.0)
        click_text('Поехали!')
        time.sleep(3)
        enable_semantics()
        shot('11-home', 1.5)
        # чип секции переключает featured
        click_text('Бокс', idx=0)
        shot('11b-home-chip', 1.0)
        click_text('Все', idx=0)

        # прокрутка главной
        page.mouse.move(195, 500)
        page.mouse.wheel(0, 650)
        shot('12-home-scrolled', 1.0)
        page.mouse.wheel(0, 900)
        shot('13-home-news', 1.0)
        page.mouse.wheel(0, -2500)
        time.sleep(0.6)
        # новости полноэкранно
        goto('/home', 1.0)
        page.mouse.move(195, 500)
        page.mouse.wheel(0, 650)
        time.sleep(0.8)
        click_text('Открытый турнир Baibek Fighters', idx=0)
        shot('13b-news', 1.5)
        # листаем свайпом влево — так же, как пальцем
        page.mouse.move(340, 420)
        page.mouse.down()
        page.mouse.move(40, 420, steps=12)
        page.mouse.up()
        shot('13c-news-camp', 1.5)
        goto('/home', 1.2)
        page.mouse.wheel(0, -2500)
        time.sleep(0.6)

        # --- QR ---
        goto('/qr', 2.0)
        enable_semantics()
        shot('14-qr', 1.0)
        # демо-скан долгим нажатием
        page.mouse.move(195, 330)
        page.mouse.down()
        time.sleep(1.2)
        page.mouse.up()
        time.sleep(1.6)
        shot('15-qr-checked-in', 0.3)
        time.sleep(1.5)
        tap(195, 400)
        goto('/home', 1.2)
        page.mouse.click(195, 600)  # закрыть «Засчитано», если ещё висит
        time.sleep(2.0)
        shot('15b-rating-sheet', 0.3)
        click_text('Позже')

        goto('/schedule', 1.6)
        shot('16-schedule', 0.8)
        if os.environ.get('CORE_ONLY'):
            return
        click_text('Бокс', exact=True, idx=0)
        shot('17-schedule-filter', 0.8)
        click_text('Все секции')
        click_text('ММА', exact=True, idx=0)
        tap(250, 130, 0.8)  # пятница: ММА с записью
        shot('17b-schedule-mma', 0.4)
        # открыть карточку первого занятия
        page.mouse.click(200, 250)
        shot('18-class-sheet', 1.2)
        page.keyboard.press('Escape')
        time.sleep(0.5)

        goto('/plans', 1.6)
        shot('19-plans', 0.8)
        goto('/checkout/11', 1.2)
        shot('20-checkout', 0.8)
        tap(195, 580, 0.3)
        time.sleep(0.6)
        shot('21-paying', 0.2)
        time.sleep(2.4)
        shot('22-pay-success', 0.8)
        goto('/home', 1.2)

        goto('/memberships', 1.6)
        shot('23-memberships', 0.8)
        goto('/memberships/1', 1.6)
        shot('24-membership-detail', 0.8)
        click_text('Заморозить', exact=True)
        shot('25-freeze-sheet', 1.0)
        page.keyboard.press('Escape')
        goto('/history', 1.6)
        shot('26-history', 0.8)
        click_text('Оплаты')
        shot('27-payments', 0.8)

        goto('/notifications', 1.6)
        shot('28-notifications', 0.8)

        goto('/achievements', 1.6)
        shot('29-achievements', 1.0)
        click_text('Пояса')
        shot('30-belts', 1.0)
        click_text('Рейтинг')
        shot('31-leaderboard', 1.0)

        goto('/progress', 1.8)
        shot('32-progress', 1.2)
        page.mouse.move(195, 500)
        page.mouse.wheel(0, 700)
        shot('33-progress-goal', 1.0)

        goto('/timer', 1.8)
        shot('34-timer', 1.0)
        tap(195, 565, 1.0)
        time.sleep(1.5)
        shot('35-timer-running', 0.2)

        goto('/trainers', 1.6)
        shot('36-trainers', 0.8)
        goto('/trial', 1.6)
        shot('37-trial', 0.8)
        goto('/referral', 1.6)
        shot('38-referral', 0.8)
        goto('/profile', 1.8)
        shot('39-profile', 1.0)
        page.mouse.move(195, 500)
        page.mouse.wheel(0, 700)
        shot('40-profile-bottom', 1.0)
        goto('/children', 1.6)
        shot('41-children', 0.8)
        goto('/edit-profile/1', 1.6)
        shot('42-edit-profile', 0.8)

        print('console errors:', len(errors))
        for e in errors[:15]:
            print('  ', e[:300])
        b.close()


try:
    main()
finally:
    server.terminate()
