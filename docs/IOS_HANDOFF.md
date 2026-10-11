# iOS: сборка и выпуск в TestFlight / App Store — инструкция для исполнителя с MacBook

Для кого: человек с MacBook, который слабо знаком с Xcode. Пишем максимально подробно: что нажать, что ввести, что должно получиться.
Приложений **два**, из одного репозитория (папка `mobile/`):

| | Baibek Fighters (клиент) | Baibek Staff (сотрудники) |
|---|---|---|
| Bundle ID | `kz.baibekfighters.app` | `kz.baibekfighters.staff` |
| Точка входа Flutter | `lib/main.dart` (по умолчанию) | `lib/main_staff.dart` |
| Flavor / схема Xcode | `client` (уже есть в проекте) | `staff` (**нужно создать**, см. раздел 8) |
| Распространение | публичный App Store | TestFlight / Unlisted (без витрины) |
| Push (Firebase) | да | в коде нет (на будущее) |
| Подписка ИИ (IAP) | да (`ai_monthly`, `ai_yearly`) | нет |

> **Важно: iOS-сборка на момент написания ни разу не проверялась** — проект разрабатывался на Windows (`docs/STAFF_APP.md`: «собрать можно только на macOS — на Windows не проверялось»). Поэтому раздел «Что нужно подготовить в проекте» (раздел 3) — это реальные шаги, а не формальность. Если что-то не собирается, смотрите раздел 14 и пишите владельцу/разработчику с текстом ошибки.

---

## Чек-лист (пройти по порядку)

- [ ] 1. Получить от владельца всё из раздела «Что должен прислать владелец» (ниже)
- [ ] 2. Установить Xcode, Command Line Tools, Homebrew, CocoaPods, Flutter (раздел 4)
- [ ] 3. Склонировать репозиторий, `flutter doctor` без красных крестов (раздел 5)
- [ ] 4. Войти в Apple Developer, проверить роль (раздел 6)
- [ ] 5. Создать два App ID (Identifiers) с нужными capabilities (раздел 7)
- [ ] 6. Создать APNs-ключ `.p8`, загрузить в Firebase (раздел 9)
- [ ] 7. Положить `GoogleService-Info.plist` клиента в проект (раздел 9)
- [ ] 8. Создать приложения в App Store Connect (раздел 10)
- [ ] 9. Создать подписки `ai_monthly` / `ai_yearly` и sandbox-тестера (раздел 11)
- [ ] 10. Настроить подпись и capabilities клиента в Xcode (раздел 12)
- [ ] 11. Подготовить проект: Podfile, `Info.plist`, entitlements (раздел 3)
- [ ] 12. Собрать клиент (`flutter build ipa`) и загрузить в TestFlight (разделы 13–14)
- [ ] 13. Настроить схему `staff`, собрать и загрузить Staff (раздел 8)
- [ ] 14. Внутреннее тестирование, затем заполнение карточки, приватность, скриншоты (разделы 15–16)
- [ ] 15. Отправить на ревью, ответить на вопросы ревьюера (раздел 17–18)
- [ ] 16. Закоммитить изменения проекта в отдельную ветку и отправить владельцу (раздел 5)

---

## Что должен прислать владелец (запросите заранее — без этого вы встанете)

| № | Что | Зачем / куда |
|---|---|---|
| 1 | Доступ к **Apple Developer** (приглашение на Apple ID исполнителя, роль **Admin** или хотя бы **App Manager + Developer** с доступом к «Certificates, Identifiers & Profiles») | создание App ID, сертификатов, APNs-ключа, приложений |
| 2 | **Team ID** (10 символов, например `ABCDE12345`) — Developer → Membership details | выбор Team в Xcode, ключ APNs |
| 3 | Подтверждение, что **Paid Applications Agreement** подписано, указаны банк и налоги (Business → Agreements, Tax, and Banking) | без этого нельзя создавать платные подписки |
| 4 | Доступ к **Firebase-проекту** (роль Editor) или готовые `GoogleService-Info.plist` для `kz.baibekfighters.app` (и, если есть, для `kz.baibekfighters.staff`) | пуши клиента |
| 5 | **Боевой домен API**: `https://api.<домен>` (без `/api/v1`) | аргумент `--dart-define=API_URL=…` |
| 6 | **Тестовый аккаунт для ревью**: `REVIEW_PHONE`, `REVIEW_CODE`, логин и пароль сотрудника для Staff | поля «Sign-in» (см. `docs/store/review_notes.md`) |
| 7 | Контакты: `{поддержка e-mail}`, `{сайт}`, телефон для связи с ревью Apple (поле Contact Information), фамилия/имя контактного лица | карточка, App Review Information |
| 8 | Подтверждение, что на сервере: включён и работает HTTPS, открыты `/legal/privacy`, `/legal/offer` (и `/legal/terms`), в админке заполнены оферта и политика; настроен `/webhooks/app-store` | требования ревью и подписок |
| 9 | Финальные **иконка 1024×1024** (PNG, без прозрачности) и логотип — иначе остаётся временная «BF» | иконка и сплэш |
| 10 | Скриншоты (`docs/store/screenshots/`) или разрешение сделать самому на симуляторе | карточка |
| 11 | Реквизиты юрлица/ИП для поля «Seller» (как отобразится в App Store) | название продавца |
| 12 | Секретный ключ In-App Purchase (`.p8`), Key ID, Issuer ID — **передавать в защищённом канале, не в чате и не в git** | серверу, для проверки подписок (`docs/OWNER_TODO.md`, s12) |

Ничего секретного (ключи `.p8`, пароли, `GoogleService-Info.plist`) **не коммитить** в git (`GoogleService-Info.plist` уже в `.gitignore`).

---

## 1. Как это устроено (коротко)

