#!/bin/bash
# Контейнер backup: раз в сутки в BACKUP_AT (по Asia/Almaty) делает дамп. Первый дамп — сразу при старте,
# чтобы после установки не ждать до ночи и сразу увидеть, что бэкап работает.
set -u
AT="${BACKUP_AT:-03:30}"
bash /scripts/backup.sh || echo "[backup] ОШИБКА первого дампа"
while true; do
  now=$(date +%s)
  next=$(date -d "today ${AT}" +%s)
  [ "$next" -le "$now" ] && next=$(date -d "tomorrow ${AT}" +%s)
  echo "[backup] следующий дамп: $(date -d @"$next" '+%F %T')"
  sleep $((next - now))
  bash /scripts/backup.sh || echo "[backup] ОШИБКА дампа"
done
