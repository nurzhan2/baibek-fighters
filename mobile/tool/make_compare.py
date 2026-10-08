"""docs/screens/compare.html — до (docs/screens/*.png) и после (docs/screens/v2/*.png) в две колонки."""
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'docs', 'screens'))
v2 = sorted(f for f in os.listdir(os.path.join(ROOT, 'v2')) if f.endswith('.png'))
rows = []
for f in v2:
    before = os.path.exists(os.path.join(ROOT, f))
    left = f'<img src="{f}" loading="lazy">' if before else '<div class="none">нет в v1</div>'
    rows.append(f'<tr><th colspan="2">{f[:-4]}</th></tr><tr><td>{left}</td><td><img src="v2/{f}" loading="lazy"></td></tr>')
html = f'''<!doctype html><meta charset="utf-8"><title>Baibek Fighters — до / после</title>
<style>body{{background:#050505;color:#fff;font:14px Inter,sans-serif;margin:0 auto;max-width:900px;padding:24px}}
table{{width:100%;border-collapse:collapse}}th{{padding:28px 0 8px;text-align:left;color:#C6F432}}
td{{width:50%;vertical-align:top;padding:4px}}img{{width:100%;border-radius:16px}}.none{{color:#6B6B6B;padding:40px}}
h1{{font-family:Oswald,Impact,sans-serif;text-transform:uppercase}}</style>
<h1>До (v1) / После (v2 «Dark Sport»)</h1><table><tr><th>До</th><th>После</th></tr>{''.join(rows)}</table>'''
open(os.path.join(ROOT, 'compare.html'), 'w', encoding='utf-8').write(html)
print('compare.html:', len(v2), 'экранов')