* Flutter-приложение: Dart-код общий; папка `mobile/ios/` — тонкая оболочка Xcode (`Runner.xcworkspace`).
* Версия приложения берётся из `mobile/pubspec.yaml` (`version: 1.0.0+1` — «1.0.0» это версия для пользователя, «1» — номер сборки). Можно задавать флагами `--build-name` и `--build-number`.
* Минимальная версия iOS в проекте: **iOS 15.0** (`IPHONEOS_DEPLOYMENT_TARGET = 15.0` в `Runner.xcodeproj`).
* Xcode-проект сейчас: схемы `Runner` и `client`; **настроек подписи (Team) нет**, `Podfile` в репозитории **отсутствует** (создаётся Flutter при первой сборке), файла `Runner.entitlements` нет (Xcode создаст при добавлении capabilities), ключей Push/Background Modes в `Info.plist` нет.

## 2. Что нужно подготовить в проекте («подготовка нужна») — сводка пробелов

Это сделать на Mac в разделах 3, 8 и 12. Пока не сделано — iOS-сборки «как есть» быть не может:

| № | Что | Где |
|---|---|---|
| П1 | `Podfile`: платформа iOS 15.0 (+ карта конфигураций для Staff) | раздел 3 |
| П2 | `Runner.entitlements` (Push `aps-environment`) и Background Modes → Remote notifications | раздел 12 |
| П3 | `Info.plist`: добавить `ITSAppUsesNonExemptEncryption = false` | раздел 3 |
| П4 | Для Staff: конфигурации `Debug/Profile/Release-staff`, схема `staff`, bundle id, имя, иконка `AppIcon-staff`, текст камеры | раздел 8 |
| П5 | Тексты `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` на английском (сейчас только русский) | раздел 3 |
| П6 | `GoogleService-Info.plist` | раздел 9 |
| П7 | `DEVELOPMENT_TEAM` (Team) в Xcode | раздел 12 |

---

## 3. Установка и подготовка (делается один раз)

### 3.1 Что установить

