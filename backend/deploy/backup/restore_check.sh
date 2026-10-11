#!/bin/bash
# ПРОВЕРКА ВОССТАНОВЛЕНИЯ: берёт последний дамп (или файл аргументом), разворачивает во ВРЕМЕННУЮ базу
# baibek_restore_check, сверяет число таблиц и строк в ключевых таблицах с боевой базой и удаляет временную базу.
# Боевая база не меняется. Запускать раз в месяц и после переезда на другой сервер:
#   docker compose -f docker-compose.prod.yml exec backup bash /scripts/restore_check.sh
set -euo pipefail
DIR="${BACKUP_DIR:-/backups}"
FILE="${1:-$(ls -1t "$DIR"/db-*.dump 2>/dev/null | head -1)}"
[ -n "$FILE" ] && [ -f "$FILE" ] || { echo "Нет дампов в $DIR"; exit 2; }
TMP=baibek_restore_check
echo "Проверяем: $FILE"
psql -d postgres -qc "DROP DATABASE IF EXISTS $TMP" -c "CREATE DATABASE $TMP"
cleanup() { psql -d postgres -qc "DROP DATABASE IF EXISTS $TMP" >/dev/null; }
trap cleanup EXIT
pg_restore --no-owner -d "$TMP" "$FILE"
tables() { psql -d "$1" -Atc "SELECT count(*) FROM information_schema.tables WHERE table_schema='public'"; }
rows() { psql -d "$1" -Atc "SELECT count(*) FROM $2" 2>/dev/null || echo "-"; }
T_PROD=$(tables "$PGDATABASE"); T_TMP=$(tables "$TMP")
echo "Таблиц: боевая=$T_PROD, восстановленная=$T_TMP"
FAIL=0
[ "$T_TMP" -ge 1 ] || FAIL=1
[ "$T_TMP" = "$T_PROD" ] || echo "ПРЕДУПРЕЖДЕНИЕ: число таблиц различается (после свежей миграции это нормально)"
for t in users profiles memberships payments attendances staff plans; do
  echo "  $t: боевая=$(rows "$PGDATABASE" $t), восстановленная=$(rows "$TMP" $t)"
done
V=$(psql -d "$TMP" -Atc "SELECT version_num FROM alembic_version" 2>/dev/null || echo "-")
echo "Версия миграции в дампе: $V"
[ "$V" != "-" ] || FAIL=1
if [ "$FAIL" = 0 ]; then echo "ВОССТАНОВЛЕНИЕ ПРОШЛО УСПЕШНО"; else echo "ОШИБКА: дамп не восстановился корректно"; exit 1; fi
