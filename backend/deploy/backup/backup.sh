#!/bin/bash
# Дамп PostgreSQL (custom-формат, сжатый) + архив загрузок (фото). Ротация: файлы старше BACKUP_KEEP_DAYS удаляются.
# Вручную:  docker compose -f docker-compose.prod.yml exec backup bash /scripts/backup.sh
set -euo pipefail
DIR="${BACKUP_DIR:-/backups}"
KEEP="${BACKUP_KEEP_DAYS:-14}"
TS=$(date +%Y%m%d-%H%M%S)
mkdir -p "$DIR"
OUT="$DIR/db-$TS.dump"
# сначала во временный файл, потом переименование: оборванный дамп не примут за готовый
pg_dump -Fc --no-owner -f "$OUT.part"
mv "$OUT.part" "$OUT"
if [ -d /uploads ] && [ -n "$(ls -A /uploads 2>/dev/null)" ]; then
  tar -czf "$DIR/uploads-$TS.tar.gz.part" -C /uploads . && mv "$DIR/uploads-$TS.tar.gz.part" "$DIR/uploads-$TS.tar.gz"
fi
# ротация: храним BACKUP_KEEP_DAYS суток
find "$DIR" -maxdepth 1 -type f \( -name 'db-*.dump' -o -name 'uploads-*.tar.gz' \) -mtime +"$KEEP" -print -delete
find "$DIR" -maxdepth 1 -type f -name '*.part' -mmin +1440 -delete
echo "[backup] OK $OUT ($(du -h "$OUT" | cut -f1)); дампов хранится: $(ls "$DIR"/db-*.dump | wc -l)"
# Копию вне сервера (Google Drive / S3) настраивают отдельно: docs/DEPLOY.md §7