1. **macOS** актуальной версии, **Xcode** — из Mac App Store (≈ 10–15 ГБ, качается долго). Для загрузки в App Store нужна версия Xcode, которую сейчас требует Apple (на 10.2026 — проверьте на https://developer.apple.com/news/upcoming-requirements/ ; обычно «последний мажорный релиз Xcode»). Запустите Xcode один раз, согласитесь с лицензией, дождитесь «Installing components».
2. Выбрать Command Line Tools и принять лицензию (Терминал):
   ```
   sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
   sudo xcodebuild -runFirstLaunch
   sudo xcodebuild -license accept
   ```
3. **Симулятор iOS**: Xcode → Settings → Components (или Platforms) → скачать iOS Simulator Runtime (последний).
4. **Homebrew** (если нет): команда с https://brew.sh, затем (на M-чипах) `eval "$(/opt/homebrew/bin/brew shellenv)"`.
5. **Git**: `git --version` (если нет — macOS предложит поставить Command Line Tools).
6. **CocoaPods**: `brew install cocoapods` (проверка `pod --version`). Не ставить через `sudo gem install`, если уже стоит через brew.
7. **Flutter**: версия проекта — **Flutter 3.47 / Dart 3.13** (`pubspec.yaml: sdk: ^3.13.0`). Установка: https://docs.flutter.dev/install/macos (скачать SDK, распаковать, добавить в `PATH`) или `brew install --cask flutter` (проверить, что получилась 3.47+).
   ```
   flutter --version      # должно быть 3.47.x
   ```

### 3.2 Клонирование

```
cd ~/Developer          # любая папка
git clone <URL репозитория> baibek_fighters
cd baibek_fighters
git checkout -b ios-setup      # все изменения делаем в отдельной ветке
cd mobile
flutter pub get
```

### 3.3 flutter doctor

```
flutter doctor -v
```
Нужны зелёные пункты: Flutter, Xcode, CocoaPods, Connected device / iOS Simulator. Android toolchain на Mac **не нужен** — красный крест у Android можно игнорировать.

### 3.4 Первая «пробная» сборка: создаёт Podfile

```
cd mobile
flutter build ios --release --no-codesign --flavor client --dart-define=API_URL=https://api.example.kz
```
Первый запуск долгий (скачиваются Pods). Скорее всего он **упадёт** на этапе CocoaPods с текстом вроде «required a higher minimum deployment target» — это ожидаемо (П1), идём дальше:

1. Открыть `mobile/ios/Podfile`. Найти строку `# platform :ios, '13.0'` (закомментирована) и заменить на:
   ```ruby
   platform :ios, '15.0'
   ```
2. Для Staff (раздел 8) в этом же Podfile сверху, **перед** `target 'Runner' do`, добавить карту конфигураций:
   ```ruby
   project 'Runner', {
     'Debug' => :debug,
     'Profile' => :release,
     'Release' => :release,
     'Debug-staff' => :debug,
     'Profile-staff' => :release,
     'Release-staff' => :release,
   }
   ```
   (делайте это после того, как в Xcode созданы конфигурации `*-staff`; до этого строки `*-staff` не добавляйте — `pod install` выдаст ошибку).
3. Установить Pods:
   ```
   cd mobile/ios
   pod install --repo-update
   cd ..
   ```
4. Повторить `flutter build ios --release --no-codesign --flavor client …` — должно закончиться `Built …/Runner.app`.

### 3.5 `Info.plist` — экспорт-комплаенс и тексты разрешений (П3, П5)

Файл `mobile/ios/Runner/Info.plist`. Добавить внутрь корневого `<dict>`:
```xml
<key>ITSAppUsesNonExemptEncryption</key>
<false/>
```
(приложение использует только стандартный HTTPS — отдельных документов по экспорту шифрования не нужно).

Тексты разрешений сейчас только на русском. Для ревью Apple лучше английские; рекомендуемые значения и локализации (en, ru, kk) — в `docs/store/app_privacy_apple.md` §7. Минимум — заменить значения на английские:
* `NSCameraUsageDescription`: `The camera is used to take your profile photo, progress photos and photos of meals for calorie analysis.`
* `NSPhotoLibraryUsageDescription`: `Photo library access lets you choose a profile photo, progress photos and meal photos.`

Пуши: ключ `UIBackgroundModes` с `remote-notification` добавится автоматически, когда вы включите capability Background Modes в Xcode (раздел 12). Если нет — добавьте вручную:
```xml
<key>UIBackgroundModes</key>
<array><string>remote-notification</string></array>
```

---

## 4. (резерв) Если на Mac уже стоит другой Flutter
Используйте `fvm` или проверьте `which flutter`. Сборка нужна именно на версии 3.47+ — иначе `pub get` пожалуется на SDK.

---

## 5. Работа с репозиторием

1. Не делайте `git add -A` вслепую: убедитесь, что `GoogleService-Info.plist`, `.p8`, `*.mobileprovision` не попали в коммит (`git status`).
2. Что нужно закоммитить из ваших изменений: `Podfile`, `Podfile.lock`, `Runner.xcodeproj/project.pbxproj`, схема(ы) `xcshareddata/xcschemes/*.xcscheme`, `Runner.entitlements`, `Info.plist`, наборы иконок. Папку `Pods/` — не нужно (она в `.gitignore`).
3. Коммитьте мелкими шагами с понятными сообщениями на русском (по правилам проекта), например `ios: Podfile 15.0, entitlements, Team`.
4. Отправка владельцу: `git push -u origin ios-setup` и сообщить название ветки. Если пуш запрещён — `git format-patch main --stdout > ios.patch` и отправить файл.
5. После успешной загрузки: записать в конце этого файла (раздел «Журнал сборок») номер версии/сборки и дату.

---

## 6. Apple Developer: аккаунт и роли

* Программа **Apple Developer Program**: 99 $ в год. Тип аккаунта:
  * **Individual** (физлицо/ИП) — быстрее, но продавцом в App Store будет ФИО человека.
  * **Organization** (ТОО/ИП как организация) — продавец «Название ТОО»; нужен **D-U-N-S Number** организации (бесплатно, оформляется через https://developer.apple.com/enroll/duns-lookup/ ; срок — до 2–4 недель) и сайт с доменной почтой. Аккаунт Account Holder — юридически уполномоченное лицо (директор).
  Владелец решает это заранее (`docs/OWNER_TODO.md`). Если аккаунта ещё нет — **остановитесь**, дальше делать нечего.
* **Роли** (App Store Connect → Users and Access): Account Holder (владелец), Admin, App Manager, Developer, Marketing… Для вас достаточно **Admin** (может создавать сертификаты и профили через Xcode «Automatically manage signing»). Если дали App Manager/Developer — Xcode не сможет создать облачный сертификат распространения, попросите владельца включить «Access to Cloud Managed Distribution Certificate».
* **Team ID**: https://developer.apple.com/account → Membership details → Team ID (10 символов).
* Войти в Xcode: Xcode → Settings → **Accounts** → «+» → Apple ID → ваш Apple ID, который пригласил владелец. Справа появится Team — выберите её.
* Двухфакторка на вашем Apple ID обязательна.

---

## 7. Identifiers (App ID) для обоих приложений

https://developer.apple.com/account → **Certificates, Identifiers & Profiles** → **Identifiers** → «+» → **App IDs** → **App** → Continue.

### 7.1 Baibek Fighters
* Description: `Baibek Fighters`
* Bundle ID: **Explicit** → `kz.baibekfighters.app`
* Capabilities (поставить галочки): **Push Notifications**, **In-App Purchase**. (Background Modes → Remote notifications в App ID отдельно не включается: это настройка в Xcode, раздел 12.)
* Continue → Register.

### 7.2 Baibek Staff
* Description: `Baibek Staff`
* Bundle ID: **Explicit** → `kz.baibekfighters.staff`
* Capabilities: **Push Notifications** (нужен, если Staff делит с клиентом один `Runner.entitlements` — иначе при подписи будет ошибка «Provisioning profile doesn't include the aps-environment entitlement»; In-App Purchase для Staff не нужен).
* Continue → Register.

> Если Xcode в «Automatically manage signing» сам создаст App ID — это тоже подходит, но проверьте после, что capabilities отмечены.

**Сертификаты и профили вручную создавать не нужно**: с «Automatically manage signing» Xcode сам создаст Apple Distribution certificate и provisioning profile при первом Archive.

---

## 8. Baibek Staff на iOS (подготовка нужна)

В проекте для Staff в iOS сделано только то, что общий проект умеет собираться с `--flavor client`. **Отдельная конфигурация и схема `staff` — не настроены.** По `docs/STAFF_APP.md` нужно сделать следующее (один раз, на Mac).

### 8.1 Конфигурации
1. Открыть **`mobile/ios/Runner.xcworkspace`** (именно `.xcworkspace`, не `.xcodeproj`!). Pods к этому моменту уже установлены (раздел 3.4).
2. В левой панели (Project Navigator) нажать синюю иконку **Runner** (самая верхняя). В середине: **PROJECT → Runner** (не TARGETS!) → вкладка **Info**.
3. Секция **Configurations**: видим `Debug`, `Release`, `Profile`. Для каждой: нажать на неё правой кнопкой → **Duplicate "Debug" Configuration** → переименовать копию в **`Debug-staff`**; то же для `Release` → **`Release-staff`** и `Profile` → **`Profile-staff`**.
4. В Podfile добавить карту конфигураций (раздел 3.4, шаг 2) и выполнить `cd mobile/ios && pod install`.

### 8.2 Настройки target для `*-staff`
1. **TARGETS → Runner → Build Settings**. Вверху включить **All** и **Levels**; в поиске ввести нужный параметр.
2. Параметры (меняем **только** в строках `Debug-staff`, `Profile-staff`, `Release-staff`; поля открываются по стрелочке слева):
   * `Product Bundle Identifier` (PRODUCT_BUNDLE_IDENTIFIER) = **`kz.baibekfighters.staff`**
   * `Product Name` (PRODUCT_NAME) — можно оставить, но для читаемости `Baibek Staff`
   * `Primary App Icon Set Name` (ASSETCATALOG_COMPILER_APPICON_NAME) = **`AppIcon-staff`**
   * `INFOPLIST_KEY_CFBundleDisplayName` (если поле нет — создайте через «+» → User-Defined) = **`Baibek Staff`**. Дело в том, что в `Info.plist` сейчас жёстко `CFBundleDisplayName = Baibek Fighters` (и `CFBundleName`): чтобы Staff назывался иначе, нужно заменить эти два значения в `Info.plist` на `$(INFOPLIST_KEY_CFBundleDisplayName)` / `$(PRODUCT_NAME)` и задать их для обоих наборов конфигураций (для client: `Baibek Fighters`). **Это правка проекта — подготовка нужна.**
   * Текст камеры для Staff: `INFOPLIST_KEY_NSCameraUsageDescription` = `The camera is used to scan clients' QR codes at the entrance.` (при этом в `Info.plist` ключ `NSCameraUsageDescription` должен ссылаться на переменную `$(INFOPLIST_KEY_NSCameraUsageDescription)`; либо сделайте отдельный `Info-staff.plist` и укажите его в `INFOPLIST_FILE` только для `*-staff`).
3. **Иконка Staff (`AppIcon-staff`) отсутствует в проекте** (есть только `AppIcon`; исходник — `mobile/assets/icon/icon_staff.png`). Сделать так:
   * Вариант А: в Xcode открыть `Runner/Assets.xcassets` → «+» внизу → **App Icons & Launch Images → New iOS App Icon** → назвать `AppIcon-staff` → перетащить PNG 1024×1024 (взять `mobile/assets/icon/icon_staff.png`; если он не 1024×1024 без прозрачности — попросить владельца/разработчика).
   * Вариант Б (на Mac, из консоли; подготовить файл `mobile/flutter_launcher_icons-staff.yaml`):
     ```yaml
     flutter_launcher_icons:
       image_path: assets/icon/icon_staff.png
       android: false
       ios: true
       remove_alpha_ios: true
     ```
     и выполнить `dart run flutter_launcher_icons -f flutter_launcher_icons-staff.yaml`; затем проверить в Xcode, что набор называется именно `AppIcon-staff` (если создался `AppIcon` и затёр клиентскую иконку — откатить `git checkout ios/Runner/Assets.xcassets/AppIcon.appiconset`).
4. Capabilities: Staff сейчас использует тот же `Runner.entitlements`, что клиент (Push). Либо оставьте и включите Push у обоих App ID (раздел 7), либо создайте отдельный пустой файл `Runner-staff.entitlements` и укажите его в `CODE_SIGN_ENTITLEMENTS` для `*-staff`.

### 8.3 Схема `staff`
1. Меню **Product → Scheme → Manage Schemes…**
2. Выбрать схему `client` → кнопка «шестерёнка» внизу → **Duplicate** → имя **`staff`**. Поставить галочку **Shared** (чтобы схема попала в git).
3. Двойной клик по `staff` → редактор схемы. В левой колонке: **Run** → Build Configuration = `Debug-staff`; **Test** = `Debug-staff`; **Profile** = `Profile-staff`; **Analyze** = `Debug-staff`; **Archive** = `Release-staff`. Close.
4. В git появится `mobile/ios/Runner.xcodeproj/xcshareddata/xcschemes/staff.xcscheme` — закоммитить.

### 8.4 Проверка и сборка Staff
```
cd mobile
flutter build ios --release --no-codesign --flavor staff -t lib/main_staff.dart --dart-define=API_URL=https://api.example.kz
```
Если вылезает «Unable to find configuration» / «scheme staff not found» — проверьте названия: ровно `Debug-staff`, `Release-staff`, `Profile-staff`, схема `staff` (регистр важен).

### 8.5 Быстрый запасной путь (если схема не заводится) — временная сборка Staff «подменой»
Только если нужно срочно, и **не коммитить** эти правки:
1. В Xcode (TARGETS → Runner → Signing & Capabilities) временно поменять Bundle Identifier на `kz.baibekfighters.staff`, display name — в `Info.plist`, иконку — в `AppIcon`.
2. `flutter build ipa --release -t lib/main_staff.dart --dart-define=API_URL=…`
3. Вернуть всё командой `git checkout -- mobile/ios` (после того как загрузили). Ошибиться в этом режиме легко — используйте только как аварийный.

### 8.6 App Store Connect для Staff
Отдельное приложение с bundle id `kz.baibekfighters.staff` (раздел 10). Распространение: **TestFlight** (но сборки в TestFlight живут **90 дней** и потом перестают устанавливаться — для постоянной работы сотрудников нужно либо обновлять сборку каждые 3 месяца, либо **Unlisted App Distribution** — запрос у Apple: https://developer.apple.com/support/unlisted-app-distribution/, либо Custom App через Apple Business Manager). На ревью Staff дать логин/пароль сотрудника из `review_notes.md`.

---

## 9. Firebase, APNs и `GoogleService-Info.plist`

Push-уведомления клиента идут через Firebase Cloud Messaging (FCM). Приложение работает и без них (пуши просто будут отключены: `PushService.available = false`, лента уведомлений остаётся) — но для релиза пуши нужны.

### 9.1 Создать APNs-ключ (.p8) в Apple
1. https://developer.apple.com/account → **Certificates, Identifiers & Profiles** → **Keys** → «+».
2. Key Name: `Baibek APNs`. Поставить галочку **Apple Push Notifications service (APNs)**. Continue → Register.
3. **Download** — файл `AuthKey_XXXXXXXXXX.p8` скачивается **один раз**, второй раз не дадут. Запомнить/записать **Key ID** (10 символов, он же в названии файла) и **Team ID**. Один ключ подходит для обоих приложений. Хранить `.p8` в менеджере паролей/защищённом месте, не в git.

### 9.2 Загрузить ключ в Firebase
1. https://console.firebase.google.com → проект «Baibek Fighters» → шестерёнка → **Project settings** → вкладка **General** → «Your apps» → **Add app → iOS**.
2. iOS bundle ID: **`kz.baibekfighters.app`**, App nickname `Baibek Fighters iOS` → Register app → **Download `GoogleService-Info.plist`** (шаги 3–5 мастера — «Add Firebase SDK/initialization» — пропустить: Flutter-плагины всё делают сами).
3. (для будущего Staff-push) Повторить: Add app → iOS → **`kz.baibekfighters.staff`** → скачать второй `GoogleService-Info.plist` (сейчас Staff в коде Firebase не использует — plist Staff в проект класть **не нужно**; на будущее сохранить).
4. Вкладка **Cloud Messaging** → блок **Apple app configuration** → у каждого iOS-приложения **APNs Authentication Key → Upload**: выбрать `.p8`, ввести **Key ID** и **Team ID** → Upload.

### 9.3 Добавить plist клиента в Xcode (П6)
1. Открыть `Runner.xcworkspace`. В навигаторе развернуть **Runner → Runner**.
2. Перетащить файл `GoogleService-Info.plist` (клиентский, bundle `kz.baibekfighters.app`) в группу **Runner** (внутреннюю). В диалоге: ✔ **Copy items if needed**, ✔ **Add to targets: Runner**. Finish.
3. Файл окажется в `mobile/ios/Runner/GoogleService-Info.plist` — он в `.gitignore`, в git не попадёт — это нормально. Сохранить копию у себя и передать владельцу.
4. Плагин сам вызывает `Firebase.initializeApp()` (`mobile/lib/data/push_service.dart`) и берёт настройки из plist. Опций Dart (`firebase_options.dart`) не нужно.
5. Так как Staff собирается из того же target `Runner`, plist попадёт и в Staff-сборку, но Staff Firebase не инициализирует — безвредно.

### 9.4 Серверная часть пушей
Не ваша задача, но уточните у владельца: на сервере должен быть `FCM_SERVICE_ACCOUNT_FILE` (сервисный аккаунт Firebase) — см. `docs/PUBLISH.md` §4.

---

## 10. App Store Connect: создать два приложения

https://appstoreconnect.apple.com → **Apps** → «+» → **New App**.

**Для клиента:**
* Platforms: iOS
* Name: `Baibek Fighters` (если занято — `Baibek Fighters: Gym` и т. п., ≤30 символов)
* Primary Language: Russian
* Bundle ID: выбрать `kz.baibekfighters.app` (появится в списке, если App ID создан)
* SKU: `baibekfighters-app` (любой уникальный)
* User Access: Full Access

**Для Staff:** то же с `Baibek Staff`, Bundle ID `kz.baibekfighters.staff`, SKU `baibekfighters-staff`, Primary Language Russian.

Тексты карточек, категории, возраст — в `docs/store/listing.md`, `docs/store/age_rating.md`.

---

## 11. Подписки ИИ (In-App Purchase) и sandbox

Нужен подписанный **Paid Applications Agreement** (Business → Agreements, Tax, and Banking): иначе раздел подписок будет недоступен.

1. App Store Connect → приложение **Baibek Fighters** → слева **Monetization → Subscriptions** → **Create** (группа подписок): Reference Name `AI Assistant`.
2. В группе → **Create** подписку:
   * Reference Name `AI monthly`, **Product ID: `ai_monthly`** (ровно так, регистр важен — этот же id в коде и на сервере), Subscription Duration **1 Month**.
   * Reference Name `AI yearly`, **Product ID: `ai_yearly`**, Duration **1 Year**.
   * Уровни (Subscription Levels): `ai_yearly` выше, `ai_monthly` ниже, либо наоборот — на ваше усмотрение (годовая — «выше»).
3. **Subscription Prices**: целевые 2 490 ₸/мес и 19 900 ₸/год. Apple даёт ступени — выбрать ближайшие (в KZT они могут оказаться, например, 2 490 или 2 500; запишите итоговое значение и сообщите владельцу — его нужно обновить в админке и описании).
4. **Localizations** для каждой подписки: Display Name и Description (например, «ИИ-помощник — месяц», «Калории по фото, планы тренировок и питания, чат-тренер»). Языки: Russian; английский (English U.S.) как запасной; если в списке есть Kazakh — добавить.
5. **Review Information** для каждой подписки: скриншот экрана подписки (paywall) из приложения и Review Notes.
6. Статус должен стать **Ready to Submit**. При **первой** отправке приложения на ревью подписки нужно добавить к версии: на странице версии (Distribution → iOS App → версия) блок **In-App Purchases and Subscriptions** → «+» → выбрать обе подписки.
7. **App Information → App Store Server Notifications**: URL для Production и Sandbox = `https://<домен API>/webhooks/app-store`, **Version 2**.
8. Ключи для сервера: Users and Access → **Integrations → In-App Purchase** → Generate Key → получить Issuer ID, Key ID, `.p8` → передать владельцу/разработчику (в `.env` сервера: `APPLE_ISSUER_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY_FILE`; корневой сертификат Apple — по `docs/OWNER_TODO.md`).
9. **Sandbox-тестер**: Users and Access → **Sandbox → Testers** → «+» → любой неиспользуемый e-mail (можно `name+sandbox1@gmail.com`), пароль, страна **Kazakhstan** (чтобы увидеть цену в ₸). На iPhone: Settings → Developer → **Sandbox Apple Account** → Sign In (iOS 17+; для более ранних — при покупке в приложении). Покупки в sandbox бесплатны, подписки идут ускоренно (1 месяц ≈ 5 минут).
10. Проверка: установить сборку из TestFlight → экран ИИ-помощника → «Оформить подписку» → покупка в sandbox → на сервере должен появиться платёж `apple_iap`; «Восстановить покупки» на удалённой/переустановленной копии.

---

## 12. Настройка подписи и capabilities клиента в Xcode (П2, П7)

1. Открыть `mobile/ios/Runner.xcworkspace`.
2. Слева выбрать **Runner** (синий значок) → в центре **TARGETS → Runner** (не PROJECT!) → вкладка **Signing & Capabilities**.
3. Вверху выбрать конфигурацию **All** (если есть переключатель Debug/Release — настроить для обеих). 
4. Поставить ✔ **Automatically manage signing**; **Team** — выбрать команду владельца (по Team ID); **Bundle Identifier** — должно быть `kz.baibekfighters.app` (для схемы client; для `*-staff` — `kz.baibekfighters.staff`, см. раздел 8).
5. Нажать **+ Capability** (слева вверху вкладки), по очереди добавить:
   * **Push Notifications** — создастся `Runner/Runner.entitlements` с `aps-environment`;
   * **Background Modes** → поставить ✔ **Remote notifications**;
   * **In-App Purchase**.
6. Красные ошибки подписи «No profiles for 'kz.baibekfighters.app' were found» — нажмите «Try Again», убедитесь, что вошли в Accounts (раздел 6) и App ID создан (раздел 7).
7. Проверить также версию: **General → Identity**: Version/Build читаются из Flutter (`$(FLUTTER_BUILD_NAME)` и `$(FLUTTER_BUILD_NUMBER)` в `Info.plist`) — здесь их **не менять**.
8. Убедиться, что **Minimum Deployments → iOS 15.0**.
9. Закоммитить изменения (`Runner.entitlements`, `project.pbxproj`).

Для **Staff** повторить п. 4–5 для конфигураций `*-staff` (раздел 8).

---

## 13. Сборка IPA

Всегда из папки `mobile/`.

**Клиент (Baibek Fighters):**
```
cd mobile
flutter clean
flutter pub get
cd ios && pod install && cd ..
flutter build ipa --release --flavor client \
  --build-name 1.0.0 --build-number 1 \
  --dart-define=API_URL=https://api.<домен>
```
(Без `--flavor` сработает `default-flavor: client` из `pubspec.yaml`, но с явным флагом надёжнее.)

**Staff (после раздела 8):**
```
flutter build ipa --release --flavor staff -t lib/main_staff.dart \
  --build-name 1.0.0 --build-number 1 \
  --dart-define=API_URL=https://api.<домен>
```
Требования:
* `API_URL` — адрес **без** `/api/v1`, обязательно **https** (в релизе открытый http отключён). `DEMO=true` в релизе **не** указывать — демо-режима в релизе быть не должно.
* Результат: `mobile/build/ios/archive/Runner.xcarchive` и `mobile/build/ios/ipa/*.ipa`.
* Каждая загрузка в App Store Connect должна иметь **уникальный** build number для данной версии: 1, 2, 3…

Если ругается на подпись — убедитесь, что раздел 12 выполнен (Team выбран), или соберите архив из Xcode (ниже).

### Способ через Xcode (если `flutter build ipa` не справился с подписью)
1. `flutter build ios --release --flavor client --dart-define=API_URL=https://api.<домен>` (подготовит конфигурацию).
2. В Xcode выбрать схему **client** (вверху рядом с кнопкой Run) и устройство **Any iOS Device (arm64)**.
3. Меню **Product → Archive**. После сборки откроется окно **Organizer**.

---

## 14. Загрузка в App Store Connect / TestFlight

Три способа (выберите один):

**А. Через Xcode Organizer (самый простой).**
1. Xcode → **Window → Organizer → Archives**. Если собирали `flutter build ipa` — архив уже там; иначе: меню **File → Open** → выбрать `mobile/build/ios/archive/Runner.xcarchive`, либо двойной клик по нему в Finder.
2. Выбрать последний архив → **Distribute App** → **App Store Connect** → **Distribute** → оставить «Upload», ✔ «Manage Version and Build Number» (не нужно), ✔ «Automatically manage signing» → **Upload**.
3. Подождать «Upload Successful».

**Б. Программа Transporter** (Mac App Store, бесплатная от Apple): открыть → войти Apple ID → перетащить `*.ipa` → **Deliver**.

**В. Консоль:**
```
xcrun altool --upload-app --type ios -f build/ios/ipa/baibek_fighters.ipa \
  --apiKey <KEY_ID> --apiIssuer <ISSUER_ID>
```
(нужен API-ключ App Store Connect: Users and Access → Integrations → App Store Connect API.)

Дальше: через 10–30 минут сборка появится в App Store Connect → приложение → **TestFlight → Builds**. Статус **Processing** → **Ready to Submit / Missing Compliance**. Если спросят про шифрование (Export Compliance) — ответ «No», если ключ `ITSAppUsesNonExemptEncryption` не добавлен; при добавленном ключе вопроса не будет.
Письмо «Invalid Binary» или предупреждения (например, «Missing Push Notification Entitlement») придёт на e-mail владельца — читать его внимательно, это основной способ узнать о проблеме.

---

## 15. TestFlight

**Внутреннее тестирование (без ревью Apple, до 100 человек):**
1. App Store Connect → Users and Access: добавить тестировщиков (роль App Manager/Developer/Marketing подходит) — каждому нужен Apple ID.
2. Приложение → **TestFlight → Internal Testing** → «+» → создать группу `Team` → добавить пользователей и сборку (Builds).
3. Тестеры ставят приложение **TestFlight** из App Store, принимают приглашение и ставят сборку.

**Внешнее тестирование (до 10 000 человек):** группа External → нужна **Beta App Review** (около суток), поле «Test Information» (e-mail, контакты, Beta App Description, демо-аккаунт — `review_notes.md`). Нужно, если тестируют сотрудники/клиенты без доступа к вашей команде.

Что проверить на реальном iPhone:
* [ ] Вход: телефон + код (аккаунт ревью), главная открывается;
* [ ] «Мой QR» отображается, яркость растёт;
* [ ] Расписание, профиль, смена языка ru/kk;
* [ ] Push: войти → в таблице `device_tokens` появился токен iOS → в админке «Рассылки» отправить тест;
* [ ] Камера/галерея запрашивают разрешение с понятным текстом (фото профиля);
* [ ] Подписка ИИ в sandbox + «Восстановить покупки»;
* [ ] «Удалить аккаунт» работает;
* [ ] Staff: вход, сканер читает QR из клиентского приложения, результат зелёный/красный.

---

## 16. Карточка приложения и отправка на ревью

Для каждого приложения: App Store Connect → приложение → слева **iOS App → версия 1.0**.

1. **Скриншоты**: размеры 6.9"/6.7" (1290×2796 или 1320×2868) и 6.5" (1284×2778 или 1242×2688); берутся из `docs/store/screenshots/` (если папки нет — снять на симуляторе нужных моделей: Xcode → Simulator → File → Save Screen, или Cmd+S). Минимум 3, лучше 6–8. Для iPad скриншоты нужны, только если в target включён iPad (`TARGETED_DEVICE_FAMILY = 1,2` — **включён**: для публикации либо добавить скриншоты iPad 13", либо в Build Settings оставить только iPhone (`1`) — решите с владельцем).
2. **Описание, ключевые слова, подзаголовок, промо, «что нового»** — копировать из `docs/store/listing.md`; локализации ru и kk (если kk нет в списке языков — сначала ru + en).
3. **Support URL, Marketing URL**, **Privacy Policy URL** = `https://<домен>/legal/privacy`.
4. **Category**: Health & Fitness (primary), Sports (secondary).
5. **Age Rating**: заполнить по `docs/store/age_rating.md`.
6. **App Privacy**: App Store Connect → приложение → **App Privacy** → заполнить по `docs/store/app_privacy_apple.md`. Publish.
7. **Build**: выбрать загруженную сборку (+ Export Compliance).
8. **App Review Information**: контакты (имя, телефон, e-mail), **Sign-in required** + аккаунт ревью, Notes — готовые тексты в `docs/store/review_notes.md`. Приложить скриншот/видео при необходимости.
9. **In-App Purchases and Subscriptions** — привязать `ai_monthly`, `ai_yearly` (раздел 11 п. 6).
10. **Pricing and Availability**: цена приложения — Free; страны — Kazakhstan (и др. по желанию).
11. **Version Release**: Manually release (рекомендуется для первого релиза).
12. Нажать **Add for Review → Submit to App Review**.

Ревью обычно занимает 1–3 дня. Ответы на вопросы — в Resolution Center (раздел 17).

**Staff:** тот же порядок, но без публичной витрины: либо только TestFlight, либо Unlisted (раздел 8.6).

---

## 17. Типичные вопросы ревью и готовые ответы (EN — вставлять в Resolution Center)

**3.1.3(e) — почему абонементы вне In-App Purchase?**
> The gym memberships are not digital content. They give access to physical, in-person martial-arts training sessions delivered at the gym and consumed outside of the app; they are paid for in person at the gym (cash or bank transfer). Per Guideline 3.1.3(e) (Goods and Services Outside of the App), apps may use purchase methods other than In-App Purchase for physical goods and services consumed outside the app. The app only shows the membership status. It does not unlock any digital features based on the membership, and it doesn't contain buttons or links to external payment methods.

**3.1.1 — подписка ИИ.**
> The optional AI assistant (calorie estimation from food photos, workout and meal plans, chat coach) is a digital feature sold only through auto-renewable In-App Purchase subscriptions (ai_monthly, ai_yearly). There is no other way to purchase or unlock it. The paywall shows price, billing period, auto-renewal terms, "Restore Purchases", and links to the Terms and Privacy Policy. A sandbox account was tested.

**5.1.1(v) — удаление аккаунта.**
> Account deletion is available in the app: Profile → Delete account (confirmation dialog). It erases the user's personal data (profile, measurements, food diary, AI chats, device tokens), including data of child profiles, and removes the phone number from our system. Anonymized visit/payment records are retained only as required for accounting.

**5.1.1 — доступ к камере/фото.**
> The camera and photo library are requested only when the user chooses to add a profile photo, a progress ("before/after") photo or a photo of a meal for calorie analysis. Progress photos stay on the device. Purpose strings are provided in Info.plist. The camera is not used in the background. (Staff app: the camera only reads QR codes, no images are stored or sent.)

**4.2 — минимальная функциональность.**
> The app is not a website wrapper. It provides native features: dynamic QR entry pass, membership ring, class schedule and booking, push reminders, a round timer that works offline, progress tracking with charts, achievements, child profiles, and an AI assistant. It is used by members of a real gym in Kazakhstan.

**2.1 — тестовый аккаунт / «нужен код из SMS».**
> We provided a demo account in the App Review Information: phone {REVIEW_PHONE}, code {REVIEW_CODE}. For this number no SMS is sent and the code is fixed, so no real phone is needed. The account has an active demo membership and some visit history. If the login does not work, please contact us at {поддержка e-mail} / {телефон} and we will reply immediately.

**1.4.1 / медицина — ИИ и здоровье.**
> The app does not diagnose, treat or give medical advice. AI answers about nutrition and training are informational; the app and App Store description state that it does not replace a doctor, and the AI is instructed not to recommend extreme weight cuts or unsafe practices. Weight/measurement features are manual logs, not medical measurements; no HealthKit is used.

**5.1.2 — данные о здоровье.**
> Health-related data (weight, height, measurements, food diary) is entered by the user voluntarily, used only to provide the features inside the app, is not used for advertising or tracking, and is not shared with third parties except the AI provider acting as our processor: only the user's request text, a meal photo (not stored on our servers) and an anonymized questionnaire (age, height, weight, goal) — never name or phone. See the Privacy Policy: https://<домен>/legal/privacy.

**4.8 — Sign in with Apple.**
> The app uses its own phone-number + SMS-code account system and does not offer Google, Facebook or any other third-party/social login, so Sign in with Apple is not required under Guideline 4.8.

**Kids Category / детские профили.**
> The app is not in the Kids Category and is not directed to children. A parent or guardian can create profiles for their children inside their own account (to get a QR code and a membership for the child); children do not sign in, have no ads, no chat with other users, and no access to the AI assistant. Parental consent is given by the parent when adding the profile.

**2.3 — метаданные (скриншоты, описание).**
> The screenshots show the actual app UI; there are no references to other platforms, no unlisted features, no pricing claims other than the subscription terms stated in the description, and no placeholder content. The description contains the required auto-renewable subscription information with links to the Privacy Policy and Terms.

**5.1.1(i) — согласие и политика.**
> The Privacy Policy URL is provided in the metadata and inside the app (paywall and profile). Consent to data processing is collected at sign-up.

**Guideline 3.1.2 — информация о подписке в приложении.**
> Before purchase the paywall shows the title, price and period of each subscription, auto-renewal terms, and links to the Terms of Use and Privacy Policy.

Если ревью просит «видео работы приложения на устройстве» — записать экран на iPhone (Control Center → Screen Recording) с входом, QR, подпиской (sandbox) и удалением аккаунта.

---

## 18. Типичные ошибки сборки и что делать

| Симптом | Что делать |
|---|---|
| `CocoaPods not installed` / `pod: command not found` | `brew install cocoapods`, затем `pod --version` |
| `[!] CocoaPods could not find compatible versions for pod …` | `cd mobile/ios && pod repo update && pod install --repo-update` |
| `required a higher minimum deployment target` / `The platform of the target Runner (iOS 13.0) is not compatible with Firebase…` | В `Podfile` раскомментировать `platform :ios, '15.0'`; в Xcode Runner → General → Minimum Deployments = 15.0; затем `pod install` |
| `Podfile.lock out of sync` / `The sandbox is not in sync with the Podfile.lock` | `cd mobile/ios && rm -rf Pods Podfile.lock && pod install --repo-update` |
| `Signing for "Runner" requires a development team` | Раздел 12: выбрать Team в Signing & Capabilities (для каждой конфигурации) |
| `No profiles for 'kz.baibekfighters.app' were found` | Войти в Xcode → Settings → Accounts; создать App ID (раздел 7); нажать «Try Again» |
| `Provisioning profile doesn't include the aps-environment entitlement` | У App ID не включён Push Notifications — раздел 7 (**обоим** приложениям) |
| `Communication with Apple failed` / `Your team has no devices` | Для Archive/Distribution устройства не нужны; для Run на телефоне — подключить iPhone и доверить Mac; включить Developer Mode на телефоне (Settings → Privacy & Security) |
| `Module 'xxx' not found` или ошибки при сборке под симулятор на Apple Silicon | `flutter clean && cd ios && rm -rf Pods Podfile.lock && pod install --repo-update`; в Xcode убедитесь, что собираете `arm64` симулятор; если какой-то плагин не поддерживает arm64-симулятор — собирайте на реальном устройстве/через Archive |
| `Unable to find configuration 'Release-staff'` / `scheme staff` | Раздел 8.1/8.3: названия конфигураций и схемы должны точно совпадать; схема помечена Shared |
| `The Info.plist is missing keys: NSCameraUsageDescription` (письмо Apple ITMS-90683) | Проверить `Info.plist`, раздел 3.5 |
| `ITMS-90078 Missing Push Notification Entitlement` | Добавить capability Push Notifications (раздел 12), пересобрать |
| `ITMS-90725 / SDK version issue` — «Xcode слишком старый» | Обновить Xcode до актуального (раздел 3.1) |
| `Invalid Bundle. … CFBundleIconName` / иконка с прозрачностью | Иконка 1024×1024 PNG без alpha-канала (`remove_alpha_ios: true`), проверьте набор `AppIcon` |
| `Duplicate build number` / «The bundle version must be higher» | Увеличить `--build-number` |
| `Flutter: Could not find an option named "--flavor"…` / `Flavor … not found` | Выполняйте из `mobile/`; убедитесь, что схема существует и shared |
| Долгая сборка, зависает на `Running pod install` | Подождать; `pod install --verbose` покажет шаг |
| В сборке нет Firebase (`[core/not-initialized]`) | Файл `GoogleService-Info.plist` не добавлен в target Runner (раздел 9.3) |
| Сборка падает на `flutter_secure_storage`/`mobile_scanner` | `flutter pub get`, `pod repo update`; сообщить версию Xcode и лог |

Лог ошибки сборки: `flutter build ipa -v 2>&1 | tee build.log` — отправить `build.log` владельцу.

---

## 19. Как обновлять приложение (следующие версии)

1. `git pull` (ветка main или release).
2. В `mobile/pubspec.yaml` поднять версию: `version: 1.0.1+2` (где `+2` — новый build number) или указать флагами `--build-name 1.0.1 --build-number 2`.
3. `cd mobile && flutter pub get && cd ios && pod install && cd ..`
4. Собрать (раздел 13) → загрузить (раздел 14).
5. App Store Connect → приложение → «+» рядом с iOS App → **новая версия 1.0.1** → поле «What's New» (из `listing.md`, обновить) → выбрать сборку → Add for Review.
6. Только исправление без новой версии пользователя: загрузить новую сборку с тем же `1.0.0`, но большим `build-number` (для TestFlight).
7. Minimum supported version: сервер может требовать обновление (`/api/app/config`) — после выхода критичной версии попросить владельца поднять минимальную версию.
8. TestFlight-сборки Staff истекают через 90 дней — планировать обновление раз в 2–3 месяца (или перейти на Unlisted).

## 20. Журнал сборок (заполняет исполнитель)

| Дата | Приложение | Версия (сборка) | Результат | Заметки |
|---|---|---|---|---|
| | | | | |

---

## 21. Пробелы и расхождения (для владельца)

* iOS-часть проекта не собиралась на macOS ни разу; `Podfile`, `Runner.entitlements`, `DEVELOPMENT_TEAM`, `ITSAppUsesNonExemptEncryption`, `UIBackgroundModes` — отсутствуют (раздел 2).
* Для Staff на iOS: конфигурации `*-staff`, схема `staff`, `AppIcon-staff`, раздельные `CFBundleDisplayName`/`NSCameraUsageDescription` — **не настроены** (раздел 8); в `Info.plist` жёстко `CFBundleDisplayName = Baibek Fighters`.
* `TARGETED_DEVICE_FAMILY = "1,2"` (iPhone + iPad): для App Store нужны скриншоты iPad или ограничение целей.
* Min iOS target — 15.0 (фактическое значение проекта); `firebase_messaging` 16 требует iOS 15.
* Боевой домен, e-mail поддержки, Team ID, Key ID, данные ревью — плейсхолдеры `{…}` / `<домен>`.
* Демо-логин для ревью (`REVIEW_PHONE`, `REVIEW_CODE`, `--review-account`) в коде не найден — реализуется в s15 (см. `docs/store/review_notes.md`).
* `/legal/terms` в бэкенде нет (есть `/legal/offer`, `/legal/privacy`).
* В App Store Connect казахский язык метаданных может отсутствовать — проверить список локализаций.
