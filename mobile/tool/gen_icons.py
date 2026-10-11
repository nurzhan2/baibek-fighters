"""Временные иконки и сплэш обоих приложений (s14), пока зал не прислал настоящий логотип (docs/OWNER_TODO.md).

Стиль — STYLE_GUIDE v3: чистый чёрный фон, «BF» узким гротеском Oswald Bold в лайм-градиенте CTA,
под буквами — короткая лаймовая полоса. Baibek Staff отличается плашкой STAFF (лайм с тёмным текстом),
чтобы на общем телефоне ресепшена не перепутать с клиентским приложением.

Запуск из mobile/: python tool/gen_icons.py
  → assets/icon/icon.png, icon_fg.png, splash.png (клиент; дальше flutter_launcher_icons и flutter_native_splash)
  → assets/icon/icon_staff.png, icon_staff_fg.png и ресурсы android/app/src/staff/res (иконка + сплэш Staff)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT = str(ROOT / 'assets' / 'fonts' / 'Oswald.ttf')
BG = (10, 10, 10, 255)  # #0A0A0A — фон иконки (bg из STYLE_GUIDE)
GRAD = [(0x98, 0xDE, 0x1E), (0x51, 0xD3, 0x3A), (0x05, 0xC7, 0x54)]  # ctaGrad
ON = (0x00, 0x1D, 0x00, 255)  # onCta
SS = 4  # суперсэмплинг: рисуем крупно и уменьшаем — ровные края букв


def font(size: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([700])  # Oswald вариативный — берём Bold
    except Exception:
        pass
    return f


def gradient(w: int, h: int) -> Image.Image:
    """Горизонтальный ctaGrad с лёгким наклоном (как блик на CTA-кнопке). Считаем на 256×256 и растягиваем — градиент гладкий."""
    big = (w, h)
    w = h = 256
    g = Image.new('RGB', (w, h))
    px = g.load()
    for x in range(w):
        for y in range(0, h, 1):
            t = min(1.0, max(0.0, (x + (h - y) * 0.25) / (w + h * 0.25)))
            a, b, k = (GRAD[0], GRAD[1], t * 2) if t < 0.5 else (GRAD[1], GRAD[2], (t - 0.5) * 2)
            px[x, y] = tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))
    return g.resize(big, Image.BICUBIC).convert('RGBA')


def mark(size: int, scale: float, staff: bool) -> Image.Image:
    """Знак на прозрачном фоне: «BF» + полоса (+ STAFF). scale — доля высоты холста под буквы."""
    S = size * SS
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    mask = Image.new('L', (S, S), 0)
    dm = ImageDraw.Draw(mask)
    f = font(int(S * scale))
    cy = S * (0.44 if staff else 0.47)
    dm.text((S / 2, cy), 'BF', font=f, fill=255, anchor='mm')
    l, t, r, b = dm.textbbox((S / 2, cy), 'BF', font=f, anchor='mm')
    # полоса под буквами — во всю ширину знака, как «пояс»
    bar_h = S * scale * 0.075
    gap = S * scale * 0.09
    dm.rounded_rectangle((l, b + gap, r, b + gap + bar_h), radius=bar_h / 2, fill=255)
    img.paste(gradient(S, S), (0, 0), mask)
    if staff:
        d = ImageDraw.Draw(img)
        fs = font(int(S * scale * 0.24))
        tw = d.textlength('STAFF', font=fs)
        ph = S * scale * 0.34
        pw = tw + ph * 0.9
        py = b + gap + bar_h + S * scale * 0.16
        d.rounded_rectangle((S / 2 - pw / 2, py, S / 2 + pw / 2, py + ph), radius=ph / 2, fill=GRAD[1] + (255,))
        d.text((S / 2, py + ph / 2), 'STAFF', font=fs, fill=ON, anchor='mm')
    return img.resize((size, size), Image.LANCZOS)


def icon(staff: bool) -> Image.Image:
    full = Image.new('RGBA', (1024, 1024), BG)
    full.alpha_composite(mark(1024, 0.50 if not staff else 0.42, staff))
    return full


def foreground(staff: bool) -> Image.Image:
    # адаптивная иконка Android: ic_launcher.xml ещё и ужимает передний план (inset 16%), поэтому знак крупнее
    return mark(1024, 0.48 if not staff else 0.40, staff)


def splash(staff: bool) -> Image.Image:
    # сплэш (до Android 12): знак по центру на чёрном; 4x-картинка, система уменьшает по плотности
    return mark(768, 0.36 if not staff else 0.30, staff)


def main() -> None:
    out = ROOT / 'assets' / 'icon'
    icon(False).convert('RGB').save(out / 'icon.png')
    foreground(False).save(out / 'icon_fg.png')
    splash(False).save(out / 'splash.png')
    icon(True).convert('RGB').save(out / 'icon_staff.png')
    st_fg = foreground(True)
    st_fg.save(out / 'icon_staff_fg.png')
    st_splash = splash(True)
    st_splash.save(out / 'splash_staff.png')

    # Staff — флейвор со своими ресурсами: иконка, адаптивный передний план, картинки сплэша (перекрывают main)
    res = ROOT / 'android' / 'app' / 'src' / 'staff' / 'res'
    full = icon(True)
    dens = [('mdpi', 48, 108, 1), ('hdpi', 72, 162, 1.5), ('xhdpi', 96, 216, 2), ('xxhdpi', 144, 324, 3), ('xxxhdpi', 192, 432, 4)]
    for name, launcher, fgsize, k in dens:
        (res / f'mipmap-{name}').mkdir(parents=True, exist_ok=True)
        (res / f'drawable-{name}').mkdir(parents=True, exist_ok=True)
        full.convert('RGB').resize((launcher, launcher), Image.LANCZOS).save(res / f'mipmap-{name}' / 'ic_launcher.png')
        st_fg.resize((fgsize, fgsize), Image.LANCZOS).save(res / f'drawable-{name}' / 'ic_launcher_foreground.png')
        sp = int(192 * k)
        st_splash.resize((sp, sp), Image.LANCZOS).save(res / f'drawable-{name}' / 'splash.png')
        a12 = int(288 * k)  # Android 12: иконка сплэша 288dp, видна центральная окружность
        st_fg.resize((a12, a12), Image.LANCZOS).save(res / f'drawable-{name}' / 'android12splash.png')
        for night in ('drawable-night-' + name,):
            (res / night).mkdir(parents=True, exist_ok=True)
            st_splash.resize((sp, sp), Image.LANCZOS).save(res / night / 'splash.png')
            st_fg.resize((a12, a12), Image.LANCZOS).save(res / night / 'android12splash.png')
    print('ok')


if __name__ == '__main__':
    main()
