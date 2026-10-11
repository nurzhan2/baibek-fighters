"""docs/screens/final/compare.html — итоговая витрина s14.

Разделы: 1) референс ↔ наш экран (веб-демо 390×844); 2) все экраны клиента в 5 конфигурациях
(360×640 / 430×932, ru / kk, шрифт ×1.3); 3) состояния (загрузка, пусто, ошибка, нет сети);
4) Baibek Staff; 5) веб-прогон (живой рендер в браузере); 6) админка и аналитика.
Запуск из mobile/: python tool/make_final_compare.py (после test/final_screens_test.dart, tool/screenshots*.py, admin_screens_final.py).
"""
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens', 'final'))
REFS = '../../refs/crops'
CONFIGS = ['360x640-ru', '430x932-ru', '360x640-kk', '430x932-kk-font130', '360x640-ru-font130']
REF = {  # экран веб-прогона → кроп референса
    '02-login-phone': 'sporty-login', '09-onboarding-sections': 'sporty-onboarding', '04-onboarding-welcome': 'sporty-onboarding',
    '11-home': 'sporty-home', '13b-news': 'dunkra-feed', '16-schedule': 'dunkra-games', '14-qr': 'sporty-login',
}


def pngs(rel):
    d = os.path.join(ROOT, rel)
    return sorted(f for f in os.listdir(d) if f.endswith('.png')) if os.path.isdir(d) else []


def img(src, w=None):
    style = f' style="width:{w}px"' if w else ''
    return f'<img src="{src}" loading="lazy"{style}>'


parts = []

# 1. референс
rows = []
for n, ref in REF.items():
    if os.path.exists(os.path.join(ROOT, 'web', n + '.png')):
        rows.append(f'<div class="pair"><div class="cap">{n}</div>{img(f"{REFS}/{ref}.png")}{img(f"web/{n}.png")}</div>')
if rows:
    parts.append('<h2>Референс ↔ Baibek Fighters</h2><p class="sub">слева кроп Sporty/Dunkra, справа наш экран (веб-демо 390×844)</p>' + ''.join(rows))

# 2. экраны × конфигурации
names = sorted({f for c in CONFIGS for f in pngs(f'app/{c}')})
if names:
    head = ''.join(f'<th>{c.replace("-font130", " · шрифт ×1.3")}</th>' for c in CONFIGS)
    body = []
    for n in names:
        cells = ''.join(f'<td>{img(f"app/{c}/{n}") if os.path.exists(os.path.join(ROOT, "app", c, n)) else "—"}</td>' for c in CONFIGS)
        body.append(f'<tr><th class="row" colspan="{len(CONFIGS)}">{n[:-4]}</th></tr><tr>{cells}</tr>')
    parts.append(f'<h2>Клиентское приложение — все экраны</h2><table><tr>{head}</tr>{"".join(body)}</table>')

# 3. состояния
st = pngs('app/states')
if st:
    parts.append('<h2>Состояния: вход, пусто, загрузка, ошибка, нет сети</h2><div class="grid">' +
                 ''.join(f'<figure>{img("app/states/" + f)}<figcaption>{f[:-4]}</figcaption></figure>' for f in st) + '</div>')

# 4. Staff
staff_dirs = sorted(d for d in os.listdir(os.path.join(ROOT, 'app')) if d.startswith('staff-')) if os.path.isdir(os.path.join(ROOT, 'app')) else []
for d in staff_dirs:
    fs = pngs(f'app/{d}')
    parts.append(f'<h2>Baibek Staff — {d[6:]}</h2><div class="grid">' +
                 ''.join(f'<figure>{img(f"app/{d}/{f}")}<figcaption>{f[:-4]}</figcaption></figure>' for f in fs) + '</div>')

# 5. веб-прогоны
for d, title in (('web', 'Веб-демо клиента (браузер, 390×844) — сквозной путь'), ('web-staff', 'Веб-демо Baibek Staff (браузер)')):
    fs = [f for f in pngs(d) if not f.startswith('compare-')]
    if fs:
        parts.append(f'<h2>{title}</h2><div class="grid">' + ''.join(f'<figure>{img(f"{d}/{f}")}<figcaption>{f[:-4]}</figcaption></figure>' for f in fs) + '</div>')

# 5б. эмулятор Android (боевая сборка APK)
em = pngs('emu')
if em:
    parts.append('<h2>Эмулятор Android — APK: иконки, сплэш, первый экран</h2><div class="grid">' + ''.join(f'<figure>{img("emu/" + f)}<figcaption>{f[:-4]}</figcaption></figure>' for f in em) + '</div>')

# 6. админка
adm = [f for f in pngs('.') if f.startswith('admin-')]
if adm:
    desk = [f for f in adm if not f.startswith('admin-phone-')]
    phone = [f for f in adm if f.startswith('admin-phone-')]
    parts.append('<h2>Админка и аналитика — десктоп 1280</h2><div class="grid wide">' +
                 ''.join(f'<figure>{img(f)}<figcaption>{f[6:-4]}</figcaption></figure>' for f in desk) + '</div>')
    parts.append('<h2>Админка — телефон 390×844</h2><div class="grid">' +
                 ''.join(f'<figure>{img(f)}<figcaption>{f[12:-4]}</figcaption></figure>' for f in phone) + '</div>')

html = f'''<!doctype html><meta charset="utf-8"><title>Baibek Fighters — финальные экраны (s14)</title>
<style>
body{{background:#000;color:#fff;font:14px Inter,system-ui,sans-serif;margin:0 auto;max-width:1500px;padding:24px}}
h1,h2{{font-family:Oswald,Impact,sans-serif;text-transform:uppercase;font-weight:700}} h2{{margin-top:56px;color:#51D33A}}
.sub{{color:#B9B9B9}} table{{border-collapse:collapse;width:100%}} th{{color:#B9B9B9;font-weight:500;text-align:left;padding:6px}}
th.row{{color:#fff;padding-top:28px;font-size:16px}} td{{vertical-align:top;padding:4px}} td img{{width:100%;border-radius:14px}}
.grid{{display:grid;grid-template-columns:repeat(auto-fill,minmax(210px,1fr));gap:14px}} .grid.wide{{grid-template-columns:repeat(auto-fill,minmax(460px,1fr))}}
figure{{margin:0}} figure img{{width:100%;border-radius:14px;border:1px solid #FFFFFF14}} figcaption{{color:#B9B9B9;font-size:12px;padding:6px 2px}}
.pair{{display:grid;grid-template-columns:1fr 1fr;gap:14px;margin-bottom:24px;align-items:start}} .pair img{{width:100%;border-radius:18px}}
.pair .cap{{grid-column:1/3;color:#fff;font-size:16px}}
</style>
<h1>Baibek Fighters — финальная сверка (s14)</h1>
<p class="sub">Экраны клиента и Staff отрисованы самим Flutter (test/final_screens_test.dart) с настоящими шрифтами и фото; веб-прогоны — Playwright по веб-демо.</p>
{"".join(parts)}'''
open(os.path.join(ROOT, 'compare.html'), 'w', encoding='utf-8').write(html)
print('compare.html готов:', len(names), 'экранов клиента,', len(st), 'состояний,', len(staff_dirs), 'наборов Staff,', len(adm), 'скринов админки')
