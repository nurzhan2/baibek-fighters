# Публикация и подключение Firebase (мобильное приложение)

Пакет приложения: `kz.baibekfighters.app` (Android `applicationId`, iOS bundle id). Название — «Baibek Fighters».

## 1. Сборки

```
cd mobile
flutter pub get
# демо без бэкенда (для показа тренеру)
flutter build apk --release --dart-define=DEMO=true
flutter build web --release --dart-define=DEMO=true
# боевая сборка, адрес API — без /api/v1
flutter build apk --release --dart-define=API_URL=https://api.example.kz
flutter build appbundle --release --dart-define=API_URL=https://api.example.kz     # для Google Play
flutter build ipa --release --dart-define=API_URL=https://api.example.kz           # только на macOS
```

* Эмулятор Android видит ПК как `http://10.0.2.2:<порт>`; на этом ПК бэкенд Baibek Fighters — порт **8010** (8000 занят другим проектом).
* В релизе обязателен **https** на API. Для `http` (dev) в манифесте Android включён `usesCleartextTraffic` — перед публикацией в Google Play уберите этот флаг (`mobile/android/app/src/main/AndroidManifest.xml`).
* Иконка и сплэш: `dart run flutter_launcher_icons` и `dart run flutter_native_splash:create` (исходники — `mobile/assets/icon/`). Замена на настоящее лого: подставьте `icon.png` (1024×1024) и `icon_fg.png` (прозрачный фон) и перегенерируйте.
* Язык интерфейса — ru/kk, строки в `mobile/tool/strings.py` → `python tool/gen_l10n.py` (генерирует `lib/l10n/*.arb` и `S`).

## 2. Подпись Android

1. `keytool -genkey -v -keystore baibek-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias baibek`
2. Создайте `mobile/android/key.properties` (в git **не** коммитить):
   ```
   storePassword=...
   keyPassword=...
   keyAlias=baibek
   storeFile=C:\\path\\to\\baibek-release.jks
   ```
3. В `mobile/android/app/build.gradle.kts` подключите `signingConfigs.release` из `key.properties` (по умолчанию релиз подписывается debug-ключом — для магазина не годится).
4. Google Play: аккаунт разработчика ($25), `flutter build appbundle`, политика конфиденциальности, анкета Data Safety (данные: телефон, имя, дата рождения, вес/замеры, фото профиля; камера — только для фото профиля и «до/после», фото «до/после» хранятся только на устройстве).

## 3. iOS / App Store

* Сборка — на Mac (есть MacBook M2) или Codemagic. Откройте `mobile/ios/Runner.xcworkspace`, выберите Team, bundle id `kz.baibekfighters.app`.
* Apple Developer — $99/год. Удаление аккаунта в приложении уже есть (Профиль → «Удалить аккаунт», `DELETE /me`) — требование App Store.
* В `Info.plist` уже заданы тексты `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` (фото профиля и «до/после»).
* Для пушей включите capability **Push Notifications** и **Background Modes → Remote notifications**, загрузите APNs-ключ в Firebase (шаг 4).

## 4. Подключение Firebase (пуш-уведомления)

Приложение собирается и работает и **без** Firebase: инициализация в `lib/data/push_service.dart` обёрнута в `try/catch`, при ошибке флаг `PushService.available = false`, лента уведомлений (`/notifications`) остаётся рабочей. Чтобы заработали пуши:

1. [console.firebase.google.com](https://console.firebase.google.com) → создать проект «Baibek Fighters».
2. **Android**: добавить приложение с пакетом `kz.baibekfighters.app` → скачать `google-services.json` → положить в `mobile/android/app/`.
   Подключить плагин (один раз):
   * `mobile/android/settings.gradle.kts` → в блок `plugins { ... }` добавить `id("com.google.gms.google-services") version "4.4.2" apply false`;
   * `mobile/android/app/build.gradle.kts` → в `plugins { ... }` добавить `id("com.google.gms.google-services")`.
3. **iOS**: добавить приложение с bundle id `kz.baibekfighters.app` → скачать `GoogleService-Info.plist` → добавить в Xcode в `Runner` (галочка «Copy items if needed»). В Firebase → Project settings → Cloud Messaging загрузить APNs Authentication Key (.p8).
4. Альтернатива «в одну команду»: `dart pub global activate flutterfire_cli && flutterfire configure --project=<id>` — создаст `firebase_options.dart`; тогда в `PushService.init` вызовите `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`.
5. **Бэкенд**: Firebase → Project settings → Service accounts → «Generate new private key» → файл сохранить на сервере, в `backend/.env` указать `FCM_SERVICE_ACCOUNT_FILE=/path/to/service-account.json` (см. `docs/DECISIONS.md`, раздел «Напоминания и пуши»).
6. Проверка: войти в приложение → в таблице `device_tokens` появится токен (`POST /devices` вызывается после входа и при обновлении токена) → в админке «Рассылки» отправить тест.
7. Web-пуши не поддерживаются в этой версии (на вебе `PushService` просто отключается).

## 5. Что нужно от зала до публикации

Лого и фирменные цвета (замена иконки; цвета интерфейса — константы `AppColors`), фото тренеров и тексты «О зале» (заводятся в админке и приходят из `/config`), реквизиты Kaspi Pay / Freedom Pay (оплата в приложении сейчас — `mock`-провайдер сервера), домен с https для API и админки, политика конфиденциальности (URL для магазинов).
