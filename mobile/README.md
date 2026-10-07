# Baibek Fighters — мобильное приложение клиента (Flutter)

Пакет `baibek_fighters`, applicationId / bundle id `kz.baibekfighters.app`. Контракт с бэкендом — `../docs/API.md`, ТЗ — `../docs/TZ.md` (раздел 4).

## Запуск

```
flutter pub get
flutter run -d chrome --dart-define=DEMO=true                              # демо на моках, бэкенд не нужен (вход: любой номер, код 0000)
flutter run -d chrome --dart-define=API_URL=http://localhost:8010          # боевой режим против локального бэкенда
flutter run -d emulator-5554 --dart-define=API_URL=http://10.0.2.2:8010    # эмулятор Android
```

Порт 8000 на dev-ПК занят другим проектом — бэкенд Baibek Fighters гоняем на **8010**.

## Проверки и сборки

```
flutter analyze            # 0 замечаний
flutter test               # юнит- и виджет-тесты (демо-режим)
flutter test test/api_integration_test.dart --dart-define=API_IT=true --dart-define=API_URL=http://127.0.0.1:8010   # против живого бэкенда
flutter build apk --release --dart-define=DEMO=true      # → ../dist/BaibekFighters-demo.apk
flutter build web --release --dart-define=DEMO=true
python tool/screenshots.py                               # скриншоты веб-демо → ../docs/screens/
```

## Структура `lib/`

| Папка | Что внутри |
|---|---|
| `core/` | тема (`theme/`: `AppColors`, `AppSizes`, `AppTheme`), формат денег/дат (`format.dart`), конфиг (`DEMO`, `API_URL`), переиспользуемые виджеты (`widgets/`: кольцо абонемента, огонёк стрика, «живые» кнопки, формы) |
| `models/` | модели ответов API |
| `data/` | интерфейсы репозиториев, `Api*` (HTTP, токены, автообновление) и `Demo*` (моки), локальное хранилище фото, пуши |
| `controllers/` | `ChangeNotifier`-контроллеры (сессия, главная, QR, расписание, абонементы, прогресс, ачивки, уведомления, таймер раундов) |
| `features/` | экраны по разделам ТЗ |
| `l10n/` | ru / kk (генерируется из `tool/strings.py`: `python tool/gen_l10n.py`) |

Публикация и Firebase — `../docs/PUBLISH.md`.
