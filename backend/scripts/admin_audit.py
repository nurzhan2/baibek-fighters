"""Динамический аудит админки в браузере (s8, расширен в s14): телефон 390×844 и десктоп 1280×800, три роли.

Проверяет: ошибки JS/консоли, 4xx/5xx у ресурсов, горизонтальную прокрутку страницы (на телефоне это баг вёрстки),
битые картинки, доступ ролей к чужим разделам. s14 — доступность и состояния:
  * тап-зоны кнопок, ссылок-кнопок, вкладок, полей ≥ 44 px на телефоне;
  * у кнопок/ссылок без текста (иконки, «×», «↑») есть aria-label или title;
  * у каждого поля ввода есть подпись (label for / вложенный label / aria-label);
  * контраст текста ≥ 4.5:1 (крупный текст ≥ 3:1) по фактическому фону;
  * пустые таблицы показывают сообщение «пусто», а не голую шапку;
  * страницы ошибок (404/403) — HTML в стиле админки, а не JSON.
Запуск: бэкенд на :8010 с сидом, затем `python scripts/admin_audit.py` (`--shots` — сохранить скрины телефона).
"""
import os
import sys

from playwright.sync_api import sync_playwright

sys.stdout.reconfigure(encoding="utf-8")

sys.stdout.reconfigure(encoding="utf-8")

BASE = os.environ.get('ADMIN_URL', 'http://127.0.0.1:8010')
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens', 's8'))
SHOTS = '--shots' in sys.argv
PAGES = ['/admin/', '/admin/scanner', '/admin/journal', '/admin/clients', '/admin/clients/1', '/admin/requests',
         '/admin/schedule', '/admin/sections', '/admin/plans', '/admin/trainers', '/admin/news', '/admin/broadcast',
         '/admin/payments', '/admin/staff', '/admin/settings', '/admin/audit',
         # s9–s13
         '/admin/brand', '/admin/brand?tab=contacts', '/admin/brand?tab=legal', '/admin/brand?tab=texts',
         '/admin/photos', '/admin/texts', '/admin/equipment', '/admin/gamification', '/admin/templates',
         '/admin/import', '/admin/analytics/money', '/admin/analytics/clients', '/admin/analytics/attendance',
         '/admin/analytics/trainers', '/admin/analytics/funnel', '/admin/analytics/control', '/admin/analytics/calls',
         '/admin/analytics/money?period=custom&start=2001-01-01&end=2001-01-02']
OWNER_ONLY = ['/admin/plans', '/admin/payments', '/admin/staff', '/admin/settings', '/admin/audit', '/admin/brand',
              '/admin/gamification', '/admin/templates']
ADMIN_UP = ['/admin/scanner', '/admin/sections', '/admin/trainers', '/admin/news', '/admin/broadcast', '/admin/requests',
            '/admin/photos', '/admin/texts', '/admin/equipment', '/admin/import']
ROLES = [('owner', 'owner123'), ('admin', 'admin123'), ('trainer1', 'trainer123')]
VIEWPORTS = {'phone': (390, 844), 'desktop': (1280, 800)}
problems = []

