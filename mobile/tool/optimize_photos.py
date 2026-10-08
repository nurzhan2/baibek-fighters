"""Оптимизация фото заказчика: docs/photos_src/*.png (оригиналы, ~2 МБ) → mobile/assets/photos/.

Оригиналы не трогаем никогда — пишем только в assets. Обычные фото → WebP q82, длинная сторона 1280
(на экране 390 pt × 3 = 1170 px хватает); hero_inline — PNG с прозрачностью, обрезанный по силуэту, ≤ 512.
Запуск: python tool/optimize_photos.py
"""
import glob
import os

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
SRC = os.path.join(ROOT, 'docs', 'photos_src')
OUT = os.path.join(ROOT, 'mobile', 'assets', 'photos')


def main():
    os.makedirs(OUT, exist_ok=True)
    total = 0
    for src in sorted(glob.glob(os.path.join(SRC, '*.png'))):
        name = os.path.splitext(os.path.basename(src))[0]
        im = Image.open(src)
        # старые версии этого же фото с другим расширением — убрать, иначе загрузчик возьмёт случайную
        for old in glob.glob(os.path.join(OUT, name + '.*')):
            os.remove(old)
        if name == 'hero_inline':
            im = im.convert('RGBA')
            # пустые прозрачные поля обрезаем: в пилюле важен сам боец, а не воздух вокруг
            bbox = im.getchannel('A').point(lambda a: 255 if a > 8 else 0).getbbox()
            if bbox:
                im = im.crop(bbox)
            im.thumbnail((512, 512), Image.LANCZOS)
            dst = os.path.join(OUT, name + '.png')
            im.save(dst, optimize=True)
        else:
            im = im.convert('RGB')
            im.thumbnail((1280, 1280), Image.LANCZOS)
            dst = os.path.join(OUT, name + '.webp')
            im.save(dst, 'WEBP', quality=82, method=6)
        size = os.path.getsize(dst)
        total += size
        print(f'{os.path.basename(dst):24} {im.size[0]}x{im.size[1]}  {size // 1024} КБ')
    print(f'итого {total / 1024 / 1024:.2f} МБ')


if __name__ == '__main__':
    main()
