# Заметки для ревьюера Apple / Google (Review Notes)

Готовые тексты для полей «Sign-in required / demo account» и «Notes» (App Store Connect → Version → App Review Information; Play Console → App content → App access).
Значения `{…}` подставляет владелец после настройки сервера.

> **ВАЖНО — статус реализации.** Демо-логин для ревью описан в задании этапа s15 (`docs/prompts/s15-prod.md`: «тестовый аккаунт для ревью Apple (демо-логин на сервере)»). На момент написания документа в репозитории **нет** ни переменных `REVIEW_PHONE` / `REVIEW_CODE` в `backend/app/config.py`, ни ключа `--review-account` у `python -m app.bootstrap` (есть только `--login` / `--password`). Пока это не реализовано, ревью не пройдёт (SMS ревьюер получить не сможет). Нужно: (1) логика входа — для номера `REVIEW_PHONE` SMS не отправляется, код всегда `REVIEW_CODE`, вход по любому другому коду отклоняется; (2) команда создания аккаунта. Описание поведения ниже — целевое.

## 1. Демо-аккаунт: как включить на сервере

1. В `.env` боевого сервера (`backend/deploy/.env`) задать:
   ```
   REVIEW_PHONE=+77000000000
   REVIEW_CODE=123456
   ```
   (значения примерные — выберите свои; номер должен быть формата +7XXXXXXXXXX и не принадлежать реальному клиенту; код — 6 цифр; не используйте эти же значения в разработке.)
2. Перезапустить API: `docker compose -f docker-compose.prod.yml up -d`.
3. Один раз создать аккаунт: `docker compose -f docker-compose.prod.yml exec api python -m app.bootstrap --review-account`.
   Команда должна создать клиента «Тест Ревью» (телефон `REVIEW_PHONE`), демо-абонемент (**12 посещений на 30 дней**, секция «Бокс»), несколько отметок посещений за последние дни (стрик, кольцо и история не пустые), пару достижений, одну запись веса — чтобы экраны не были пустыми. Подписка ИИ у аккаунта **не включена**: ревьюер проверяет покупку через sandbox.
4. Для Staff: завести в админке сотрудника-администратора `review_staff` (логин) / `{пароль ревью-сотрудника}` (роль «Администратор»), с телефоном `{телефон сотрудника}`. Если нужно — создать 2–3 тестовых клиента, чтобы сканер и список клиентов не были пустыми.
5. Проверка: войти в приложение с `REVIEW_PHONE` / `REVIEW_CODE`; после ревью — **сменить `REVIEW_CODE`** либо отключить переменные.

Безопасность: этот вход даёт доступ только к одному демо-аккаунту без реальных данных; удаление аккаунта у демо-пользователя должно пересоздаваться командой bootstrap (ревьюер может нажать «Удалить аккаунт» — это нормально и требуется Apple 5.1.1(v)).

## 2. Поле «Sign-in required: demo account»

**Apple (App Store Connect → Sign-In Information):** отметить «Sign-in required».
* User name: `+77000000000`  (поле «phone number»; если поле принимает только e-mail-формат, указать в Notes)
* Password: `123456` (это одноразовый код входа; приложение запрашивает номер телефона, затем код из SMS — для этого номера SMS не отправляется, код всегда 123456)

**Google Play (App access → Instructions):** выбрать «All or some functionality is restricted», добавить инструкцию:
```
Login: phone +77000000000 → tap "Get code" → enter code 123456.
No SMS is sent for this test number. Account is pre-filled (subscription card, visits).
```

Подставьте свои значения `{REVIEW_PHONE}`, `{REVIEW_CODE}` — они должны совпадать с `.env` сервера.

**Staff (отдельное приложение):** User name: `review_staff`, Password: `{пароль ревью-сотрудника}`.

## 3. Поле «Notes» — английский (вставить как есть)

