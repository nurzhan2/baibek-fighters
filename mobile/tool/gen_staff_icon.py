"""Иконка-вариант Baibek Staff (s10): тот же круг «BF», но в лайм-градиенте CTA с тёмными буквами и плашкой STAFF —
сотрудник на общем телефоне ресепшена сразу отличает рабочее приложение от клиентского.
Запуск: python tool/gen_staff_icon.py → assets/icon/icon_staff.png, icon_staff_fg.png и ресурсы
android/app/src/staff/res (mipmap ic_launcher + drawable ic_launcher_foreground для адаптивной иконки)."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = str(ROOT / 'assets' / 'fonts' / 'Oswald.ttf')
BG = (11, 11, 13, 255)  # #0B0B0D — фон адаптивной иконки, как у клиентской
GRAD = [(0x98, 0xDE, 0x1E), (0x51, 0xD3, 0x3A), (0x05, 0xC7, 0x54)]  # ctaGrad из STYLE_GUIDE
ON = (0x00, 0x1D, 0x00, 255)


def gradient(size: int) -> Image.Image:
    g = Image.new('RGBA', (size, size))
    px = g.load()
    for x in range(size):
        t = x / (size - 1)
        a, b, k = (GRAD[0], GRAD[1], t * 2) if t < 0.5 else (GRAD[1], GRAD[2], (t - 0.5) * 2)
        c = tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3)) + (255,)
        for y in range(size):
            px[x, y] = c
    return g


def font(size: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([700])  # Oswald — вариативный, берём Bold
    except Exception:
        pass
    return f


def badge(size: int, circle: float) -> Image.Image:
    """Круг с буквами на прозрачном фоне; circle — доля диаметра от холста."""
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    d = int(size * circle)
    off = (size - d) // 2
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).ellipse((off, off, off + d, off + d), fill=255)
    img.paste(gradient(size), (0, 0), mask)
    dr = ImageDraw.Draw(img)
    f = font(int(d * 0.40))
    dr.text((size / 2, size / 2 - d * 0.06), 'BF', font=f, fill=ON, anchor='mm')
    # плашка STAFF внизу круга: тёмная пилюля с лаймовыми буквами
    fs = font(int(d * 0.105))
    w = dr.textlength('STAFF', font=fs) + d * 0.09
    h = d * 0.15
    cx, cy = size / 2, size / 2 + d * 0.27
    dr.rounded_rectangle((cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2), radius=h / 2, fill=ON)
    dr.text((cx, cy), 'STAFF', font=fs, fill=GRAD[0] + (255,), anchor='mm')
    return img


def main() -> None:
    full = Image.new('RGBA', (1024, 1024), BG)
    full.alpha_composite(badge(1024, 0.78))
    full.save(ROOT / 'assets' / 'icon' / 'icon_staff.png')
    fg = badge(1024, 601 / 1024)  # как у клиентского icon_fg: круг ~59% холста (зона адаптивной иконки)
    fg.save(ROOT / 'assets' / 'icon' / 'icon_staff_fg.png')
    res = ROOT / 'android' / 'app' / 'src' / 'staff' / 'res'
    for name, launcher, fgsize in [('mdpi', 48, 108), ('hdpi', 72, 162), ('xhdpi', 96, 216), ('xxhdpi', 144, 324), ('xxxhdpi', 192, 432)]:
        (res / f'mipmap-{name}').mkdir(parents=True, exist_ok=True)
        (res / f'drawable-{name}').mkdir(parents=True, exist_ok=True)
        full.resize((launcher, launcher), Image.LANCZOS).save(res / f'mipmap-{name}' / 'ic_launcher.png')
        fg.resize((fgsize, fgsize), Image.LANCZOS).save(res / f'drawable-{name}' / 'ic_launcher_foreground.png')
    print('ok')


if __name__ == '__main__':
    main()
