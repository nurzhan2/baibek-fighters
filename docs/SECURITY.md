# Безопасность — что сделано и как проверять (s15)

## 1. Сводка мер
| Область | Что сделано | Где в коде / как проверить |
|---|---|---|
| Лимиты запросов | Вход по SMS (1/мин и 5/час на номер, 20/час на IP, перебор кода — 10 неудач/час), проверка кода (60/10 мин с IP), refresh (60/мин), вход сотрудника (40/10 мин), скан QR (90/мин), ручная отметка (60/мин), ИИ (40/мин, фото еды — 10/мин). Включены в проде автоматически (`RATE_LIMIT`), в dev выключены | `app/services/ratelimit.py` (`limiter`), `tests/test_s15_prod.py`, `tests/test_security.py` |
| Блокировка подбора | Вход в админку и в Staff: 8 неудач за 15 мин блокируют и IP, и логин (даже при верном пароле); то же для кода 2FA | `pages_core.py`, `routers/staff.py` |
| 2FA (TOTP) | Для владельца и администратора веб-админки; в проде без включённой 2FA доступна только страница настройки; код одноразовый (защита от повтора), отключение — только с паролем и кодом; владелец может сбросить 2FA сотрудника | `pages_security.py`, `services/totp.py`, `ADMIN_2FA` |
| Заголовки | CSP админки (скрипты/стили/изображения только свои, `frame-ancestors 'none'`), X-Frame-Options DENY, HSTS (прод), nosniff, Referrer-Policy, Permissions-Policy (камера только для сканера), `Cache-Control: no-store` на страницах админки; Caddy дублирует HSTS | `app/main.py` (`security_headers`), `deploy/Caddyfile` |
| Сторонние скрипты | Сканер больше не грузит `html5-qrcode` с CDN (unpkg) — файл лежит в `admin/static/vendor/` | тест `test_scanner_has_no_cdn_dependency` |
| CORS | В проде `*` игнорируется, разрешены только домены из `CORS_ORIGINS` | `Settings.cors_origin_list` |
| CSRF | Токен в сессии на каждый POST админки (форма или заголовок), сессия обновляется при входе, cookie `Secure`+`SameSite=Lax` в проде | `admin/common.py` (`verify_csrf`) |
| Секреты | Только из env; прод не стартует с дефолтными/короткими секретами; `.env`, ключи и `secrets/` в `.gitignore`; Dockerfile без секретов, процесс не от root | `Settings.insecure_defaults`, `Dockerfile` |
| Права эндпоинтов | Тест-матрица ролей: каждый маршрут API и админки проверяется автоматически (маршруты берутся из приложения — новый открытый эндпоинт ломает тест) | `tests/test_role_matrix.py` |
| Вебхуки | Google Play — секрет в URL (constant-time сравнение) + перечитывание состояния из Play API; Apple — подпись JWS, цепочка до корня Apple; Kaspi/Freedom Pay — HMAC-SHA256 сырого тела (`X-Signature`), без секрета приём выключен (503), сверка суммы, идемпотентность | `routers/webhooks.py`, `routers/billing.py`, тесты `test_iap.py`, `test_s15_prod.py` |
| Логи | Телефоны маскируются (`+7701***4567`) во всех обработчиках логов и в Sentry; тела запросов, cookies и заголовки авторизации в Sentry не уходят | `app/observability.py` |
| Данные пользователя | Удаление аккаунта (стирание ПД), выгрузка «Скачать мои данные», согласия с версией и временем | `routers/me.py`, `services/account_export.py` |
| QR | HMAC-токен, живёт 60 с, одноразовый | `security.py` |
| Пароли | PBKDF2-SHA256 200 000 итераций; пароль сотрудника — от 8 символов | `security.py` |
| Загрузки | Проверка настоящего формата изображения, ограничение размера, отдельный CSP для `/uploads` | `services/uploads.py` |

## 2. Аудит зависимостей
**Бэкенд (`pip-audit -r requirements.txt`, 11.10.2026):** до обновления — известные уязвимости в `starlette 0.41.3`, `pillow 11.1.0`,
`pyjwt 2.10.1`, `python-multipart 0.0.20`, `jinja2 3.1.5`. Обновлены и закреплены в `requirements.txt`:
`fastapi 0.143.0`, `starlette 1.7.0`, `PyJWT 2.15.1`, `Pillow 12.3.0`, `python-multipart 0.0.32`, `jinja2 3.1.6`, `uvicorn 0.54.0`.
Итог: **«No known vulnerabilities found»**. В CI `pip-audit` запускается на каждый push (информационно). Повторять раз в месяц.

**Мобильное приложение:** `flutter pub outdated` — результат и решения в `docs/RELEASE_STATUS.md` (раздел «Зависимости Flutter»).

## 3. Как проверить вручную
```
cd backend && .venv\Scripts\pytest -q tests/test_s15_prod.py tests/test_role_matrix.py tests/test_security.py
.venv\Scripts\pip-audit -r requirements.txt
curl -sI https://api.<домен>/admin/login | findstr /i "content-security strict frame"   # заголовки в проде
```

## 4. Известные ограничения (честно)
* Лимиты запросов и одноразовость QR хранятся **в памяти одного процесса**. При запуске нескольких воркеров/серверов их нужно перенести в
  Redis/БД. Сейчас прод — один процесс, этого достаточно (`docs/DEPLOY.md` §9).
* 2FA есть в веб-админке; вход в приложение **Baibek Staff** — телефон/логин + пароль с блокировкой подбора и отзывом токенов
  (токены Staff живут 30 суток, `logout` и смена пароля/роли отзывают их). Второй фактор в Staff — возможное развитие.
* Приложение клиента входит по SMS-коду (4 цифры) — защита от подбора построена на лимитах (10 неудач/час на номер). Если зал станет
  мишенью, увеличить длину кода до 6 цифр (меняется в `routers/auth.py` и тексте SMS).
* Сброс 2FA у самого владельца через админку невозможен (некому сбрасывать): делается командой на сервере —
  `docker compose exec db psql -U baibek -c "UPDATE staff SET totp_enabled=false, totp_secret=NULL WHERE login='owner'"`.
* CSP админки разрешает `'unsafe-inline'` для скриптов и стилей (в шаблонах есть небольшие встроенные блоки); вынос во внешние файлы +
  nonce — возможное усиление.
* Юридические тексты — черновики-шаблоны, их должен проверить юрист РК (`backend/app/legal/README.md`).
