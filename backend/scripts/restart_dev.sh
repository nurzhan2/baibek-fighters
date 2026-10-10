#!/bin/sh
# Перезапуск dev-бэкенда на 8010 (локальный PostgreSQL :5432, т.к. Docker может быть выключен)
cd "$(dirname "$0")/.." || exit 1
PID=$(netstat -ano | grep ":8010 .*LISTENING" | awk '{print $5}' | head -1)
[ -n "$PID" ] && taskkill //PID "$PID" //F >/dev/null 2>&1
export DATABASE_URL=${DATABASE_URL:-postgresql+asyncpg://baibek:baibek@127.0.0.1:5432/baibek}
[ "$1" = "--reseed" ] && ./.venv/Scripts/python.exe -m app.seed --force >/dev/null
nohup ./.venv/Scripts/python.exe -m uvicorn app.main:app --port 8010 > ../logs/s8-uvicorn.log 2>&1 &
sleep 6
curl -s -o /dev/null -w "%{http_code}\n" localhost:8010/health