# Проверки доступности выполняются в странице. Возвращают список строк-проблем.
A11Y_JS = r"""
(phone) => {
  const out = [];
  const vis = el => { const r = el.getBoundingClientRect(); const s = getComputedStyle(el);
    return r.width > 0 && r.height > 0 && s.visibility !== 'hidden' && s.display !== 'none' && !el.closest('[hidden]'); };
  const name = el => (el.getAttribute('aria-label') || el.getAttribute('title') || '').trim();
  const desc = el => (el.id ? '#' + el.id : '') + '<' + el.tagName.toLowerCase() + '> «' + (el.innerText || el.value || name(el) || el.name || '').trim().slice(0, 30) + '»';
  // 1) тап-зоны (только телефон): кнопки, ссылки-кнопки, вкладки, меню, поля, флажки (через их подпись)
  if (phone) {
    const sel = 'button, .btn, input:not([type=hidden]):not([type=checkbox]):not([type=radio]):not([type=file]), select, .tabs a, .side.open a, summary, label.chk, .pager a';
    for (const el of document.querySelectorAll(sel)) {
      if (!vis(el) || el.closest('#overlay') || el.closest('.side:not(.open)')) continue;
      const r = el.getBoundingClientRect();
      if (r.height < 43.5 || (r.width < 43.5 && el.tagName !== 'INPUT')) out.push(`тап-зона ${Math.round(r.width)}×${Math.round(r.height)}: ${desc(el)}`);
    }
  }
  // 2) кнопки/ссылки без текста — нужна подпись
  for (const el of document.querySelectorAll('button, a, [role=button]')) {
    if (!vis(el)) continue;
    const text = (el.textContent || '').replace(/[\s×✕✖↑↓←→▲▼✎⋮…+−-]/g, '');
    if (!text && !name(el) && !el.querySelector('img[alt]:not([alt=""])')) out.push(`нет подписи у кнопки/ссылки: ${el.outerHTML.slice(0, 90)}`);
  }
  // 3) поля без подписи
  for (const el of document.querySelectorAll('input:not([type=hidden]):not([type=submit]):not([type=button]), select, textarea')) {
    if (!vis(el) && el.type !== 'file') continue;
    const labelled = (el.id && document.querySelector(`label[for="${CSS.escape(el.id)}"]`)) || el.closest('label') ||
      name(el) || el.getAttribute('aria-labelledby');
    if (!labelled) out.push(`поле без подписи: ${el.outerHTML.slice(0, 90)}`);
  }
  // 4) контраст текста
  const rgb = c => { const m = c.match(/rgba?\(([^)]+)\)/); if (!m) return null; const p = m[1].split(/[ ,/]+/).filter(Boolean).map(Number); return [p[0], p[1], p[2], p.length > 3 ? p[3] : 1]; };
  const lum = ([r, g, b]) => { const f = v => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); }; return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b); };
  const bgOf = el => { // первый непрозрачный фон вверх по дереву, полупрозрачные смешиваем
    const layers = []; let e = el;
    while (e) { const s = getComputedStyle(e); if (s.backgroundImage && s.backgroundImage !== 'none') return null; // градиент/фото — пропускаем
      const c = rgb(s.backgroundColor); if (c && c[3] > 0) { layers.push(c); if (c[3] >= 1) break; } e = e.parentElement; }
    let base = [0, 0, 0];
    for (const l of layers.reverse()) base = base.map((v, i) => v * (1 - l[3]) + l[i] * l[3]);
    return base; };
  const seen = new Set();
  for (const el of document.querySelectorAll('body *')) {
    if (!vis(el) || ['SCRIPT', 'STYLE', 'svg', 'path', 'CANVAS', 'OPTION'].includes(el.tagName)) continue;
    const own = [...el.childNodes].some(n => n.nodeType === 3 && n.textContent.trim());
    if (!own) continue;
    const s = getComputedStyle(el);
    if (parseFloat(s.opacity) < 1 || el.closest('[aria-hidden=true], .phone, .slotcard .ph, .cancelled, .dim, #overlay, [disabled]')) continue;
    const fg = rgb(s.color), bg = bgOf(el);
    if (!fg || !bg) continue;
    const mix = fg.slice(0, 3).map((v, i) => v * fg[3] + bg[i] * (1 - fg[3]));
    const [a, b] = [lum(mix), lum(bg)].sort((x, y) => y - x);
    const ratio = (a + 0.05) / (b + 0.05);
    const size = parseFloat(s.fontSize), bold = parseInt(s.fontWeight) >= 700;
    const need = (size >= 24 || (bold && size >= 18.66)) ? 3 : 4.5;
    if (ratio < need) { const key = s.color + '|' + bg.join(','); if (!seen.has(key)) { seen.add(key);
      out.push(`контраст ${ratio.toFixed(2)} < ${need}: «${el.innerText.trim().slice(0, 30)}» (${s.color} на rgb(${bg.map(Math.round)}), ${size}px)`); } }
  }
  // 5) пустые таблицы без сообщения
  for (const t of document.querySelectorAll('table')) {
    if (!vis(t) || t.closest('.heat')) continue;
    const body = t.tBodies.length ? [...t.tBodies].flatMap(b => [...b.rows]) : [...t.rows].slice(1);
    if (t.tHead || t.rows.length) { if (!body.length) out.push(`пустая таблица без сообщения: ${(t.closest('.card')?.querySelector('h2,h3')?.innerText || '').slice(0, 40)}`); }
  }
  return out;
}
"""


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
                base_url = url.split('?')[0]
                allowed = not ((login == 'trainer1' and (base_url in OWNER_ONLY + ADMIN_UP or '/analytics' in url))
                               or (login == 'admin' and (base_url in OWNER_ONLY or '/analytics' in url)))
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
                    for a in page.evaluate(A11Y_JS, vp_name == 'phone'):
                        problems.append(f'{tag}: {a}')
                    if SHOTS and login == 'owner' and vp_name == 'phone':
                        os.makedirs(OUT, exist_ok=True)
                        page.screenshot(path=f"{OUT}/admin-phone-{url.strip('/').replace('/', '_') or 'home'}.png", full_page=True)
                else:
                    if status < 400 and '/admin/login' not in final and not final.rstrip('/').endswith('/admin'):
                        problems.append(f'{tag}: роль {login} открыла закрытый раздел (статус {status}, url {final})')
                    elif status in (403, 404) and 'Нет доступа' not in page.content():
                        problems.append(f'{tag}: закрытый раздел без понятной страницы ошибки')
            # страницы ошибок — HTML, а не JSON
            for url, code in (('/admin/nope', 404), ('/admin/clients/999999', 404)):
                resp = page.goto(BASE + url)
                if resp.status != code or 'text/html' not in resp.headers.get('content-type', '') or 'На главную' not in page.content():
                    problems.append(f'{vp_name}/{login}{url}: страница ошибки не в стиле админки ({resp.status})')
                for a in page.evaluate(A11Y_JS, vp_name == 'phone'):
                    problems.append(f'{vp_name}/{login}{url}: {a}')
            ctx.close()
    b.close()

# одинаковые проблемы на разных ролях/страницах схлопываем, чтобы список читался
uniq = list(dict.fromkeys(problems))
print('\n'.join(uniq) or 'проблем нет')
print(f'\nвсего: {len(uniq)}')
sys.exit(1 if uniq else 0)
