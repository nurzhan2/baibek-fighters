#!/bin/bash
# Простой мониторинг без сторонних сервисов: cron раз в минуту опрашивает /health/ready и пишет в Telegram,
# когда сервис упал и когда поднялся (без спама — состояние хранится в файле).
#   * * * * * TG_TOKEN=123:ABC TG_CHAT=-100123 URL=https://api.example.kz/health/ready /opt/baibek/backend/deploy/monitor/alert_telegram.sh
# TG_TOKEN — токен бота от @BotFather, TG_CHAT — id чата/канала (бот должен быть в нём администратором).
set -u
URL="${URL:?задайте URL}"; TG_TOKEN="${TG_TOKEN:?}"; TG_CHAT="${TG_CHAT:?}"
STATE="${STATE_FILE:-/tmp/baibek_health.state}"
send() { curl -s -m 10 "https://api.telegram.org/bot${TG_TOKEN}/sendMessage" -d chat_id="$TG_CHAT" --data-urlencode text="$1" >/dev/null; }
code=$(curl -s -m 10 -o /dev/null -w '%{http_code}' "$URL" || echo 000)
prev=$(cat "$STATE" 2>/dev/null || echo up)
if [ "$code" = "200" ]; then
  [ "$prev" = "down" ] && send "✅ Baibek Fighters: сервис снова работает ($URL)"
  echo up > "$STATE"
else
  # два сбоя подряд, чтобы одна потерянная секунда сети не будила среди ночи
  if [ "$prev" = "up" ]; then
    echo warn > "$STATE"
  elif [ "$prev" = "warn" ]; then
    send "🔴 Baibek Fighters: сервис недоступен (HTTP $code) — $URL"
    echo down > "$STATE"
  fi
fi
