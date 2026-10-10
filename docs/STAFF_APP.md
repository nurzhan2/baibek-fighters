# Baibek Staff — приложение для администраторов и тренеров (s10)

Отдельное приложение в том же Flutter-проекте `mobile/`: своя точка входа `lib/main_staff.dart`, свой код в `lib/staff/`,
общие тема, виджеты (плавающий таб-бар s9, плитки, кнопки), API-клиент и строки l10n (ключи `st*`, источник — `tool/strings_staff.py`).
Бэкенд — `/api/v1/staff/*` (контракт — `docs/API.md` §11), права проверяет сервер.

## Что умеет
| Экран | Что делает |
|---|---|
| Вход | телефон (в любом формате) или логин из админки + пароль; телефон сотруднику задаёт владелец («Сотрудники и роли») |
| Сегодня | отметки за день (кто, когда, QR/вручную, кто отметил), касса за день по способам оплаты, продажи, быстрые действия |
| Сканер (круглая кнопка таб-бара) | камера всегда активна; результат на весь экран — зелёный «Отмечен» / красный «Не пропускать» + причина, фото/инициалы, имя, секция, остаток, стрик; звук + вибрация; авто-возврат через 2.6 с (или тап); фонарик; экран не гаснет |
| Клиенты | поиск по имени/цифрам телефона, новый клиент по телефону, карточка: позвонить / WhatsApp, отметить вручную (с подтверждением), продать, абонементы, дети/родитель, история посещений, платежи, заметки сотрудников |
| Продажа | клиент (или новый) → тариф → наличные / Kaspi перевод / Kaspi QR → сумма (можно изменить) → комментарий → подтверждение → чек; клиенту пуш «Абонемент оформлен» |
| Группы | занятия дня (тренер — только свои), текущее/ближайшее подсвечено; группа: «Ждём» / «Пришли», отметить выбранных списком |
| Профиль | роль и права, язык (рус./қаз.), выход (отзывает токены на сервере) |

### Роли
* **Владелец / администратор** — всё: сканер, продажи, касса, все группы и клиенты.
* **Тренер** — сканер и отметки только своих секций (чужой клиент → «Клиент другой группы — отметит администратор», без списания), группы — только занятия, которые он ведёт; **денег не видит** (нет кассы, сумм, платежей, продаж). Сотрудник-тренер привязывается к карточке тренера в админке.

### Надёжность на ресепшене
* **Двойной скан:** пока идёт проверка или показан результат — новые коды игнорируются; тот же QR сразу после возврата к камере игнорируется ещё 6 с; на сервере — одна отметка на секцию в день и одноразовый QR (`qr_used`).
* **Плохой интернет:** понятный экран «Нет связи с сервером» и «Повторить». Каждая попытка несёт `request_id`: если первый запрос дошёл, а ответ потерялся, повтор вернёт тот же результат — без двойного списания и без второго платежа (продажа хранит `request_id` в `payments.external_id`).
* **Журнал:** каждое действие (вход, отметка, отказ скана, продажа, новый клиент, ребёнок, заметка, выход) — в `audit_log` c `source=staff_app`; видно в админке «Журнал действий» (колонка «Где»).

## Запуск и сборка
```
cd mobile
flutter run -t lib/main_staff.dart --flavor staff --dart-define=DEMO=true              # демо без бэкенда
flutter run -t lib/main_staff.dart --flavor staff --dart-define=API_URL=http://10.0.2.2:8010   # эмулятор + локальный бэкенд
flutter build apk --release --flavor staff -t lib/main_staff.dart --dart-define=DEMO=true --target-platform android-arm64   # → dist/BaibekStaff-demo-arm64.apk
flutter build appbundle --release --flavor staff -t lib/main_staff.dart --dart-define=API_URL=https://<домен API>        # → dist/BaibekStaff-release.aab
```
Клиентское приложение собирается как раньше, **без** `--flavor` (в `pubspec.yaml` `default-flavor: client`).

Вход в демо: `admin` — администратор, `trainer` — тренер, пароль любой. Демо-клиенты — «Демо-клиент 1…8» и «Демо-ребёнок 1», телефоны-заглушки `+7 700 000 00 0N` (личных данных нет). В эмуляторе камеры нет — на экране сканера кнопки «Демо: успешный скан» / «Демо: отказ»; на телефоне демо-сканер принимает и настоящий QR из демо-сборки клиентского приложения.

Вход на локальном бэкенде (после `python -m app.seed`): `admin` / `admin123`, `owner` / `owner123`, `trainer1` / `trainer123`.

## Android
* Флейворы в `android/app/build.gradle.kts`: `client` (`kz.baibekfighters.app`, «Baibek Fighters») и `staff` (`kz.baibekfighters.staff`, «Baibek Staff»); название — `@string/app_name` из `resValue`.
* Камера (`CAMERA`) — только у `staff` (`src/staff/AndroidManifest.xml`); у `client` разрешение удаляется (`src/client/AndroidManifest.xml`), как было до s10.
* Иконка-вариант: тот же круг «BF» в лайм-градиенте с плашкой STAFF — `assets/icon/icon_staff.png`, ресурсы `android/app/src/staff/res` (обычная и адаптивная). Перегенерировать: `python tool/gen_staff_icon.py`.
* Сканер — `mobile_scanner` (CameraX + ML Kit, модель встроена в APK: работает без Google Play-сервисов и без загрузки модели при первом скане). В флейвор `client` движок ML Kit и модели не попадают (`androidComponents.onVariants` в `build.gradle.kts`) — клиентский APK не вырос.
* Подпись — тот же `android/key.properties`, что у клиента (можно один ключ на оба приложения).

## iOS (собрать можно только на macOS — на Windows не проверялось)
В проекте добавлена общая схема `client` (копия `Runner`) — нужна, потому что `default-flavor: client` действует и для iOS. Для отдельного приложения Baibek Staff в Xcode:
1. `Runner` → Project → Info → Configurations: продублировать `Debug`, `Release`, `Profile` как `Debug-staff`, `Release-staff`, `Profile-staff` (а существующие можно переименовать в `Debug-client`… или оставить — Flutter возьмёт базовые).
2. Target `Runner` → Build Settings для `*-staff`: `PRODUCT_BUNDLE_IDENTIFIER = kz.baibekfighters.staff`, `PRODUCT_NAME`/`Display Name` = `Baibek Staff`, `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon-staff` (добавить набор иконок из `assets/icon/icon_staff.png`, например через `flutter_launcher_icons` с отдельным конфигом).
3. Product → Scheme → Manage Schemes: продублировать `client` → `staff`, в нём Run/Test/Analyze = `Debug-staff`, Profile = `Profile-staff`, Archive = `Release-staff`; отметить Shared.
4. В `Info.plist` уже есть `NSCameraUsageDescription`; для staff-конфигураций можно задать свой текст через `INFOPLIST_KEY_NSCameraUsageDescription` = «Камера нужна, чтобы сканировать QR клиентов на входе».
5. Сборка: `flutter build ipa --flavor staff -t lib/main_staff.dart --dart-define=API_URL=https://<домен API>`.
6. В App Store Connect — отдельное приложение с bundle id `kz.baibekfighters.staff` (внутреннее, можно распространять через TestFlight / Apple Business Manager без публичной витрины).
