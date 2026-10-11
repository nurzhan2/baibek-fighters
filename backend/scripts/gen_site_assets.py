"""Картинки сайта (s16) из исходников фото приложения: адаптивные WebP, OG-картинка 1200×630, иконки.

Запуск из корня репозитория: backend/.venv/Scripts/python backend/scripts/gen_site_assets.py
Исходники — docs/photos_src (полноразмерные PNG) и mobile/assets/icon/icon.png (временный знак «BF»)."""
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "docs" / "photos_src"
OUT = ROOT / "backend" / "app" / "site" / "static" / "img"
Q = 74  # фото в тёмных тонах сжимаются хорошо — 74 визуально не отличить от 82


def save(img: Image.Image, name: str, width: int, q: int = Q) -> None:
    im = img.copy()
    if im.width > width:
        im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    im.save(OUT / f"{name}.webp", "WEBP", quality=q, method=6)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    # герой: портретный кадр бойца на чёрном — на телефоне на весь экран, на десктопе справа
    hero = Image.open(SRC / "login_hero.png").convert("RGB")
    for w in (480, 800, 1024):
        save(hero, f"site_hero-{w}", w)
    save(hero, "site_hero", 800)  # превью слота в админке
    # фото-пилюля в заголовке (вырезанный боец с прозрачностью)
    pill = Image.open(SRC / "hero_inline.png").convert("RGBA")
    pill.thumbnail((240, 240), Image.LANCZOS)
    pill.save(OUT / "hero_inline.webp", "WEBP", quality=80, method=6)
    # секции — запасные фото, если у секции нет своего (то же правило, что в приложении)
    for n in ("mma", "boxing", "wrestling", "kickboxing", "grappling", "kids"):
        save(Image.open(SRC / f"sec_{n}.png").convert("RGB"), f"sec_{n}", 720)
        save(Image.open(SRC / f"sec_{n}.png").convert("RGB"), f"sec_{n}-360", 360)  # srcset для телефона
    # атмосфера: встроенные кадры по умолчанию, зал заменяет их в админке («Фото сайта»)
    gallery = {"site_gallery_1": "onb_welcome", "site_gallery_2": "news_tournament", "site_gallery_3": "sec_kids",
               "site_gallery_4": "onb_goal", "site_gallery_5": "news_camp", "site_gallery_6": "onb_sections"}
    for key, src in gallery.items():
        save(Image.open(SRC / f"{src}.png").convert("RGB"), key, 560)
        save(Image.open(SRC / f"{src}.png").convert("RGB"), f"{key}-360", 360)
    for n in ("news_tournament", "news_camp"):
        save(Image.open(SRC / f"{n}.png").convert("RGB"), n, 560)
        save(Image.open(SRC / f"{n}.png").convert("RGB"), f"{n}-360", 360)
    # экран приложения для блока «Приложение зала» — настоящий скриншот главной (s14, демо-данные без личных)
    shot = Image.open(ROOT / "docs" / "screens" / "final" / "app" / "430x932-ru" / "01-home.png").convert("RGB")
    # без шапки с именем демо-клиента: от плиток абонемента/стрика вниз
    shot = shot.crop((0, 185, shot.width, min(shot.height, 850)))
    save(shot, "app_home", 360, 80)
    # OG-картинка: кадр с ринга, обрезанный под 1200×630 (JPEG — его понимают все мессенджеры)
    og = ImageOps.fit(Image.open(SRC / "sec_mma.png").convert("RGB"), (1200, 630), Image.LANCZOS, centering=(0.5, 0.4))
    og.save(OUT / "og.jpg", "JPEG", quality=82, optimize=True, progressive=True)
    # иконки из временного знака (заменяются лого из админки на лету — см. app/site/routes.py)
    icon = Image.open(ROOT / "mobile" / "assets" / "icon" / "icon.png").convert("RGBA")
    icon.resize((180, 180), Image.LANCZOS).save(OUT / "apple-touch-icon.png", optimize=True)
    icon.resize((192, 192), Image.LANCZOS).save(OUT / "icon-192.png", optimize=True)
    icon.resize((512, 512), Image.LANCZOS).save(OUT / "icon-512.png", optimize=True)
    icon.save(OUT / "favicon.ico", sizes=[(16, 16), (32, 32), (48, 48)])
    for p in sorted(OUT.iterdir()):
        print(f"{p.name:28} {p.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
