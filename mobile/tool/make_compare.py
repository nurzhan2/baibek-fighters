"""docs/screens/v4/compare.html — v3 (s6, световые фоны) | v4 (s7, настоящие фото) | референс (где есть)."""
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens'))
OLD, NEW = 'v3', 'v4'
REF = {  # экран → кроп референса
    '01-login': 'sporty-login', '02-login-phone': 'sporty-login', '09-onboarding-sections': 'sporty-onboarding',
    '04-onboarding-welcome': 'sporty-onboarding', '08-onboarding-goal': 'sporty-onboarding', '11-home': 'sporty-home',
    '11b-home-chip': 'sporty-home', '13b-news': 'dunkra-feed', '13c-news-camp': 'dunkra-feed', '16-schedule': 'dunkra-games',
}
new = sorted(f for f in os.listdir(os.path.join(ROOT, NEW)) if f.endswith('.png') and f[0].isdigit())
rows = []
for f in new:
    n = f[:-4]
    old = f'<img src="../{OLD}/{f}" loading="lazy">' if os.path.exists(os.path.join(ROOT, OLD, f)) else f'<div class="none">нет в {OLD}</div>'
    ref = f'<img src="../../refs/crops/{REF[n]}.png" loading="lazy">' if n in REF else '<div class="none">—</div>'
    rows.append(f'<tr><th colspan="3">{n}</th></tr><tr><td>{old}</td><td><img src="{f}" loading="lazy"></td><td>{ref}</td></tr>')
html = f'''<!doctype html><meta charset="utf-8"><title>Baibek Fighters — {OLD} / {NEW} / референс</title>
<style>body{{background:#050505;color:#fff;font:14px Inter,sans-serif;margin:0 auto;max-width:1200px;padding:24px}}
table{{width:100%;border-collapse:collapse}}th{{padding:28px 0 8px;text-align:left;color:#51D33A;font-weight:500}}
td{{width:33%;vertical-align:top;padding:4px}}img{{width:100%;border-radius:16px}}.none{{color:#6A6A6A;padding:40px}}
h1{{font-family:Oswald,Impact,sans-serif;text-transform:uppercase}}</style>
<h1>{OLD} (s6) / {NEW} (s7, настоящие фото) / референс</h1><table><tr><th>{OLD}</th><th>{NEW}</th><th>Референс</th></tr>{''.join(rows)}</table>'''
open(os.path.join(ROOT, NEW, 'compare.html'), 'w', encoding='utf-8').write(html)
print('compare.html:', len(new), 'экранов')
