#!/usr/bin/env bash
# Установка (и обновление) Baibek Fighters на чистый VPS с Ubuntu 22.04/24.04 — одной командой от root:
#
#   curl -fsSL https://raw.githubusercontent.com/nurzhan2/baibek-fighters/main/backend/deploy/install.sh | bash
#
# С доменом (A-запись api.<домен> уже указывает на IP сервера):
#   curl -fsSL .../install.sh | DOMAIN=api.baibek-fighters.kz bash
#
# Без DOMAIN сервер открывается по временному адресу https://<ip-через-дефисы>.sslip.io (тоже с HTTPS) —
# пока не куплен домен. Повторный запуск = обновление: git pull + пересборка; .env и данные не трогаются.
# Сменить домен позже: DOMAIN=api.<домен> в /opt/baibek/backend/deploy/.env, затем `bash install.sh` ещё раз.
set -euo pipefail

# всё в функции: при запуске через `curl | bash` bash сначала дочитывает скрипт целиком
main() {

REPO_URL="${REPO_URL:-https://github.com/nurzhan2/baibek-fighters.git}"
BRANCH="${BRANCH:-main}"
APP_DIR="${APP_DIR:-/opt/baibek}"
DEPLOY_DIR="$APP_DIR/backend/deploy"
CREDS_FILE="/root/baibek-credentials.txt"
COMPOSE=(docker compose -f docker-compose.prod.yml)

say()  { printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m[x] %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Запустите от root (или через sudo)."
. /etc/os-release 2>/dev/null || true
[ "${ID:-}" = "ubuntu" ] || warn "Скрипт проверялся на Ubuntu, у вас: ${PRETTY_NAME:-неизвестно}. Продолжаю."

export DEBIAN_FRONTEND=noninteractive

say "1/7 Системные пакеты"
apt-get update -qq
apt-get install -y -qq ca-certificates curl git openssl ufw >/dev/null

say "2/7 Docker"
if ! command -v docker >/dev/null 2>&1; then
  curl -fsSL https://get.docker.com | sh
fi
systemctl enable --now docker >/dev/null
docker compose version >/dev/null || die "Не найден docker compose plugin."

say "3/7 Файрвол (открыты только 22, 80, 443) и swap"
ufw allow 22/tcp >/dev/null
ufw allow 80/tcp >/dev/null
ufw allow 443/tcp >/dev/null
ufw --force enable >/dev/null
# 2 ГБ swap — страховка при сборке образа и всплесках памяти на сервере с 4 ГБ
if ! swapon --show | grep -q .; then
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile >/dev/null && swapon /swapfile
  grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

say "4/7 Код приложения ($BRANCH)"
if [ -d "$APP_DIR/.git" ]; then
  git -C "$APP_DIR" fetch --depth 1 origin "$BRANCH"
  git -C "$APP_DIR" checkout -q -B "$BRANCH" FETCH_HEAD
else
  git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "$APP_DIR"
fi
cd "$DEPLOY_DIR"

say "5/7 Настройки (.env)"
public_ip() {
  curl -fsS --max-time 5 https://api.ipify.org 2>/dev/null \
    || curl -fsS --max-time 5 https://ifconfig.me 2>/dev/null \
    || hostname -I | awk '{print $1}'
}
secret() { openssl rand -base64 48 | tr -d '/+=\n' | cut -c1-48; }

if [ ! -f .env ]; then
  IP="$(public_ip)"
  [ -n "$IP" ] || die "Не удалось определить IP сервера."
  DOMAIN_VAL="${DOMAIN:-${IP//./-}.sslip.io}"
  cat > .env <<EOF
# Создано install.sh $(date '+%Y-%m-%d %H:%M'). Полный список настроек и пояснения — env.prod.example.
DOMAIN=$DOMAIN_VAL
SITE_DOMAIN=
SITE_URL=
DB_PASSWORD=$(secret)
JWT_SECRET=$(secret)
QR_SECRET=$(secret)
ADMIN_SESSION_SECRET=$(secret)

# Пока нет Mobizon: SMS-коды не отправляются, а пишутся в лог API (docker compose ... logs api | grep SMS).
# Когда будет ключ: SMS_PROVIDER=mobizon, MOBIZON_API_KEY=..., MOBIZON_SENDER=...
SMS_PROVIDER=console
MOBIZON_API_KEY=
MOBIZON_SENDER=

# Онлайн-оплата появится после договора с Kaspi; до этого абонементы продаются на ресепшене (Staff/админка).
PAYMENT_PROVIDER=kaspi
KASPI_WEBHOOK_SECRET=
FREEDOMPAY_WEBHOOK_SECRET=

FCM_SERVICE_ACCOUNT_FILE=/app/secrets/firebase-service-account.json
AI_BASE_URL=https://api.openai.com/v1
AI_API_KEY=
AI_MODEL=gpt-4o-mini
AI_VISION_MODEL=gpt-4o-mini
IAP_WEBHOOK_TOKEN=
GOOGLE_PLAY_SERVICE_ACCOUNT_FILE=/app/secrets/google-play-service-account.json
APPLE_ROOT_CA_FILES=/app/secrets/AppleRootCA-G3.cer

SENTRY_DSN=
SENTRY_ENV=production
REVIEW_PHONE=
REVIEW_CODE=
BACKUP_AT=03:30
BACKUP_KEEP_DAYS=14

TELEGRAM_BOT_TOKEN=
TELEGRAM_BOT_USERNAME=
TELEGRAM_MODE=polling
TELEGRAM_WEBHOOK_URL=
TELEGRAM_WEBHOOK_SECRET=$(secret)
EOF
  chmod 600 .env
  echo "Создан .env, адрес: $DOMAIN_VAL"
else
  # уже установлено: DOMAIN из окружения обновляет .env (переезд с sslip.io на свой домен)
  if [ -n "${DOMAIN:-}" ]; then
    sed -i "s|^DOMAIN=.*|DOMAIN=$DOMAIN|" .env
    echo "DOMAIN в .env обновлён: $DOMAIN"
  fi
  echo ".env уже есть — секреты и данные сохранены"
fi
DOMAIN_VAL="$(grep -E '^DOMAIN=' .env | cut -d= -f2-)"

say "6/7 Сборка и запуск (первый раз 3–7 минут)"
PROFILES=()
grep -qE '^TELEGRAM_BOT_TOKEN=.+' .env && PROFILES=(--profile bot)
"${COMPOSE[@]}" "${PROFILES[@]}" up -d --build --remove-orphans

echo -n "Жду, пока API станет здоровым"
for _ in $(seq 1 60); do
  if "${COMPOSE[@]}" exec -T api python -c "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8000/health/ready', timeout=4).status==200 else 1)" >/dev/null 2>&1; then
    echo " — готово"; READY=1; break
  fi
  echo -n "."; sleep 5
done
[ "${READY:-0}" = 1 ] || { "${COMPOSE[@]}" logs --tail 60 api; die "API не поднялся за 5 минут — лог выше."; }

say "7/7 Владелец и стартовые данные"
if [ ! -f "$CREDS_FILE" ]; then
  OWNER_PASS="$(openssl rand -base64 18 | tr -d '/+=\n' | cut -c1-16)"
  "${COMPOSE[@]}" exec -T api python -m app.bootstrap --login owner --password "$OWNER_PASS"
  umask 077
  cat > "$CREDS_FILE" <<EOF
Baibek Fighters — доступ (создано $(date '+%Y-%m-%d %H:%M'))
Админка: https://$DOMAIN_VAL/admin
Логин:   owner
Пароль:  $OWNER_PASS
При первом входе админка попросит включить 2FA (Google Authenticator / Яндекс Ключ).
EOF
  NEW_OWNER=1
fi

echo
"${COMPOSE[@]}" ps
cat <<EOF

────────────────────────────────────────────────────────────
  Готово.
  Сайт зала:    https://$DOMAIN_VAL/
  Админка:      https://$DOMAIN_VAL/admin
  Проверка:     https://$DOMAIN_VAL/health/ready
EOF
if [ "${NEW_OWNER:-0}" = 1 ]; then
  cat <<EOF

  Логин владельца: owner
  Пароль:          $OWNER_PASS
  (сохранён в $CREDS_FILE — перепишите в менеджер паролей и не пересылайте в чатах)
EOF
fi
cat <<EOF

  HTTPS-сертификат выпускается при первом открытии адреса (до минуты).
  Обновить приложение позже — запустить эту же команду ещё раз.
────────────────────────────────────────────────────────────
EOF
}

main "$@" </dev/null
