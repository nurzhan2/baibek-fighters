"""Рекламные «световые» фоны вместо фото, пока нет настоящих (промпты — docs/PHOTO_PROMPTS.md).

Без людей и серых силуэтов: чёрный фон, тёплый ключевой свет, бирюзовый контровой, боке, полосы движения,
глянцевые шары, пыль и зерно. Настоящее фото с тем же именем в assets/photos/ перекрывает это.
Запуск: python tool/gen_photos.py  (sec_grappling / sec_wrestling — настоящие фото, их не трогаем)
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', 'assets', 'photos'))
rng = np.random.default_rng(7)


def canvas(w, h):
    return np.zeros((h, w, 3), np.float32)


def glow(a, cx, cy, rx, ry, color, power=1.0):
    h, w, _ = a.shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    d = ((x - cx * w) / (rx * w)) ** 2 + ((y - cy * h) / (ry * h)) ** 2
    a += (np.exp(-d * 2.2) * power)[..., None] * np.array(color, np.float32)


def blur(a, r):
    im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))
    return np.asarray(im).astype(np.float32) / 255


def _layer(a):
    h, w, _ = a.shape
    layer = Image.new('RGB', (w, h), 'black')
    return layer, ImageDraw.Draw(layer, 'RGBA'), w, h


def bokeh(a, n, region, colors, rmin, rmax, alpha=(0.15, 0.5)):
    layer, d, w, h = _layer(a)
    for _ in range(n):
        x = rng.uniform(region[0], region[2]) * w
        y = rng.uniform(region[1], region[3]) * h
        r = rng.uniform(rmin, rmax) * w
        c = colors[rng.integers(len(colors))]
        c = tuple(int(v * 255) if v <= 1 else int(v) for v in c)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(*c, int(rng.uniform(*alpha) * 255)))
    a += np.asarray(layer.filter(ImageFilter.GaussianBlur(w * 0.004))).astype(np.float32) / 255


def streaks(a, n, region, color, length=(0.2, 0.6), angle=-35, width=(1, 3), alpha=(0.2, 0.7)):
    layer, d, w, h = _layer(a)
    ang = np.deg2rad(angle)
    for _ in range(n):
        x = rng.uniform(region[0], region[2]) * w
        y = rng.uniform(region[1], region[3]) * h
        ln = rng.uniform(*length) * w
        d.line([x, y, x + np.cos(ang) * ln, y + np.sin(ang) * ln], fill=(*color, int(rng.uniform(*alpha) * 255)), width=int(rng.uniform(*width) * w / 400 + 1))
    a += np.asarray(layer.filter(ImageFilter.GaussianBlur(w * 0.0025))).astype(np.float32) / 255


def sphere(a, cx, cy, r, base, light=(-0.4, -0.5)):
    h, w, _ = a.shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    px, py, pr = cx * w, cy * h, r * w
    dx, dy = (x - px) / pr, (y - py) / pr
    rr = dx * dx + dy * dy
    m = rr < 1
    z = np.sqrt(np.clip(1 - rr, 0, 1))
    lx, ly = light
    lz = np.sqrt(1 - lx * lx - ly * ly)
    diff = np.clip(dx * lx + dy * ly + z * lz, 0, 1)
    spec = diff ** 28
    rim = (1 - z) ** 3 * 0.5
    col = (np.array(base, np.float32)[None, None, :] * (0.12 + 0.95 * diff[..., None])
           + spec[..., None] * 0.7 + rim[..., None] * np.array([0.1, 0.5, 0.55], np.float32))
    edge = (np.clip((1 - rr) * pr * 0.5, 0, 1) * m)[..., None]
    a[:] = a * (1 - edge) + col * edge


def dust(a, n, region, color, rmax=0.004):
    layer, d, w, h = _layer(a)
    for _ in range(n):
        x = rng.uniform(region[0], region[2]) * w
        y = rng.uniform(region[1], region[3]) * h
        r = rng.uniform(0.0008, rmax) * w
        d.ellipse([x - r, y - r, x + r, y + r], fill=(*color, int(rng.uniform(0.3, 1) * 255)))
    a += np.asarray(layer.filter(ImageFilter.GaussianBlur(0.8))).astype(np.float32) / 255


def finish(a, name, fade_bottom=0.0, fade_top=0.0, vignette=0.35):
    h, w, _ = a.shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    a *= (1 - vignette * (((x / w - 0.5) * 2) ** 2 * 0.5 + ((y / h - 0.5) * 2) ** 2 * 0.5))[..., None]
    if fade_bottom:
        t = np.clip((y / h - (1 - fade_bottom)) / fade_bottom, 0, 1) ** 1.3
        a *= (1 - t)[..., None]
    if fade_top:
        a *= (1 - 0.6 * np.clip(1 - y / (h * fade_top), 0, 1))[..., None]
    a = 1 - np.exp(-a * 1.35)  # мягкий tone-map: сочно, без пересветов
    a += rng.normal(0, 0.012, a.shape).astype(np.float32)  # зерно
    im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))
    p = os.path.join(OUT, name + '.jpg')
    im.save(p, quality=86, optimize=True)
    print(name, im.size, os.path.getsize(p) // 1024, 'KB')


ORANGE, AMBER, TEAL, GREEN, RED, LIME = (1.0, 0.45, 0.12), (1.0, 0.7, 0.25), (0.05, 0.6, 0.62), (0.3, 0.9, 0.3), (0.9, 0.12, 0.08), (0.6, 0.95, 0.15)
P = (800, 1200)
LND = (1200, 800)


def rgb255(c):
    return tuple(int(v * 255) for v in c)


def scene_login():
    a = canvas(*P)
    glow(a, 0.85, 0.2, 0.7, 0.35, TEAL, 0.5)
    glow(a, 0.35, 0.42, 0.55, 0.3, ORANGE, 0.9)
    glow(a, 0.3, 0.35, 0.25, 0.15, AMBER, 0.8)
    streaks(a, 90, (0.0, 0.1, 0.9, 0.7), (255, 190, 110), angle=-28, length=(0.3, 0.9), alpha=(0.1, 0.45))
    streaks(a, 30, (0.1, 0.2, 0.9, 0.6), (255, 255, 255), angle=-28, length=(0.2, 0.6), width=(1, 2), alpha=(0.3, 0.7))
    glow(a, 0.38, 0.38, 0.28, 0.2, (1.0, 0.85, 0.6), 0.9)  # тёплое пятно света на «лице»
    streaks(a, 25, (0.0, 0.3, 0.6, 0.6), (255, 240, 220), angle=-8, length=(0.4, 0.9), width=(2, 5), alpha=(0.25, 0.6))
    a = blur(a, 5) * 0.55 + a * 0.45
    bokeh(a, 20, (0.0, 0.0, 1.0, 0.6), [ORANGE, AMBER, TEAL], 0.01, 0.04)
    dust(a, 160, (0, 0.1, 1, 0.8), (255, 220, 160))
    finish(a, 'login_hero', fade_bottom=0.45, fade_top=0.25)


def scene_sections():
    a = canvas(*P)
    glow(a, 0.5, 0.3, 0.8, 0.4, TEAL, 0.55)
    glow(a, 0.35, 0.45, 0.5, 0.22, ORANGE, 0.8)
    dust(a, 700, (0.0, 0.1, 1.0, 0.75), (255, 150, 60), 0.006)
    sphere(a, 0.32, 0.34, 0.2, (0.95, 0.95, 0.95))
    sphere(a, 0.66, 0.32, 0.17, (0.95, 0.3, 0.06), (-0.5, -0.45))
    sphere(a, 0.93, 0.1, 0.1, (0.75, 0.9, 0.2))
    sphere(a, 0.08, 0.08, 0.07, (0.8, 0.1, 0.08))
    sphere(a, 0.52, 0.09, 0.045, (0.75, 0.9, 0.2))
    sphere(a, 0.9, 0.42, 0.06, (0.9, 0.12, 0.06))
    bokeh(a, 14, (0, 0, 1, 0.7), [TEAL, ORANGE], 0.01, 0.035)
    finish(a, 'onb_sections', fade_bottom=0.5, fade_top=0.15)


def scene_welcome():
    a = canvas(*P)
    glow(a, 0.2, 0.35, 0.6, 0.3, ORANGE, 0.95)
    glow(a, 0.85, 0.15, 0.6, 0.35, TEAL, 0.55)
    streaks(a, 140, (0.0, 0.2, 1.0, 0.7), (255, 80, 40), angle=-12, length=(0.3, 0.8), alpha=(0.15, 0.5), width=(2, 6))
    streaks(a, 40, (0.0, 0.2, 1.0, 0.7), (255, 200, 150), angle=-12, length=(0.1, 0.4), alpha=(0.2, 0.6))
    a = blur(a, 4) * 0.5 + a * 0.5
    dust(a, 400, (0, 0.05, 1, 0.8), (255, 210, 150))
    finish(a, 'onb_welcome', fade_bottom=0.5, fade_top=0.15)


def scene_goal():
    a = canvas(*P)
    glow(a, 0.5, 0.2, 0.55, 0.35, AMBER, 0.9)
    glow(a, 0.15, 0.4, 0.4, 0.4, TEAL, 0.5)
    h, w, _ = a.shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    cone = np.clip(1 - np.abs(x / w - 0.5) / (0.06 + y / h * 0.5), 0, 1) ** 2 * np.clip(1 - y / h * 1.1, 0, 1)
    a += cone[..., None] * np.array([1.0, 0.8, 0.5], np.float32) * 0.55  # конус прожектора
    dust(a, 500, (0.15, 0.05, 0.85, 0.8), (255, 230, 180), 0.005)
    bokeh(a, 12, (0, 0.1, 1, 0.7), [AMBER, TEAL], 0.008, 0.03)
    finish(a, 'onb_goal', fade_bottom=0.45, fade_top=0.1)


def scene_land(name, key, rim, angle=-20, balls=(), mat=None):
    a = canvas(*LND)
    glow(a, 0.7, 0.35, 0.6, 0.5, key, 0.85)
    glow(a, 0.1, 0.2, 0.5, 0.5, rim, 0.55)
    if mat:
        glow(a, 0.5, 1.0, 0.9, 0.22, mat, 0.7)
    streaks(a, 60, (0.1, 0.2, 0.95, 0.8), rgb255(key), angle=angle, length=(0.2, 0.7), alpha=(0.1, 0.4))
    for cx, cy, r, col in balls:
        sphere(a, cx, cy, r, col)
    bokeh(a, 26, (0, 0, 1, 0.55), [key, rim, AMBER], 0.008, 0.03)
    a = blur(a, 3) * 0.4 + a * 0.6
    dust(a, 220, (0, 0.1, 1, 0.9), (255, 220, 170))
    finish(a, name)


def scene_hero_inline():
    # PNG с прозрачностью: тёплая вставка с бликом и полосами скорости — «фото-пилюля» в заголовке главной
    # вставка без фона (фон — персиковая пилюля из темы): красный «мяч» с бликом и полосами скорости
    a = canvas(400, 400)
    streaks(a, 30, (0, 0.3, 0.7, 0.7), (255, 255, 255), angle=-12, length=(0.3, 0.7), alpha=(0.5, 0.9), width=(2, 4))
    mask_streak = np.clip(a.max(axis=2), 0, 1)
    b = canvas(400, 400)
    sphere(b, 0.66, 0.5, 0.26, (0.9, 0.12, 0.06), (-0.5, -0.5))
    ball = (b.max(axis=2) > 0.02).astype(np.float32)
    alpha = np.clip(ball + mask_streak * 0.8, 0, 1)
    rgb = np.where(ball[..., None] > 0, 1 - np.exp(-b * 1.3), a)
    rgba = np.dstack([np.clip(rgb * 255, 0, 255), alpha * 255]).astype(np.uint8)
    Image.fromarray(rgba, 'RGBA').save(os.path.join(OUT, 'hero_inline.png'), optimize=True)
    print('hero_inline')


def scene_qr():
    a = canvas(*P)
    glow(a, 0.5, 0.0, 0.9, 0.35, LIME, 0.75)
    dust(a, 120, (0, 0, 1, 0.5), (200, 255, 160))
    finish(a, 'qr_bg', fade_bottom=0.3)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    scene_login(); scene_sections(); scene_welcome(); scene_goal(); scene_qr(); scene_hero_inline()
    scene_land('sec_mma', ORANGE, TEAL, -25, [(0.8, 0.28, 0.07, (0.9, 0.12, 0.06))])
    scene_land('sec_boxing', ORANGE, (0.8, 0.05, 0.05), -18, [(0.78, 0.45, 0.11, (0.85, 0.05, 0.04))])
    scene_land('sec_kickboxing', AMBER, TEAL, -40, [(0.3, 0.5, 0.12, (0.95, 0.3, 0.05))])
    scene_land('sec_kids', (0.5, 0.95, 0.35), AMBER, -10, [(0.3, 0.55, 0.1, (0.95, 0.8, 0.1)), (0.55, 0.5, 0.07, (0.2, 0.7, 0.95)), (0.75, 0.6, 0.09, (0.9, 0.2, 0.3))], GREEN)
    scene_land('news_tournament', AMBER, (0.3, 0.4, 1.0), -70, (), (0.9, 0.2, 0.1))
    scene_land('news_camp', (1.0, 0.65, 0.3), (0.3, 0.7, 1.0), -8, (), (0.5, 0.35, 0.15))
