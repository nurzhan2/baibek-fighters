# Развёртывание на сервере, бэкапы, мониторинг

Всё ниже проверено на уровне конфигурации (compose-файлы валидны, скрипты прогнаны на dev-БД); на настоящем сервере с доменом
прогон выполнит исполнитель после получения доступа (см. `docs/OWNER_TODO.md`).

Состав прод-стека (`backend/deploy/docker-compose.prod.yml`): **db** (PostgreSQL 16), **api** (FastAPI, один процесс uvicorn),
**caddy** (HTTPS Let's Encrypt, сжатие, заголовки), **backup** (ежедневный `pg_dump` + архив фото). Порт API наружу не открыт —
только Caddy на 80/443. У каждого сервиса лимиты памяти/CPU и ротация логов (10 МБ × 5).

## 1. Сервер и домен
* VPS в Казахстане (персональные данные хранятся в РК): Ubuntu 22.04+, 2 vCPU / 2–4 ГБ RAM / 40 ГБ SSD — хватает с большим запасом
  (см. `docs/LOADTEST.md`). Открыть порты 22, 80, 443; всё остальное закрыть (`ufw allow 22,80,443/tcp && ufw enable`).
* Домен `api.<домен>` → A-запись на IP сервера (до запуска: Caddy выпускает сертификат при первом обращении).
* Установить Docker и compose-plugin: <https://docs.docker.com/engine/install/ubuntu/>. Часовой пояс сервера не важен —
  контейнеры сами работают в `Asia/Almaty`.

## 2. Первый запуск

### 2.0. Одной командой (рекомендуется)
На чистом VPS (Ubuntu 22.04/24.04) от root:
```
curl -fsSL https://raw.githubusercontent.com/nurzhan2/baibek-fighters/main/backend/deploy/install.sh | bash
```
Скрипт `backend/deploy/install.sh` ставит Docker, включает файрвол (22/80/443) и swap 2 ГБ, клонирует репозиторий в `/opt/baibek`,
создаёт `.env` со случайными секретами, собирает и запускает стек, создаёт владельца (`owner` + случайный пароль, сохраняется
в `/root/baibek-credentials.txt`) и стартовые секции/тарифы. Пока нет домена, адрес — `https://<ip-через-дефисы>.sslip.io`
(HTTPS тоже работает). С доменом: `... | DOMAIN=api.<домен> bash`. Повторный запуск — обновление (секреты и данные сохраняются),
тем же способом переезд на свой домен. SMS до подключения Mobizon пишутся в лог (`SMS_PROVIDER=console`).

### 2.1. Вручную
```
git clone <репозиторий> /opt/baibek && cd /opt/baibek/backend/deploy
cp env.prod.example .env && nano .env        # DOMAIN, DB_PASSWORD, три секрета, ключи SMS/оплаты/ИИ
# секреты:  python3 -c "import secrets; print(secrets.token_urlsafe(48))"  — по одному на JWT_SECRET, QR_SECRET, ADMIN_SESSION_SECRET
chmod 600 .env
docker compose -f docker-compose.prod.yml up -d --build
docker compose -f docker-compose.prod.yml exec api python -m app.bootstrap --login owner --password '<пароль от 10 символов>'
```
С дефолтными/короткими секретами сервер в проде **не стартует** (так задумано). Миграции применяются при каждом старте.
После входа в `https://api.<домен>/admin` сразу включите 2FA (Меню → «Безопасность (2FA)») — в проде без неё работа в
админке для владельца и администратора закрыта.

Проверка: `https://api.<домен>/health/ready` → `{"ok":true,"db":true,...}`; `docker compose ... ps` — все сервисы `healthy`/`running`.
Swagger в проде выключен. Сканер QR в браузере (`/admin/scanner`) работает только по HTTPS (камера).

## 3. Обновление
```
cd /opt/baibek && git pull && cd backend/deploy
docker compose -f docker-compose.prod.yml up -d --build api     # миграции — при старте контейнера
```
Перед обновлением с миграциями — внеочередной бэкап (§5). Откат: `git checkout <прошлый тег>` и тот же `up -d --build api`
(миграции назад — `docker compose ... exec api alembic downgrade -1`, только если это явно указано в описании релиза).
Чтобы заставить старые версии приложения обновиться: «Настройки → Приложение → Минимальная версия приложения».

## 4. Секреты
Только в `backend/deploy/.env` и `backend/deploy/secrets/` (оба в `.gitignore`). Права на `.env` — 600, владелец root.
Файлы сервисных аккаунтов (Firebase, Google Play) — в `secrets/`, монтируются в контейнер только на чтение.
Ротация: сменить значение → `docker compose ... up -d api`. Смена `JWT_SECRET` разлогинит всех клиентов, смена `QR_SECRET` —
сделает недействительными только открытые QR (живут 60 с), смена `ADMIN_SESSION_SECRET` — завершит сессии админки.

## 5. Бэкапы
Контейнер `backup` делает дамп **сразу при старте** и далее каждые сутки в `BACKUP_AT` (по умолчанию 03:30 Алматы):
* `db-ГГГГММДД-ЧЧММСС.dump` — `pg_dump -Fc` (сжатый, восстанавливается `pg_restore`);
* `uploads-….tar.gz` — архив загруженных фото;
* хранится `BACKUP_KEEP_DAYS` суток (14), старые удаляются сами; оборванные `.part` не считаются бэкапом.

```
docker compose -f docker-compose.prod.yml logs --tail 20 backup          # видно «[backup] OK …»
docker compose -f docker-compose.prod.yml exec backup bash /scripts/backup.sh   # внеочередной
docker compose -f docker-compose.prod.yml exec backup ls -lh /backups
```
**Проверка восстановления** (раз в месяц и после любых работ с БД) — разворачивает последний дамп во временную базу, сверяет
таблицы и количество строк с боевой, удаляет временную базу; боевая не затрагивается:
```
docker compose -f docker-compose.prod.yml exec backup bash /scripts/restore_check.sh
# ... ВОССТАНОВЛЕНИЕ ПРОШЛО УСПЕШНО
```
**Реальное восстановление** (авария): остановить api (`stop api`), `docker compose exec backup bash -c 'dropdb -h db -U baibek baibek && createdb -h db -U baibek baibek && pg_restore --no-owner -h db -U baibek -d baibek /backups/db-….dump'`,
запустить api. Фото: `tar -xzf uploads-….tar.gz -C <каталог тома uploads>`.

### 5.1. Копия вне сервера (обязательно)
Бэкап на том же диске не спасает от потери сервера. Минимум — раз в сутки копировать том `backups` на другое место:
* простейший вариант: ещё один cron на **другой машине** — `rsync -a root@сервер:/var/lib/docker/volumes/deploy_backups/_data/ ~/baibek-backups/`;
* или `rclone` в Google Drive/S3 (`rclone sync /var/lib/docker/volumes/deploy_backups/_data remote:baibek-backups`) из cron на сервере.
Это нужно настроить один раз при выкатке (в `OWNER_TODO.md` — пункт «куда складывать копии»).

## 6. Staging
Проверка обновлений до прода: `backend/deploy/docker-compose.staging.yml` + `env.staging.example`.
```
cd backend/deploy && cp env.staging.example .env.staging && nano .env.staging
docker compose -p bf-staging --env-file .env.staging -f docker-compose.staging.yml up -d --build
docker compose -p bf-staging --env-file .env.staging -f docker-compose.staging.yml exec api python -m app.seed --i-know-this-is-demo
```
`APP_ENV=staging` — всё как в проде (секреты обязательны, лимиты и согласия включены), но оплата `mock`, SMS в лог, подписку ИИ
можно проверять без магазина. Домен `staging.<домен>` → тот же сервер; порты 80/443 заняты прод-Caddy, поэтому либо отдельный
дешёвый VPS (рекомендуется), либо `STAGING_HTTP_PORT/STAGING_HTTPS_PORT` и проксирование через прод-Caddy
(`staging.<домен> { reverse_proxy host.docker.internal:8080 }`). Мобильное приложение для проверки собирается с
`--dart-define=API_URL=https://staging.<домен>`.

## 7. Мониторинг и алерты
1. **Внешний пинг (рекомендуется, бесплатно)** — UptimeRobot (<https://uptimerobot.com>): New monitor → HTTP(s),
   URL `https://api.<домен>/health/ready`, интервал 5 минут, ключевое слово `"ok":true`. Alert contacts: e-mail владельца и
   Telegram (Integrations → Telegram → `@uptimerobot_bot`). `/health/ready` проверяет и базу: при падении PostgreSQL вернёт 503.
2. **Свой Telegram-бот (если UptimeRobot не подходит)** — `backend/deploy/monitor/alert_telegram.sh`: создайте бота у `@BotFather`,
   добавьте его в чат, узнайте chat id (`https://api.telegram.org/bot<TOKEN>/getUpdates`), добавьте в cron на **отдельной машине**
   (иначе при падении сервера алерт тоже не уйдёт):
   `* * * * * TG_TOKEN=… TG_CHAT=… URL=https://api.<домен>/health/ready /path/alert_telegram.sh`.
   Сообщает о падении (после двух неудач подряд) и о восстановлении.
3. **Sentry (ошибки в коде)** — <https://sentry.io> → создать проект «FastAPI» (бэкенд) и «Flutter» (приложения), скопировать DSN:
   бэкенд — `SENTRY_DSN` в `.env`; приложения — при сборке `--dart-define=SENTRY_DSN=https://…`. Персональные данные в Sentry не
   отправляются (`send_default_pii=false`, телефоны, токены и тела запросов вычищаются). Без DSN Sentry полностью выключен.
4. **Диск и контейнеры**: `docker compose ps`, `docker stats --no-stream`, `df -h`. Алерт на заполнение диска — через UptimeRobot
   нельзя, поэтому раз в неделю смотреть `df -h` (объём логов ограничен ротацией, бэкапы — 14 суток).

## 8. Логи
* Контейнеры: `docker compose -f docker-compose.prod.yml logs -f --tail 100 api` (ротация json-file 10 МБ × 5).
* Файл приложения `/app/logs/api.log` (том `applogs`) — ротация 10 МБ × 5; access-лог Caddy — `/data/access.log` в томе `caddy_data` (10 МБ × 5, 30 суток).
* Телефоны в логах маскируются (`+7701***4567`) на уровне приложения.

## 9. Ресурсы и масштаб
Один процесс API выдерживает пик зала (см. `docs/LOADTEST.md`). Если когда-нибудь не хватит — сначала вертикально
(CPU/RAM), затем `uvicorn --workers N`; при нескольких воркерах лимиты запросов и одноразовость QR, хранящиеся в памяти
процесса, надо вынести в Redis/БД (отмечено в `docs/RELEASE_STATUS.md`).

## 10. CI
`.github/workflows/ci.yml` — на каждый push/PR: миграции на чистой БД, `pytest`, `pip-audit`, `flutter analyze`, `flutter test`,
сборка демо-APK клиента и Staff (артефакты 14 дней во вкладке Actions). Для работы нужен репозиторий на GitHub; секреты не требуются.

## 11. Telegram-бот (s17)
Сервис `bot` (тот же образ, что `api`, команда `python -m app.tgbot`) описан в `docker-compose.prod.yml` с профилем `bot`: без токена не стартует.
```
# в .env: TELEGRAM_BOT_TOKEN, TELEGRAM_BOT_USERNAME (см. env.prod.example и docs/OWNER_TODO.md)
docker compose -f docker-compose.prod.yml --profile bot up -d bot
docker compose -f docker-compose.prod.yml logs --tail 30 bot        # «бот запущен (long polling)»
```
Бот читает очередь `tg_outbox` из той же БД: уведомления отправляются с повторами, при сбое Telegram очередь копится и уходит позже
(`SELECT status, count(*) FROM tg_outbox GROUP BY 1;` — `pending` растёт = бот лежит или Telegram недоступен). Ежедневный отчёт — в 22:00
Алматы (настраивается в админке). Режим webhook: `TELEGRAM_MODE=webhook` + `TELEGRAM_WEBHOOK_URL=https://api.<домен>/tg/webhook`; Caddy уже
проксирует `/tg/webhook` на `bot:8081`. Обновление бота — вместе с api: `up -d --build api bot`.