```text
Baibek Fighters is the companion app of a martial-arts gym in Kazakhstan (MMA, boxing, wrestling, kickboxing, grappling, kids groups). Members enter the gym by a dynamic QR code, see their gym membership card and schedule, keep a training streak, log their weight and measurements, and use an optional paid AI assistant.

HOW TO SIGN IN
Sign-in is by phone number + SMS code (we use our own account system; there are no third-party/social logins, so Sign in with Apple is not applicable, Guideline 4.8).
Test account: phone {REVIEW_PHONE}, code {REVIEW_CODE}. No SMS is sent for this number; enter the code above.
The account has an active demo membership (12 visits / 30 days) and some visit history.

WHERE TO LOOK
- Home: membership ring (visits left), streak, next class, news.
- "My QR" button: full-screen dynamic QR for gym entry (refreshes every 30 s). It is scanned by gym staff with the separate Baibek Staff app.
- Schedule: weekly timetable and class booking.
- Progress: weight/measurements log. Round timer works offline.
- Profile: language (ru/kk), notifications, delete account.
- AI assistant (calories by photo, workout/meal plans, chat coach): requires an auto-renewable subscription (product IDs ai_monthly, ai_yearly) sold ONLY through In-App Purchase. The paywall has "Restore Purchases", price, renewal terms and links to Terms/Privacy. Test it with a sandbox account.

PAYMENTS (Guideline 3.1.1 / 3.1.3(e))
- Gym memberships are paid for in person at the gym (cash or bank transfer by the gym's cashier). They give access to PHYSICAL services (martial-arts training sessions) consumed outside the app, so they are not sold with In-App Purchase (Guideline 3.1.3(e), Person-to-Person/real-world services). The app only displays the membership status. The app does not unlock any digital content for gym membership.
- All digital content (AI assistant) is sold only via In-App Purchase auto-renewable subscriptions; no other payment method is offered for it.

ACCOUNT DELETION (5.1.1(v))
Profile → "Delete account" (confirmation dialog). It erases personal data and revokes sessions.

DATA EXPORT
Users can request a copy of their data at {поддержка e-mail} (30 days) {and in the app: Profile → Download my data — if implemented in s15}.

PERMISSIONS
Camera / photo library are requested only when the user chooses a profile photo, a progress photo or a meal photo. Notifications: push reminders about classes and membership (optional).

HEALTH / AI (1.4.1, 5.1.2)
The app does not provide medical advice or diagnose. Weight/measurements are entered by the user, are used only inside the app, and are not shared with advertisers or third parties. AI answers are informational and the paywall/app state that AI does not replace a doctor. The AI provider receives only the user's request text, a meal photo (not stored on our servers) and an anonymous questionnaire (age, height, weight, goal) – no name or phone.

CHILDREN
Child profiles are created only by a parent/guardian inside the parent's account (to give a child a QR and a membership). Children do not sign in themselves. The app is not in the Kids Category and is not directed to children under 13.

There is no demo mode in the release build. Support: {поддержка e-mail}.
```

## 4. Поле «Notes» — русский (для внутренних заметок и Google)

```text
Baibek Fighters — приложение бойцовского зала в Казахстане: вход по динамическому QR, карта абонемента, расписание, стрик, прогресс, таймер раундов и платный ИИ-помощник.

ВХОД. Телефон + SMS-код (своя система аккаунтов, соцсетей нет — «Вход через Apple» не требуется, 4.8). Тестовый аккаунт: телефон {REVIEW_PHONE}, код {REVIEW_CODE}. SMS для этого номера не отправляется. В аккаунте демо-абонемент (12 посещений на 30 дней) и история посещений.

ГДЕ ЧТО. Главная — кольцо абонемента, стрик, ближайшее занятие. «Мой QR» — полноэкранный QR (обновляется каждые 30 с), его сканирует персонал приложением Baibek Staff. Расписание. Прогресс. Профиль → язык, уведомления, «Удалить аккаунт». ИИ-помощник — подписка ai_monthly / ai_yearly через In-App Purchase / Google Play Billing; на экране подписки есть «Восстановить покупки», цена, условия автопродления, ссылки на оферту и политику. Проверять через sandbox.

ОПЛАТА. Абонементы зала оплачиваются в зале (наличные/перевод через кассира) — это физическая услуга, потребляемая вне приложения (Apple 3.1.3(e); Google — physical goods and services exempt). Приложение лишь показывает статус абонемента и не открывает цифрового контента за абонемент. Всё цифровое (ИИ) продаётся только через магазин.

УДАЛЕНИЕ АККАУНТА: Профиль → «Удалить аккаунт». ДАННЫЕ: копия данных — по запросу на {поддержка e-mail}. ЗДОРОВЬЕ: приложение не даёт медицинских советов, ИИ не заменяет врача. ДЕТИ: детский профиль создаёт только родитель, дети сами не входят; Kids Category не выбрана. Демо-режима в релизной сборке нет.
```

