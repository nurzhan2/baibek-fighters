# App Store Connect — App Privacy («nutrition labels»), экспорт-комплаенс и приватность (черновик)

Основа — `docs/privacy-policy.md`, `docs/PUBLISH.md` §7, `docs/API.md`. Заполняется в App Store Connect → приложение → **App Privacy**. Для Baibek Staff (`kz.baibekfighters.staff`) заполняется отдельно, см. раздел 8.
Применимо к `kz.baibekfighters.app` (клиентское приложение).

## 1. Общие ответы

| Вопрос | Ответ |
|---|---|
| Собираете ли вы данные с этого приложения? | **Да** |
| Трекинг (App Tracking Transparency)? | **Нет.** Данные не связываются с данными других компаний для рекламы и не передаются брокерам данных; рекламных SDK и IDFA нет. `NSUserTrackingUsageDescription` **не нужен**, окно ATT не показываем. |
| Privacy Policy URL (обязателен) | `https://<домен>/legal/privacy` |
| User Privacy Choices URL (необязателен) | `{URL страницы удаления данных}` (или тот же `/legal/privacy`, раздел 6) |

В терминах Apple «Collect» = данные покидают устройство и сохраняются на нашем сервере или у сторонних партнёров дольше, чем нужно для запроса. Данные, обрабатываемые только на устройстве (фото «до/после»), **не** считаются собранными. Данные у обработчиков (SMS, FCM, ИИ-провайдер) указываются как собираемые нами, т. к. передаём их через собственный сервис.

## 2. Типы данных

Для каждого типа: **Linked to User** (связано с личностью) — да/нет; **Used for Tracking** — нет везде; Purposes — цели по классификации Apple.

### Contact Info
| Тип Apple | Собираем | Linked to user | Tracking | Purposes |
|---|---|---|---|---|
| Name | Да (имя клиента/ребёнка) | Да | Нет | App Functionality |
| Phone Number | Да (вход по SMS, привязка абонемента) | Да | Нет | App Functionality (также Account management — в Apple отдельной цели нет, выбираем App Functionality) |
| Email Address | **Нет** | — | — | — |
| Physical Address, Other User Contact Info | Нет | — | — | — |

### Health & Fitness
| Тип Apple | Собираем | Linked | Tracking | Purposes |
|---|---|---|---|---|
| Health (вес, рост, замеры, цель; дневник питания и калории) | Да, необязательно | Да | Нет | App Functionality, Personalization (не для рекламы) |
| Fitness (посещения тренировок, стрик, ачивки, оценки тренировок) | Да | Да | Нет | App Functionality, Analytics (внутренняя статистика посещаемости зала) |

Данные не берутся из HealthKit и не записываются в него — HealthKit capability **не включаем**.

### User Content
| Тип Apple | Собираем | Linked | Tracking | Purposes |
|---|---|---|---|---|
| Photos or Videos (фото профиля; фото еды — на разовый анализ ИИ, на сервере не хранится) | Да, необязательно | Да | Нет | App Functionality |
| Other User Content (запросы в чат ИИ-помощника, комментарии к тренировкам) | Да, необязательно | Да | Нет | App Functionality |
| Customer Support, Emails or Text Messages, Audio, Gameplay | Нет | — | — | — |

Фото «до/после» хранятся только на устройстве — не декларируются.

### Identifiers
| Тип Apple | Собираем | Linked | Tracking | Purposes |
|---|---|---|---|---|
| User ID (внутренний ID аккаунта) | Да | Да | Нет | App Functionality |
| Device ID (токен устройства для push: FCM/APNs) | Да | Да | Нет | App Functionality (push-напоминания) |
| IDFA | **Нет** | — | — | — |

### Purchases
| Тип Apple | Собираем | Linked | Tracking | Purposes |
|---|---|---|---|---|
| Purchase History (история платежей за абонементы: сумма, способ, дата; транзакции подписки ИИ) | Да | Да | Нет | App Functionality |

Данные платёжных карт не собираем.

### Diagnostics
| Тип Apple | Собираем | Linked | Tracking | Purposes |
|---|---|---|---|---|
| Crash Data (Sentry) | Да `{если Sentry включён в iOS-сборке}` | **Нет** (`send_default_pii=false`, без имени/телефона) | Нет | App Functionality (диагностика) / Analytics |
| Performance Data, Other Diagnostic Data | Нет | — | — | — |

### Прочие категории — «Не собираем»
Financial Info (карты, банковские счета — нет), Location, Sensitive Info, Contacts (адресная книга не читается), Browsing History, Search History, Usage Data (Product Interaction — внутренняя статистика посещений относится к Fitness; рекламной аналитики нет), Surroundings, Body (нет), Other Data.

## 3. Итог для быстрого заполнения

Собираем: Name, Phone Number, Health, Fitness, Photos or Videos, Other User Content, User ID, Device ID, Purchase History, Crash Data (если Sentry).
Все — **Linked to User** (кроме Crash Data — не связано), **Tracking: нет**, цели: App Functionality; Analytics — для Fitness и Crash Data; Personalization — для Health.

## 4. Экспорт-комплаенс (шифрование)

Приложение использует только стандартное шифрование ОС (HTTPS/TLS через URLSession / Dart `http`, Keychain для токенов через `flutter_secure_storage`). Собственных криптоалгоритмов нет.
* В `Info.plist` добавить `ITSAppUsesNonExemptEncryption = NO` (**подготовка нужна**: ключа в `mobile/ios/Runner/Info.plist` сейчас **нет** — без него при каждой загрузке билда App Store Connect будет спрашивать анкету экспорта).
  ```xml
  <key>ITSAppUsesNonExemptEncryption</key>
  <false/>
  ```
