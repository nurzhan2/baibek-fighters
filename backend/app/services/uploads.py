"""Загрузка картинок: проверка типа по содержимому, лимит размера, ресайз и перекодирование в WebP.

Перекодирование через Pillow заодно отрезает EXIF (геометка с телефона) и всё, что «приклеено» к файлу
после картинки: в /uploads попадает только то, что мы сами записали."""
import io
import re
import secrets
from pathlib import Path

from fastapi import UploadFile
from PIL import Image, ImageOps, UnidentifiedImageError

from app.config import settings
from app.deps import api_error

ALLOWED = {"image/jpeg": ".jpg", "image/png": ".png", "image/webp": ".webp", "image/gif": ".gif"}
MAX_BYTES = 5 * 1024 * 1024
MAX_SVG_BYTES = 300 * 1024
# защита от «бомб» распаковки: 40 Мп хватит любому фото с телефона
Image.MAX_IMAGE_PIXELS = 40_000_000

# сигнатуры файлов: Content-Type присылает клиент и ему верить нельзя
MAGIC = {".jpg": (b"\xff\xd8\xff",), ".png": (b"\x89PNG\r\n\x1a\n",), ".gif": (b"GIF87a", b"GIF89a"),
         ".webp": (b"RIFF",)}

# максимальная сторона по назначению: аватар и лого маленькие, фоны экранов — под ретину телефона
MAX_SIDE = {"avatars": 512, "branding": 512, "trainers": 900, "equipment": 900}
DEFAULT_SIDE = 1600
WEBP_QUALITY = 82


def upload_root() -> Path:
    p = Path(settings.upload_dir)
    p.mkdir(parents=True, exist_ok=True)
    return p


def _target(subdir: str, ext: str) -> tuple[Path, str]:
    folder = upload_root() / subdir
    folder.mkdir(parents=True, exist_ok=True)
    name = secrets.token_hex(12) + ext
    return folder / name, f"/uploads/{subdir}/{name}"


def process_image(data: bytes, max_side: int) -> bytes:
    """Открывает, разворачивает по EXIF, уменьшает и сохраняет как WebP. Прозрачность (PNG-лого) сохраняется."""
    try:
        img = Image.open(io.BytesIO(data))
        img.load()
    except (UnidentifiedImageError, OSError, Image.DecompressionBombError, ValueError) as e:
        raise api_error(415, "unsupported_media", "Файл не похож на изображение") from e
    img = ImageOps.exif_transpose(img)
    if img.mode not in ("RGB", "RGBA"):
        img = img.convert("RGBA" if "A" in img.getbands() or img.mode == "P" else "RGB")
    img.thumbnail((max_side, max_side), Image.LANCZOS)
    out = io.BytesIO()
    img.save(out, "WEBP", quality=WEBP_QUALITY, method=4)
    return out.getvalue()


async def save_image(file: UploadFile, subdir: str = "misc", max_side: int | None = None) -> str:
    ext = ALLOWED.get(file.content_type or "")
    if ext is None:
        raise api_error(415, "unsupported_media", "Допустимы JPEG, PNG, WEBP, GIF")
    data = await file.read(MAX_BYTES + 1)
    if len(data) > MAX_BYTES:
        raise api_error(413, "file_too_large", "Файл больше 5 МБ")
    if not data.startswith(MAGIC[ext]) or (ext == ".webp" and data[8:12] != b"WEBP"):
        raise api_error(415, "unsupported_media", "Файл не похож на изображение")
    webp = process_image(data, max_side or MAX_SIDE.get(subdir, DEFAULT_SIDE))
    path, url = _target(subdir, ".webp")
    path.write_bytes(webp)
    return url


# SVG — это XML с возможностью исполнять скрипты в браузере админки: пускаем только «чистую» векторную графику
_SVG_FORBIDDEN = re.compile(
    rb"<\s*script|<\s*foreignObject|<\s*iframe|<\s*embed|<\s*object|\bon[a-z]+\s*=|javascript:|<!ENTITY|<!DOCTYPE"
    rb"|xlink:href\s*=\s*[\"'](?!#)|\bhref\s*=\s*[\"'](?!#)|@import|url\(\s*[\"']?(?!#)", re.I)


def check_svg(data: bytes) -> None:
    head = data[:2048].lstrip().lower()
    if not (head.startswith(b"<svg") or (head.startswith(b"<?xml") and b"<svg" in data[:4096].lower())):
        raise api_error(415, "unsupported_media", "Файл не похож на SVG")
    if _SVG_FORBIDDEN.search(data):
        raise api_error(415, "unsupported_media", "SVG со скриптами, ссылками или внешними ресурсами не принимается")


async def save_logo(file: UploadFile) -> str:
    """Лого: PNG/JPEG/WEBP (перекодируем в WebP с прозрачностью) или безопасный SVG как есть."""
    name = (file.filename or "").lower()
    if file.content_type == "image/svg+xml" or name.endswith(".svg"):
        data = await file.read(MAX_SVG_BYTES + 1)
        if len(data) > MAX_SVG_BYTES:
            raise api_error(413, "file_too_large", "SVG больше 300 КБ")
        check_svg(data)
        path, url = _target("branding", ".svg")
        path.write_bytes(data)
        return url
    return await save_image(file, "branding")


def remove_uploaded(url: str | None) -> None:
    """Удаляет файл по ссылке вида /uploads/<папка>/<имя>; чужие пути (../) игнорируем."""
    if not url or not url.startswith("/uploads/"):
        return
    path = (upload_root() / url[len("/uploads/"):]).resolve()
    if upload_root().resolve() in path.parents and path.is_file():
        path.unlink(missing_ok=True)
