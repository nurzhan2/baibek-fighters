# Baibek Fighters

Приложение для бойцовского зала: вход по динамическому QR, абонементы, расписание, стрик и ачивки, прогресс, таймер раундов, ИИ-помощник. Состав: Flutter-приложение клиента (`mobile/`), FastAPI-бэкенд с веб-админкой и сканером QR (`backend/`), документы (`docs/`). Полное ТЗ — `docs/TZ.md`, API — `docs/API.md`, ревизия — `docs/REVIEW.md`, публикация и деплой — `docs/PUBLISH.md`.

## Показать тренеру за 1 минуту (без бэкенда)
Установить `dist/BaibekFighters-demo.apk` на Android. Вход: любой номер, код `0000` (номер `+77011000001` — сразу на главную). Или в браузере: `cd mobile && flutter run -d chrome --dart-define=DEMO=true`.

## Запустить всё за 5 минут (Windows)
```
# 1. БД (порт 5433)
cd backend && docker compose up -d db
# 2. Бэкенд
python -m venv .venv && .venv\Scripts\pip install -r requirements.txt -r requirements-dev.txt
copy .env.example .env
.venv\Scripts\alembic upgrade head && .venv\Scripts\python -m app.seed
.venv\Scripts\uvicorn app.main:app --reload --port 8010
# Сайт зала (s16): http://localhost:8010/ и /kk
# 3. Админка: http://localhost:8010/admin (демо-логин owner / owner123 (после сида; на проде владельца создаёт `python -m app.bootstrap`)), сканер — /admin/scanner
# 4. Приложение
cd ..\mobile && flutter pub get
flutter run -d chrome --dart-define=API_URL=http://localhost:8010     # эмулятор Android: http://10.0.2.2:8010
```
В dev-режиме SMS-код всегда `0000`. Порт 8000 на этом ПК занят другим проектом — используйте 8010.

## Проверки
```
cd backend && .venv\Scripts\pytest -q                                 # тесты бэкенда
cd backend && .venv\Scripts\python scripts\e2e_scenario.py            # сквозной сценарий на живом сервере
cd mobile && flutter analyze && flutter test
```

## Сборки
```
flutter build apk --release --dart-define=DEMO=true                                  # демо-APK
flutter build appbundle --release --dart-define=API_URL=https://api.<домен>          # AAB для Google Play
```
Готовые файлы — в `dist/` (не в git). Подпись Android, Firebase, iOS, тексты магазина, деплой на VPS с HTTPS — `docs/PUBLISH.md`.
