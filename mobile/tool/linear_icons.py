"""Подбирает для каждой иконки Iconsax, используемой в lib/, её Linear-вариант (контур) и переписывает вызовы.

Пакет iconsax_flutter кладёт все стили в один шрифт: `home` — bold, `home_1_copy` — контур и т.п.
Вариант выбираем по доле «чернил» глифа (контурные — самые пустые из семейства с суффиксом _copy).
Запуск: python tool/linear_icons.py [--apply] [--sheet out.png]
"""
import os, re, sys
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
PKG = os.path.expanduser('~/AppData/Local/Pub/Cache/hosted/pub.dev/iconsax_flutter-1.0.1')
src = open(os.path.join(PKG, 'lib', 'iconsax_flutter.dart'), encoding='utf-8').read()
cp = {m.group(1): int(m.group(2), 16) for m in re.finditer(r'static const (\w+) = IconData\(\s*0x([0-9a-f]+)', src)}
font = ImageFont.truetype(os.path.join(PKG, 'fonts', 'FlutterIconsax.ttf'), 96)

def ink(name):
    im = Image.new('L', (128, 128), 0)
    ImageDraw.Draw(im).text((16, 8), chr(cp[name]), font=font, fill=255)
    px = sum(1 for v in im.getdata() if v > 128)
    return px

def is_lin(name):
    return name.endswith('_copy')

def base(n):
    return re.sub(r'(_\d+)?(_copy)?$', '', n)

used = {}
for d, _, fs in os.walk(os.path.join(ROOT, 'lib')):
    for f in fs:
        if f.endswith('.dart'):
            for m in re.finditer(r'Iconsax\.(\w+)', open(os.path.join(d, f), encoding='utf-8').read()):
                used[m.group(1)] = 1
choice = {}
for n in sorted(used):
    if n not in cp:
        continue
    b = base(n)
    fam = [k for k in cp if base(k) == b and re.fullmatch(re.escape(b) + r'(_\d+)?(_copy)?', k)]
    cands = [k for k in fam if k.endswith('_copy')] or fam
    # у линейного стиля чернил больше, чем у broken/outline-«пустых», но меньше bold: берём по медиане среди _copy
    ranked = sorted(cands, key=ink)
    choice[n] = ranked[len(ranked) // 2] if len(ranked) > 2 else ranked[0]
if '--sheet' in sys.argv:
    out = sys.argv[sys.argv.index('--sheet') + 1]
    names = sorted(choice)
    im = Image.new('RGB', (10 * 130, ((len(names) + 9) // 10) * 150), 'black')
    d = ImageDraw.Draw(im)
    sf = ImageFont.load_default()
    for i, n in enumerate(names):
        x, y = (i % 10) * 130, (i // 10) * 150
        d.text((x + 16, y + 8), chr(cp[choice[n]]), font=font, fill='white')
        d.text((x + 6, y + 130), n[:18], font=sf, fill='gray')
    im.save(out)
if '--apply' in sys.argv:
    for d, _, fs in os.walk(os.path.join(ROOT, 'lib')):
        for f in fs:
            if f.endswith('.dart'):
                p = os.path.join(d, f)
                t = open(p, encoding='utf-8').read()
                t2 = re.sub(r'Iconsax\.(\w+)', lambda m: 'Iconsax.' + choice.get(m.group(1), m.group(1)), t)
                if t2 != t:
                    open(p, 'w', encoding='utf-8', newline='').write(t2)
print(len(choice), 'icons')
for n in sorted(choice):
    print(n, '->', choice[n])
# ВНИМАНИЕ: скрипт одноразовый — после --apply имена уже *_copy, повторный запуск их исказит; стрелки правились вручную (arrow_left_2_copy, arrow_right_3_copy).
