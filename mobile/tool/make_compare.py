"""docs/screens/v3/compare.html — v2 | v3 | референс (где есть)."""
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens'))
REF = {  # экран v3 → кроп референса
    '01-login': 'sporty-login', '02-login-phone': 'sporty-login', '09-onboarding-sections': 'sporty-onboarding',
    '04-onboarding-welcome': 'sporty-onboarding', '11-home': 'sporty-home', '16-schedule': 'dunkra-games',
}
v3 = sorted(f for f in os.listdir(os.path.join(ROOT, 'v3')) if f.endswith('.png') and f[0].isdigit())
rows = []
for f in v3:
    n = f[:-4]
    old = f'<img src="../v2/{f}" loading="lazy">' if os.path.exists(os.path.join(ROOT, 'v2', f)) else '<div class="none">нет в v2</div>'
    ref = f'<img src="../../refs/crops/{REF[n]}.png" loading="lazy">' if n in REF else '<div class="none">—</div>'
    rows.append(f'<tr><th colspan="3">{n}</th></tr><tr><td>{old}</td><td><img src="{f}" loading="lazy"></td><td>{ref}</td></tr>')
html = f'''<!doctype html><meta charset="utf-8"><title>Baibek Fighters — v2 / v3 / референс</title>
<style>body{{background:#050505;color:#fff;font:14px Inter,sans-serif;margin:0 auto;max-width:1200px;padding:24px}}
table{{width:100%;border-collapse:collapse}}th{{padding:28px 0 8px;text-align:left;color:#51D33A;font-weight:500}}
td{{width:33%;vertical-align:top;padding:4px}}img{{width:100%;border-radius:16px}}.none{{color:#6A6A6A;padding:40px}}
h1{{font-family:Oswald,Impact,sans-serif;text-transform:uppercase}}</style>
<h1>v2 / v3 (s6) / референс</h1><table><tr><th>v2</th><th>v3</th><th>Референс</th></tr>{''.join(rows)}</table>'''
open(os.path.join(ROOT, 'v3', 'compare.html'), 'w', encoding='utf-8').write(html)
print('compare.html:', len(v3), 'экранов')
