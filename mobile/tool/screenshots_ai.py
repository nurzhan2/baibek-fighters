"""Скриншоты экранов ИИ-помощника (веб-демо, 390×844) в docs/screens/ai-*.png.

Запуск (после `flutter build web --release --dart-define=DEMO=true`):
    python tool/screenshots_ai.py
Сервер поднимается сам на порту 8078. Вход — «витринным» номером +77011000001 (сразу главная).
"""
import os
import subprocess
import sys
import time

from playwright.sync_api import sync_playwright

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
WEB = os.path.join(ROOT, 'build', 'web')
OUT = os.path.abspath(os.path.join(ROOT, '..', 'docs', 'screens', 'v2'))
PORT = 8078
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
            page.screenshot(path=os.path.join(OUT, f'ai-{name}.png'))
            print('shot', name)

        def enable_semantics():
            try:
                page.evaluate("document.querySelector('flt-semantics-placeholder')?.click()")
            except Exception:
                pass
            time.sleep(0.6)

        def click_text(text, exact=True, idx=0, wait=0.9):
            loc = page.get_by_text(text, exact=exact)
            for _ in range(10):
                if loc.count() > idx:
                    break
                enable_semantics()
                time.sleep(1.0)
            loc.nth(idx).click(force=True, timeout=10000)
            time.sleep(wait)

        def goto(route, wait=1.8):
            page.evaluate(f"window.location.hash = '#{route}'")
            time.sleep(wait)

        enable_semantics()
        page.get_by_role('textbox').first.click(force=True)
        page.keyboard.type('7011000001', delay=40)
        time.sleep(0.5)
        click_text('Получить код')
        time.sleep(2)
        page.mouse.click(195, 346)
        time.sleep(0.5)
        page.keyboard.type('0000', delay=120)
        time.sleep(1)
        if page.get_by_text('Главная').count() == 0:
            page.keyboard.type('0', delay=120)
        page.get_by_text('Главная').first.wait_for(state='attached', timeout=25000)
        time.sleep(2.5)
        enable_semantics()

        # --- карточка «Калории сегодня» на главной ---
        page.mouse.move(195, 500)
        page.mouse.wheel(0, 380)
        shot('01-home-card', 1.8)
        page.mouse.wheel(0, -2000)
        time.sleep(0.5)

        # --- в Прогрессе ---
        goto('/progress', 2.0)
        shot('02-progress-card', 1.5)

        # --- помощник: дневник ---
        goto('/assistant', 2.5)
        enable_semantics()
        shot('03-diary', 2.0)
        page.mouse.move(195, 500)
        page.mouse.wheel(0, 520)
        shot('04-diary-meals', 1.0)
        page.mouse.wheel(0, -2000)
        time.sleep(0.5)

        # --- фото → распознавание → правка → сохранение ---
        click_text('Сфотографировать еду', idx=0)
        shot('05-capture-pick', 1.0)
        click_text('Попробовать на примере')
        shot('06-analyzing', 0.5)
        page.get_by_text('Проверьте результат').first.wait_for(state='attached', timeout=15000)
        enable_semantics()
        shot('07-result', 1.2)
        # правка граммов: 320 → 200
        grams = page.get_by_role('textbox').nth(1)
        grams.click(force=True)
        page.keyboard.press('Control+A')
        page.keyboard.type('200', delay=60)
        shot('08-result-edited', 0.8)
        click_text('Сохранить в дневник')
        shot('09-diary-saved', 1.5)

        # --- планы ---
        page.mouse.click(195, 82); time.sleep(1.0)
        shot('10-plans-empty', 1.2)
        click_text('Составить план', idx=0)
        shot('11-plan-generating', 0.6)
        page.get_by_text('Составить заново').first.wait_for(state='attached', timeout=20000)
        shot('12-workout-plan', 1.2)
        page.mouse.move(195, 500)
        page.mouse.wheel(0, 900)
        shot('13-plans-nutrition-cta', 1.0)
        click_text('Составить план', idx=0)
        page.get_by_text('Составить заново').nth(1).wait_for(state='attached', timeout=20000)
        page.mouse.wheel(0, 500)
        shot('14-nutrition-plan', 1.2)

        # --- чат ---
        page.mouse.wheel(0, -4000)
        page.mouse.click(310, 82); time.sleep(1.0)
        shot('15-chat-empty', 1.2)
        click_text('Как быстро сбросить 5 кг за неделю?')
        page.get_by_text('Резко сгонять вес опасно', exact=False).first.wait_for(state='attached', timeout=15000)
        shot('16-chat-answer', 1.2)

        print('console errors:', len(errors))
        for e in errors[:15]:
            print('  ', e[:300])
        b.close()


try:
    main()
finally:
    server.terminate()