* Если анкету всё же покажут: «Does your app use encryption?» — Yes → «Exempt: only uses encryption in the OS / standard HTTPS» → документы не требуются. (Казахстан/Франция: для приложений с только-HTTPS справка не нужна.)

## 5. Удаление аккаунта (Guideline 5.1.1(v))

Реализовано в приложении: **Профиль → «Удалить аккаунт»** (`mobile/lib/features/profile/profile_screen.dart`; запрос `DELETE /me`, `docs/API.md`). Показывается диалог подтверждения, после удаления сессия сбрасывается. Данные стираются как описано в политике (п. 6). Указать в Review Notes путь к кнопке. Удаление не требует звонка или e-mail — требование Apple выполнено.

## 6. Вход (Sign in)

Вход — по **номеру телефона и SMS-коду** (своя система аккаунтов). **Sign in with Apple не требуется** (Guideline 4.8 касается приложений, использующих сторонний/социальный вход — Google, Facebook и т. п.; здесь их нет). Регистрация нужна по существу сервиса: абонемент и QR привязаны к конкретному человеку в зале (Guideline 5.1.1(v) соблюдён — аккаунт можно удалить в приложении). Для ревью предоставить демо-аккаунт (`REVIEW_PHONE` / `REVIEW_CODE`, см. `review_notes.md`).

## 7. Usage descriptions (Info.plist) и разрешения

Текущее состояние `mobile/ios/Runner/Info.plist`:

| Ключ | Текущее значение | Замечание |
|---|---|---|
| `NSCameraUsageDescription` | «Камера нужна, чтобы сделать фото профиля и фото «до/после» для вашего прогресса.» | Подходит для клиента. Для **Staff** нужен другой текст — сканирование QR клиентов (см. ниже). Фото еды для ИИ тоже снимается камерой — можно добавить «и фото еды». |
| `NSPhotoLibraryUsageDescription` | «Доступ к галерее нужен, чтобы выбрать фото профиля и фото «до/после».» | Добавить «и фото еды для подсчёта калорий». |
| `NSMicrophoneUsageDescription` | нет | Не нужен (микрофон не используется, видео не снимаем). |
| `NSUserTrackingUsageDescription` | нет | Не нужен. |
| `NSPhotoLibraryAddUsageDescription` | нет | Не нужен (сохранение в галерею не используется). |
| `NSLocationWhenInUseUsageDescription` | нет | Не нужен. |
| `ITSAppUsesNonExemptEncryption` | нет | **Добавить** `false` (см. выше). |

Рекомендуемые тексты (локализовать через `InfoPlist.strings`: en, ru, kk — **подготовка нужна**, сейчас строка только на русском; ревьюеры Apple читают на английском):

* Client — Camera, EN: `The camera is used to take your profile photo, progress photos and photos of meals for calorie analysis.`
* Client — Photo Library, EN: `Photo library access lets you choose a profile photo, progress photos and meal photos.`
* Client — RU: `Камера нужна, чтобы сделать фото профиля, фото «до/после» и фото еды для расчёта калорий.` / `Доступ к галерее нужен, чтобы выбрать фото профиля, фото «до/после» и фото еды.`
* Client — KK: `Камера профиль фотосын, «дейін/кейін» фотосын және калорияны есептеу үшін тамақ фотосын түсіру үшін қажет.` / `Галерея профиль фотосын, «дейін/кейін» фотосын және тамақ фотосын таңдау үшін қажет.`
* Staff — Camera, EN: `The camera is used to scan clients' QR codes at the entrance.`
* Staff — RU: `Камера нужна, чтобы сканировать QR-коды клиентов на входе.` · KK: `Камера кіреберісте клиенттердің QR-кодтарын сканерлеу үшін қажет.`

**Расхождение:** `Info.plist` один на оба приложения (iOS-флейвор Staff в Xcode-проекте не настроен — см. `docs/IOS_HANDOFF.md`). Для Staff текст камеры переопределяется через `INFOPLIST_KEY_NSCameraUsageDescription` в конфигурациях `*-staff` или отдельным plist.

Push: в проекте **нет** `Runner.entitlements` — файл появится, когда в Xcode добавят capability Push Notifications (`aps-environment`); Background Modes → Remote notifications пропишет `UIBackgroundModes` в `Info.plist` (его там сейчас нет). In-App Purchase capability — в Xcode добавляется без отдельного файла entitlements (нужна галочка в App ID).

## 8. Baibek Staff (кратко)

Собирает: Name и Phone Number (учётка сотрудника), User ID, Photos or Videos — **нет** (камера только для распознавания QR, кадры не сохраняются и не отправляются), Other User Content (заметки сотрудников о клиентах), Purchase History (отметка продаж на ресепшене), Crash Data. Tracking — нет. Push в Staff не используется (Firebase в `main_staff.dart` не инициализируется) — Device ID не собирается. Privacy Policy URL — тот же.

## 9. Пробелы / расхождения
* `ITSAppUsesNonExemptEncryption` отсутствует в `Info.plist` — добавить.
* Текст камеры в `Info.plist` — только ru, один на оба приложения.
* Sentry не обнаружен в репозитории (запланирован s15) — если не подключён к релизу, убрать строку Diagnostics.
* В политике (п. 4) платёжный провайдер Kaspi/Freedom Pay указан как получатель — при отсутствии онлайн-оплаты в приложении привести политику в соответствие.
* Названия ИИ-провайдера и хостинга — плейсхолдеры в политике.
* `<домен>`, `{URL страницы удаления данных}`.
