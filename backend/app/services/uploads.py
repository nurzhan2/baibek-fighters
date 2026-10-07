import secrets
from pathlib import Path

from fastapi import UploadFile

from app.config import settings
from app.deps import api_error

ALLOWED = {"image/jpeg": ".jpg", "image/png": ".png", "image/webp": ".webp", "image/gif": ".gif"}
MAX_BYTES = 5 * 1024 * 1024


def upload_root() -> Path:
    p = Path(settings.upload_dir)
    p.mkdir(parents=True, exist_ok=True)
    return p


async def save_image(file: UploadFile, subdir: str = "misc") -> str:
    ext = ALLOWED.get(file.content_type or "")
    if ext is None:
        raise api_error(415, "unsupported_media", "Допустимы JPEG, PNG, WEBP, GIF")
    data = await file.read()
    if len(data) > MAX_BYTES:
        raise api_error(413, "file_too_large", "Файл больше 5 МБ")
    folder = upload_root() / subdir
    folder.mkdir(parents=True, exist_ok=True)
    name = secrets.token_hex(12) + ext
    (folder / name).write_bytes(data)
    return f"/uploads/{subdir}/{name}"