## 5. Baibek Staff — заметки для ревью

```text
Baibek Staff is an internal tool for employees (administrators and trainers) of the Baibek Fighters gym. It is distributed privately (TestFlight / Unlisted / closed testing), there is no public registration. Sign-in: login "review_staff", password "{пароль ревью-сотрудника}" (phone-or-login field).
Main screens: Today (check-ins of the day), Scanner (camera scans a client's QR code; full-screen green/red result), Clients (search, client card, manual check-in), Groups (class lists). The camera is used only to read QR codes; frames are not stored or sent. If the camera is unavailable in the review environment, the scanner shows a retry state; the other screens work without it.
Registering a membership sale at the front desk records a payment made in person (cash/bank transfer); no digital goods are sold in this app and it has no In-App Purchases. Client data shown in the app is accessible only to authorized staff, role-based (trainers do not see money).
```
Русский вариант: Baibek Staff — внутренний инструмент сотрудников зала (администраторы и тренеры), закрытое распространение; логин `review_staff`, пароль `{пароль ревью-сотрудника}`. Камера — только чтение QR. Продажа абонемента на ресепшене фиксирует оплату, принятую в зале; цифровых товаров и IAP в приложении нет.

## 6. Что проверит ревьюер — и где это в приложении

| Требование | Где смотреть |
|---|---|
| Вход без SMS | Экран входа → `REVIEW_PHONE` / `REVIEW_CODE` |
| Подписка ИИ + Restore | Любая ИИ-функция (напр. «Калории по фото» после бесплатных анализов) → экран «ИИ-помощник» (пейволл): кнопки «Оформить подписку», «Восстановить покупки», ссылки «Условия» и «Политика конфиденциальности», текст об автопродлении. Точный путь в меню `{уточнить по скриншотам docs/store/screenshots}` |
| Удаление аккаунта | Профиль → «Удалить аккаунт» |
| Выгрузка данных | Пока — запрос на `{поддержка e-mail}` (политика п. 6); кнопка в приложении запланирована в s15 `{подтвердить}` |
| Политика / оферта | `https://<домен>/legal/privacy`, `/legal/offer` (из пейволла и профиля) |
| Нет входа через соцсети | Экран входа: только телефон + код → 4.8 неприменимо |
| Нет demo-режима в релизе | Релиз собирается без `--dart-define=DEMO=true` (`flutter build ipa --release --dart-define=API_URL=…`); проверить, что экран входа не предлагает «демо» |
| Sandbox-подписка | Apple: sandbox-тестер (App Store Connect → Users and Access → Sandbox). Google: License testers (Play Console → Settings → License testing) |

## 7. Пробелы / расхождения
* **Backend**: `REVIEW_PHONE`, `REVIEW_CODE`, `--review-account` не реализованы (см. вверху).
* `{REVIEW_PHONE}`, `{REVIEW_CODE}`, `{пароль ревью-сотрудника}`, `{телефон сотрудника}`, `{поддержка e-mail}`, `<домен>`.
* Кнопки «Выгрузить мои данные» в приложении нет; по политике — запрос письмом.
* Путь до экрана подписки в меню — уточнить по скриншотам.
* Если у Apple поле логина не принимает формат телефона — оставить в поле «User name» текст `+77000000000` (допускается любая строка) и продублировать в Notes.
