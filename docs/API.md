# Baibek Fighters — контракт API (v1)

Источник истины для мобильного приложения (этап s2). Изменения контракта — только вместе с правкой этого файла.
Интерактивная схема сервера: `GET /docs` (Swagger), но **эта страница главнее**.

* Базовый URL: `http://<host>:8000/api/v1`
* Формат: JSON, UTF-8. Деньги — **целые тенге** (`20000` = «20 000 ₸»). Даты — `YYYY-MM-DD`, моменты времени — ISO-8601 с часовым поясом.
* Часовой пояс зала — **Asia/Almaty (UTC+5)**: «день посещения», недели (Пн–Вс) и месяцы считаются по нему. Время занятий (`start_time`) — локальное зальное.
* CORS: для веб-сборки приложения включён `CORSMiddleware` (`allow_origins` из переменной `CORS_ORIGINS`, по умолчанию `*`; в проде задайте список доменов).
* Авторизация: `Authorization: Bearer <access_token>`. Без токена доступны только `/auth/*` и `/config`.
* Профили: у каждого пользователя есть **свой профиль** (`is_child=false`) и 0..N **детских**. Почти все данные (QR, абонементы, стрик, посещения, вес…) принадлежат профилю. Эндпоинты принимают необязательный `profile_id` (query или тело); если не передан — используется свой профиль. Чужой `profile_id` → `404 profile_not_found`.

## Ошибки

Любая ошибка — HTTP-статус ≥ 400 и тело:

```json
{ "error": { "code": "otp_invalid", "message": "Неверный код" } }
```

Ошибки валидации (`422`) дополнительно содержат `fields`:

```json
{ "error": { "code": "validation_error", "message": "Некорректные данные запроса",
             "fields": [{ "field": "stars", "message": "Input should be less than or equal to 5" }] } }
```

Приложение ориентируется на `code` (стабильный), `message` — человекочитаемый русский текст.

| HTTP | code | Когда |
|---|---|---|
| 401 | `unauthorized` / `token_invalid` | нет/просрочен/отозван токен → обновить через `/auth/refresh`, иначе на экран входа |
| 403 | `account_deleted` | вход в удалённый аккаунт |
| 403 | `no_membership` | запись на секцию без действующего абонемента |
| 404 | `profile_not_found`, `membership_not_found`, `plan_not_found`, `slot_not_found`, `booking_not_found`, `attendance_not_found`, `notification_not_found`, `section_not_found`, `not_found` | объект не найден или принадлежит другому пользователю |
| 400 | `phone_invalid` (422), `otp_invalid`, `booking_not_required`, `date_out_of_range`, `class_started`, `referral_invalid`, `provider_unknown`, `cannot_delete_self` | неверные данные |
| 409 | `membership_inactive`, `already_booked`, `class_cancelled`, `too_late_to_cancel`, `already_rated` | конфликт состояния |
| 404/409 | `promo_*`, `gift_not_found`, `gift_redeemed`, `gift_expired`, `tournament_not_found`, `apply_closed`, `entry_confirmed` | промокоды, подарки, турниры (s18, §14) |
| 413/415 | `file_too_large`, `unsupported_media` | загрузка аватара (JPEG/PNG/WEBP/GIF до 5 МБ) |
| 429 | `otp_too_often` | SMS чаще раза в минуту (в dev-режиме не применяется) |
| 501 | `provider_unavailable` | выбран платёжный провайдер `kaspi`/`freedompay` (заглушки) |

---

## 1. Авторизация

Токены: `access_token` живёт 30 минут, `refresh_token` — 60 дней. `POST /auth/logout` отзывает все токены пользователя.

### `POST /auth/otp/request`
```json
{ "phone": "+7 700 111 22 33" }
```
Телефон нормализуется (`8…`, `7…`, `+7 (700) 111-22-33` → `+77001112233`), иначе `422 phone_invalid`.
```json
{ "ok": true, "ttl_seconds": 300 }
```
В dev-режиме (`APP_ENV=dev`) код всегда **0000** и пишется в лог сервера; в проде — случайный 4-значный код через SMS-провайдера (Mobizon.kz).

### `POST /auth/otp/verify`
```json
{ "phone": "+77001112233", "code": "0000", "referral_code": "BFK7M2Q", "consent": true, "consent_version": "2026-10-11" }
```
`referral_code` необязателен, учитывается только при **первом** входе. 5 неверных попыток блокируют код.
**Согласие (s15).** `consent: true` — клиент поставил галочку «принимаю пользовательское соглашение и даю согласие на обработку
персональных данных» (ссылки: `/legal/terms`, `/legal/privacy`, `/legal/consent`). Сервер сохраняет время и версию документов
(`app.legal_version` из конфига). В проде новому пользователю без `consent` → `422 consent_required` (код SMS при этом **не сгорает** —
после галочки подходит тот же). В dev согласие не обязательно.
**Лимиты (s15).** Проверка кода — до 60 запросов за 10 минут с одного IP, `/auth/refresh` — 60/мин → `429 rate_limited`.
```json
{
  "access_token": "eyJ...", "refresh_token": "eyJ...", "token_type": "bearer", "expires_in": 1800,
  "is_new": true,
  "user": { "id": 1, "phone": "+77001112233", "lang": "ru", "onboarded": false, "referral_code": "BFK7M2Q",
            "consent_ok": true, "legal_version": "2026-10-11" }
}
```
Если `onboarded=false` — показать онбординг (его можно пропустить, см. `/me/onboarding`).

### `POST /auth/refresh`
```json
{ "refresh_token": "eyJ..." }
```
→ `{ "access_token", "refresh_token", "token_type", "expires_in" }`. Ошибка `401 token_invalid` → выйти на экран входа.

### `POST /auth/logout` → `{ "ok": true }`

---

## 2. Конфиг зала и приложения (без авторизации, s9 CMS)

### `GET /app/config` (также короткий адрес `GET /api/app/config`)
Всё, что зал меняет в админке без новой сборки: бренд, контакты, часы, реквизиты, тексты зала, фото-слоты, переопределённые строки, цены ИИ.
```json
{
  "version": "3f2a9c41d0b7e115",
  "brand": { "name": "BAIBEK FIGHTERS", "logo_url": "/uploads/branding/….svg", "accent": "#51D33A",
             "palette": { "accent": "#51D33A", "grad_a": "#98DE1E", "grad_b": "#05C754", "stroke": "#87A04D",
                          "on_accent": "#001D00", "hero_top": "#1A4210", "hero_mid": "#0C220C" } },
  "contacts": { "address": "г. Алматы, …", "address_kk": "", "map_url": "https://2gis.kz/…", "lat": "43.2389", "lng": "76.8897",
                "phones": ["+7 700 123 45 67"], "whatsapp": "+77001234567", "instagram": "@baibek.fighters", "telegram": "" },
  "hours": { "days": ["07:00–22:00", "…Пн…Вс, пусто = выходной"], "note": "" },
  "legal": { "legal_form": "ИП", "legal_name": "", "bin": "", "bank_name": "", "iban": "", "bik": "", "legal_address": "" },
  "texts": { "about_text": "# …", "about_text_kk": "", "rules_text": "", "rules_text_kk": "", "offer_text": "", "offer_text_kk": "",
             "privacy_text": "", "privacy_text_kk": "" },
  "slots": { "login_hero": "/uploads/slots/….webp" },
  "strings": { "loginTitle": { "ru": "Заходи", "kk": "Кір" } },
  "ai": { "enabled": false, "price_monthly": 2490, "price_yearly": 19900 },
  "app": { "min_version": "", "min_staff_version": "", "update_url": { "android": "", "ios": "" }, "legal_version": "2026-10-11" },
  "booking_cancel_hours": 2, "weekly_streak_norm": 2,
  "refresh_minutes": 15
}
```
* **Обновление приложения (s15).** `app.min_version` / `app.min_staff_version` — минимальные поддерживаемые версии клиента и Staff
  (задаются в админке «Настройки → Приложение»). Версия приложения ниже — полноэкранный экран «Обновите приложение» с кнопкой на
  `app.update_url[платформа]` (пусто — страница приложения в сторе). Пусто / сеть недоступна — ограничений нет. `app.legal_version` —
  текущая версия юридических документов (см. `consent_ok` в `/me`).
* **Версия и трафик.** `version` — хеш содержимого, он же `ETag`. Приложение шлёт `If-None-Match: "<version>"`; если в админке ничего не меняли — `304` без тела. `Cache-Control: no-cache`.
* **Когда обновлять:** при запуске (сначала показываем кэш с устройства), при возврате в приложение и раз в `refresh_minutes`.
* **Палитра** считается на сервере из акцента (`palette`): лайм по умолчанию — ровно токены STYLE_GUIDE; приложение формулу не дублирует.
* **Фото-слоты** (`slots`): ключ = имя встроенного фото (`login_hero`, `onb_welcome`, `onb_goal`, `onb_sections`, `hero_inline`, `qr_bg`, `news_tournament`, `news_camp`, `sec_mma|boxing|wrestling|kickboxing|grappling|kids`). Нет ключа — встроенное фото.
* **Строки** (`strings`): ключ = ключ l10n приложения (`loginTitle`, `loginSub`, `onbWelcomeTitle`, `onbWelcomeSub`, `onbFinishTitle`, `onbFinishSub`, `homeHeroNamed`, `homeHeroAnon`, `helloNoName`, `membershipCard`, `streak`, `nextClass`, `news`, `plansTitle`, `trialTitle`, `trialSub`, `aboutGym`). Нет языка — русский, нет ключа — строка из сборки.
* **Тексты зала** — простая разметка: `# заголовок`, `- пункт`, `**жирный**`, пустая строка — абзац.
* `logo_url` — относительный путь (дополняется хостом), SVG или WebP; `null` — эмблема «BF». `ai.enabled` уже учитывает ключ на сервере.

### `GET /config` — старый формат (до s9), оставлен для установленных сборок
`{ "gym_name", "logo_url", "color_primary", "color_accent", "color_bg", "contact_phone", "contact_address", "contact_instagram", "about_text", "booking_cancel_hours", "ai_enabled", "weekly_streak_norm", "version" }` — поля берутся из нового конфига (`color_*` = акцент).

---

## 3. Профиль, дети, онбординг, главная

Объект **Profile**:
```json
{ "id": 1, "is_child": false, "name": "Ерлан Ахметов", "avatar_url": "/uploads/avatars/ab.jpg",
  "birth_date": "1999-09-15", "gender": "m", "height_cm": 174, "weight_kg": 73.0,
  "experience": "newbie", "goal": "learn", "section_ids": [2],
  "target_weight_kg": null, "target_date": null, "weight_class": null }
```
Допустимые значения: `gender` `m|f`; `experience` `newbie|1_3|3_plus|pro`; `goal` `lose_weight|get_fit|learn|compete`.

### `GET /me`
```json
{ "user": { "id": 1, "phone": "+77011000001", "lang": "ru", "onboarded": true, "push_enabled": true,
            "hide_from_leaderboard": false, "referral_code": "DEMO001",
            "consent_ok": true, "legal_version": "2026-10-11" },
  "profiles": [ { "...Profile (свой)": "" }, { "...Profile (ребёнок)": "" } ],
  "discount_percent": 0 }
```
`discount_percent` — скидка на первую покупку (реферальная), применяется сервером автоматически.

### `PATCH /me`
`{ "lang": "ru|kk", "push_enabled": true, "hide_from_leaderboard": false }` (любые поля) → объект `user`.

### `POST /me/onboarding`
Тело — любое подмножество полей: `name, birth_date, gender, height_cm, weight_kg, experience, goal, section_ids`. Пустое `{}` = «пропустить». Ставит `onboarded=true`.
→ `{ "user": {…}, "profile": {…Profile…} }`

### `PATCH /me/profile?profile_id=` — частичное обновление профиля (те же поля) → Profile.
### `POST /me/avatar?profile_id=` — `multipart/form-data`, поле `file` → Profile (с новым `avatar_url`).

### `GET /profiles` → массив Profile. `POST /profiles` (201) — добавить ребёнка:
```json
{ "name": "Алихан", "birth_date": "2016-03-01", "gender": "m", "section_ids": [6], "parent_consent": true }
```
`parent_consent: true` — родитель/законный представитель подтвердил согласие (ссылка `/legal/parent-consent`); в проде без него
`422 parent_consent_required`. Время согласия хранится в профиле ребёнка.
(s19) Дата рождения — от 1920 года до сегодня (`422`); не больше 10 детей на аккаунт → `409 too_many_children`.
`PATCH /profiles/{id}` — правка (поля как в `/me/profile`). `DELETE /profiles/{id}` — удалить детский профиль (свой удалить нельзя → `400 cannot_delete_self`).

`consent_ok=false` — версия юридических документов выросла (или аккаунт создан до s15): приложение один раз показывает «Обновились
документы» и шлёт `POST /me/consent`.

### `POST /me/consent` (s15) — `{ "version": "2026-10-11" }` → `{ "ok": true, "legal_version": "…" }`
Фиксирует согласие на текущую версию документов (время и версия сохраняются). Версия не совпала с текущей → `409 legal_version_changed`.

### `GET /me/export` (s15) — выгрузка всех своих данных
`200`, JSON-файл (`Content-Disposition: attachment; filename="my-data.json"`): аккаунт, профили (в т.ч. детские), абонементы, платежи,
посещения, записи, замеры веса, дневник питания, ИИ-планы и чат, уведомления, рефералы, оценки занятий, заметки тренера. Служебные поля
(`token_version`, внешние id платежей) не выгружаются. Чужие данные не попадают. Право субъекта ПД на доступ к своим данным.

### `DELETE /me` — удаление аккаунта (App Store): персональные данные стираются, токены отзываются → `{ "ok": true }`.

### `GET /me/qr?profile_id=` — динамический QR
```json
{ "token": "bf1.1.1791407894.jCuPyNhbDt1loZ-CiqaCfg2kmQ564mVbQ4BIcvWexjY",
  "profile_id": 1, "expires_at": "2026-10-07T21:18:14+00:00", "ttl_seconds": 60, "refresh_in_seconds": 30 }
```
Токен = `bf1.<profile_id>.<exp_unix>.<HMAC-SHA256 base64url>`. Его **целиком** кодируют в QR-картинку. Живёт 60 с — приложение запрашивает новый каждые 30 с (и при каждом открытии экрана). Яркость экрана — на максимум.

### `GET /home?profile_id=` — всё для главного экрана одним запросом
```json
{
  "profile": { "...Profile": "" },
  "membership": {
    "id": 2, "profile_id": 1, "plan_id": 7, "name": "Бокс + ММА · 20 занятий", "section_ids": [2, 1],
    "status": "active", "visits_total": 20, "visits_left": 19, "starts_on": "2026-10-01", "ends_on": "2026-10-31",
    "duration_days": 30, "days_left": 23
  },
  "memberships_count": 2,
  "streak": { "current": 34, "best": 34, "week_current": 6, "week_best": 6, "last_attendance": "2026-10-07" },
  "week": [ { "date": "2026-10-05", "weekday": 0, "trained": true, "today": false }, "…7 элементов Пн–Вс…" ],
  "next_class": { "...элемент расписания (см. §4)": "", "minutes_until": 615 },
  "news": [ { "id": 1, "title": "Открытый турнир", "body": "…", "image_url": null, "link_url": null } ],
  "unread_notifications": 1,
  "total_visits": 29
}
```
`membership` — «главный» абонемент (приоритет: активный с ближайшим окончанием → без посещений → истёкший), `null` если абонементов никогда не было. `next_class` — ближайшее неотменённое занятие секций клиента за 7 дней (`null`, если нечего показать). `visits_total/visits_left = null` → безлимит.

---

## 4. Секции, тренеры, расписание, тарифы

### `GET /sections` → `{ "items": [ … ] }`
```json
{ "id": 1, "name": "ММА", "name_kk": "", "description": "…", "description_kk": "", "photo_url": "/uploads/sections/….webp",
  "age_min": 16, "age_max": null, "color": "#E10600", "icon": "sports_mma", "capacity": 15,
  "requires_booking": true, "is_kids": false, "sort": 0, "trainer_ids": [2] }
```
`*_kk` пусто — показывать русское. `photo_url` — фото плитки из админки (нет — встроенное фото секции). `icon` — имя иконки Material (`sports_mma`, `sports_kabaddi`, …); неизвестное имя → иконка по умолчанию.

### `GET /trainers` / `GET /trainers/{id}`
```json
{ "id": 1, "name": "Бауыржан Сериков", "bio": "…", "regalia": "…", "photo_url": null, "section_ids": [2, 4] }
```

### `GET /schedule?from=2026-10-05&to=2026-10-11&section_id=&trainer_id=&profile_id=`
По умолчанию — текущая неделя; максимум 31 день. Отменённые занятия приходят с `cancelled=true` (показывать зачёркнутыми).
```json
{ "from": "2026-10-08", "to": "2026-10-08", "items": [ {
  "slot_id": 2, "date": "2026-10-08", "weekday": 3, "start_time": "19:00", "end_time": "20:30",
  "starts_at": "2026-10-08T19:00:00+05:00", "ends_at": "2026-10-08T20:30:00+05:00",
  "section": { "id": 1, "name": "ММА", "color": "#E10600", "requires_booking": true },
  "trainer": { "id": 2, "name": "Данияр Оспанов", "photo_url": null },
  "room": "Большой зал", "room_id": 1, "capacity": 15, "booked": 3, "cancelled": false, "changed": false, "note": "",
  "my_booking": { "id": 12, "status": "booked" }
} ] }
```
`booked` — число записавшихся (без листа ожидания). `changed=true` — занятие на эту дату изменено в админке (перенос времени, замена тренера, другой зал): `start_time`/`trainer`/`room` уже новые, `note` — комментарий зала; записанным и клиентам секции уходит уведомление `kind=schedule`. Залы/площадки — справочник в админке (`room_id`). `my_booking` — запись выбранного профиля (`status`: `booked|waitlist`) или `null`.

### `GET /plans?section_id=` → `{ "items": [ … ] }`
```json
{ "id": 2, "name": "Бокс · 12 занятий", "name_kk": "", "description": "", "description_kk": "", "section_ids": [2],
  "audience": "all", "price": 16000, "visits": 12, "duration_days": 30, "start_on_first_visit": false,
  "old_price": 20000, "promo_label": "−20 % до 31.10", "promo_label_kk": "", "promo_until": "2026-10-31" }
```
`audience`: `all|adults|kids`. Акция: `old_price` (зачеркнуть) и `promo_label` приходят только пока акция действует, иначе `null`/`""`. `visits=null` — безлимит; `section_ids` из нескольких секций — комбо. Цену отображать как «20 000 ₸».

---

## 5. Абонементы и оплата

Статусы абонемента (`status`): `active` · `expired` (срок вышел) · `exhausted` (срок идёт, посещения закончились) · `closed` (закрыт при переносе остатка). Для UI: active/expired — основные, `exhausted` показывать как «закончились посещения» с кнопкой «Продлить».

### `GET /memberships?profile_id=` → `{ "items": [ Membership ] }` (новые первыми)
### `GET /memberships/{id}` → Membership

Заморозок нет (решение заказчика, s9): эндпоинтов `freeze-requests` и полей `freeze_*`/`frozen_until` больше нет. Если клиент болел — администратор продлевает срок в админке («± дней срока»).

### `POST /payments` (201) — покупка / продление
(s19) Повтор той же покупки (клиент, профиль, тариф, сумма, способ) в течение 90 с возвращает прежний платёж, а не создаёт второй. Если после промокода сумма 0 — платёж сразу `paid` без провайдера (то же для `POST /gifts`).
```json
{ "plan_id": 2, "profile_id": 26, "provider": "mock", "promo_code": null }
```
`profile_id` — кому покупаем (по умолчанию себе; ребёнку — id детского профиля), `provider` — `mock` (по умолчанию из настроек сервера; в демо мгновенная «оплата»), `kaspi`/`freedompay` — пока `501 provider_unavailable`.
```json
{ "payment": { "id": 49, "profile_id": 1, "plan_id": 2, "plan_name": "Бокс · 12 занятий", "membership_id": 51,
               "amount": 20000, "method": "mock", "status": "paid",
               "created_at": "2026-10-08T07:00:00+00:00", "paid_at": "2026-10-08T07:00:00+00:00" },
  "redirect_url": null,
  "membership": { "...Membership": "" } }
```
`promo_code` — промокод (s18, §14). Для боевых провайдеров будущая схема такая: `status="pending"`, `membership=null`, `redirect_url` — куда отправить клиента (WebView/Kaspi), затем приложение опрашивает `GET /payments`/`GET /memberships` до появления абонемента. `amount` учитывает реферальную скидку.

### `GET /payments?profile_id=` → `{ "items": [ Payment ] }` — история оплат (до 100).

### `POST /payments/webhook/{provider}` — для провайдеров (`kaspi`, `freedompay`), не для приложения (s15)
Подпись: заголовок `X-Signature` = hex HMAC-SHA256 **сырого тела** запроса с секретом `KASPI_WEBHOOK_SECRET` / `FREEDOMPAY_WEBHOOK_SECRET`.
Тело: `{ "external_id": "…", "status": "paid" | "failed", "amount": 20000 }`. Ответы: `200 {"ok":true,"result":"paid|failed|already_paid"}` (повторная
доставка безопасна — абонемент создаётся один раз), `401 bad_signature`, `503 webhook_not_configured` (секрет не задан — приём выключен),
`404` (неизвестный провайдер / платёж не найден), `400 amount_mismatch`. Точный формат тела конкретного провайдера сверяется при
получении договора (см. `docs/DECISIONS.md`).

### Публичные юридические страницы (HTML, без авторизации, s15)
`GET /legal/{privacy|terms|offer|consent|parent-consent}?lang=ru|kk` — политика конфиденциальности, пользовательское соглашение,
публичная оферта (для Kaspi), согласие на обработку ПД, согласие законного представителя. Тексты — шаблоны `backend/app/legal/` с
подстановкой реквизитов зала из админки (пустой реквизит виден как «[не указано]»); зал может заменить политику/соглашение/оферту
своим текстом в админке. Короткие адреса `/privacy`, `/terms`, `/offer` → редирект. Эти адреса указываются в Google Play и App Store.

### Служебное (s15)
`GET /health` — процесс жив (Docker). `GET /health/ready` — ещё и БД отвечает (`503`, если нет) — для UptimeRobot.
Общие ответы `429 rate_limited` — превышен лимит запросов (ИИ 40/мин, скан 90/мин и т.п., см. `docs/SECURITY.md`).

---

## 6. Посещения, стрик, ачивки, лидерборд

Поясов нет (решение заказчика 11.10, s10): `GET /level`, `home.level`, `config.belts` и `level` в ответе скана удалены — остаются только ачивки.

Отметку ставит **администратор** сканером (веб-админка) — приложение клиента только показывает QR. Клиент видит результат на главной (`/home`, `/streak`) и в пуш/ленте.

### `GET /attendances?profile_id=&limit=50&offset=0`
```json
{ "total": 21, "items": [ { "id": 21, "date": "2026-10-02", "checked_at": "2026-10-02T19:00:00+05:00",
  "section": { "id": 2, "name": "Бокс", "color": "#F5B301" }, "method": "qr", "rating": null } ] }
```
`rating` — поставленная оценка 1–5 или `null` (оценить можно из истории). Карточку «Как прошла тренировка?» на главной приложение показывает по `home.rate_prompt` (s18, §14).

### `POST /attendances/{id}/rating` (201)
`{ "stars": 5, "comment": "Круто" }` → `{ "ok": true }`. Повторная оценка → `409 already_rated`.

### `GET /streak?profile_id=`
```json
{ "current": 34, "best": 34, "week_current": 6, "week_best": 6,
  "last_attendance": "2026-10-07", "weekly_norm": 2 }
```
`current` — тренировок подряд по расписанию секций клиента; пропуск запланированной тренировки обнуляет стрик (заморозок нет); `week_current` — недель подряд с нормой `weekly_norm`; `best`/`week_best` — рекорды.

### `GET /achievements?profile_id=` → `{ "items": [ { "code": "first_visit", "title": "Первая тренировка", "title_kk": "…", "description": "…", "description_kk": "…", "icon": "flag", "earned": true, "earned_at": "…" } ] }`
Коды: `first_visit`, `visits_10|25|50|100|250`, `streak_5|10|25|50`, `weeks_4|12|26`, `early_bird`, `brought_friend`; s18 — `first_tournament`, `medal_gold`, `medal_silver`, `medal_bronze` (по результатам турниров из админки, снимаются при удалении результата). `earned=false` — серый бейдж, `true` — золотой.

### `GET /leaderboard?section_id=&month=2026-10&profile_id=`
```json
{ "month": "2026-10", "section_id": null,
  "items": [ { "rank": 1, "profile_id": 3, "name": "Нурсултан А.", "avatar_url": null, "visits": 3, "me": false } ],
  "me": { "rank": 14, "visits": 2, "hidden": false } }
```
Топ-20 по числу посещений за месяц. Скрывшие себя (`PATCH /me {hide_from_leaderboard:true}`) не показываются, но видят свой `rank`.

---

## 7. Запись на занятия и лист ожидания

Запись доступна только для секций с `requires_booking=true` и при действующем абонементе на секцию. Вместимость — `capacity` слота (или секции).

### `POST /bookings` (201)
```json
{ "slot_id": 2, "date": "2026-10-10", "profile_id": null }
```
→ `{ "id": 12, "slot_id": 2, "profile_id": 1, "date": "2026-10-10", "status": "booked", "start_time": "19:00", "end_time": "20:30", "section": { "id": 1, "name": "ММА" }, "trainer": "Данияр Оспанов", "room": "Большой зал" }`.
Если мест нет — `status: "waitlist"` и `waitlist_position`. Когда место освобождается, первому в листе приходит уведомление `kind=waitlist` и запись становится `booked`.
Окно записи — на `booking_days_ahead` (14) дней вперёд, не на начавшееся занятие.

### `GET /bookings?profile_id=` → `{ "items": [ Booking ] }` — будущие записи.
### `DELETE /bookings/{id}` — отмена, не позднее чем за `booking_cancel_hours` часов до начала (`409 too_late_to_cancel`); из листа ожидания можно выйти в любое время.

---

## 8. Новости, уведомления, устройства

### `GET /news` → `{ "items": [ { "id", "kind": "news|banner", "title", "title_kk", "body", "body_kk", "image_url", "link_url", "button_label", "button_label_kk", "starts_at", "created_at" } ] }`
Только активные в период показа (публикация по времени: `starts_at` в будущем — ещё не видна); баннеры первыми, затем `sort`. Если есть `link_url` — кнопка с текстом `button_label` (пусто — «Подробнее») открывает ссылку. Тот же формат — в `news` у `/home`.

### `GET /equipment` → `{ "items": [ { "id", "name", "name_kk", "photo_url", "quantity", "muscle_group" } ] }` — тренажёры и инвентарь зала (для ИИ-планов), s9.

### `GET /notifications?limit=50&offset=0`
```json
{ "unread": 1, "items": [ { "id": 1, "kind": "low_visits", "title": "Осталось мало посещений",
  "body": "По абонементу «Бокс · 12 занятий» осталось 2 посещ.", "data": { "membership_id": 2 },
  "profile_id": 1, "read": false, "created_at": "2026-10-07T21:13:42+00:00" } ] }
```
`kind`: `low_visits`, `ending`, `expired` (в `data.action="renew"` — показать кнопку «Продлить»), `class` (за 2 ч до записанной тренировки), `inactive`, `schedule`, `cancellation`, `waitlist`, `achievement`, `referral`, `membership`, `broadcast`. s18: `birthday` (поздравление, `data.profile_id`), `child_visit` (ребёнок отметился), `gift` (подарок на ваш номер / ваш подарок активирован, `data.gift_code`), `tournament` (тренер подтвердил/отклонил участие, `data.tournament_id`). `data` — служебные поля для перехода по тапу (`membership_id`, `slot_id`, `date`, `achievement`).
### `POST /notifications/{id}/read` → уведомление. `POST /notifications/read-all` → `{ "ok": true }`.

### `POST /devices` (201) — регистрация FCM-токена
`{ "token": "<fcm token>", "platform": "android|ios|web" }` → `{ "ok": true }`. Вызывать после входа и при `onTokenRefresh`; повтор безопасен. `DELETE /devices/{token}` — при выходе.

Push (FCM) приходит с `notification{title,body}` и `data{kind,…}` (строки). Если на сервере нет ключа Firebase, пуши не отправляются — всё равно доступна лента `/notifications`.

---

## 9. Рефералы, пробное занятие, прогресс

### `GET /referral`
```json
{ "code": "DEMO001", "invited": 2, "rewarded": 1, "bonus_visits_earned": 2, "friend_discount_percent": 10,
  "referrer_bonus_visits": 2, "applied_code": false, "pending_bonus_visits": 0 }
```
### `POST /referral/apply` — `{ "code": "DEMO001" }` (если не указали при входе) → `{ "ok": true, "discount_percent": 10 }`; `400 referral_invalid` — код чужой несуществующий/свой/уже применён.
Другу — скидка `friend_discount_percent` на первую покупку; пригласившему +`referrer_bonus_visits` посещений после первой покупки друга + ачивка `brought_friend`.

### `POST /trial-requests` (201) — `{ "name": "Друг", "phone": "+77010000000", "section_id": 2, "comment": "" }` → `{ "id": 1, "status": "new" }` (`phone` необязателен — берётся номер аккаунта). Лид появляется в админке.

### Вес и цель
* `GET /progress/weight?profile_id=` → `{ "items": [ { "id": 1, "date": "2026-09-03", "weight_kg": 84.0, "measurements": { "waist": 82 }, "note": "" } ], "target_weight_kg": null, "target_date": null, "weight_class": null }` (по возрастанию даты — сразу для графика).
* `POST /progress/weight` (201) — `{ "weight_kg": 80.5, "date": "2026-10-08", "measurements": { "chest": 100, "waist": 82, "hips": 98 }, "note": "", "profile_id": null }`. `date` по умолчанию сегодня. Обновляет текущий вес профиля.
* `DELETE /progress/weight/{id}`.
* `PUT /progress/target` — `{ "target_weight_kg": 78, "target_date": "2027-01-10", "weight_class": "до 80 кг", "profile_id": null }` → те же поля + `"warning"`: строка, если темп снижения быстрее ~1 кг/нед (показать мягкое предупреждение «обсудите с тренером»), иначе `null`.

---

## 9a. ИИ-помощник (`/ai/*`, этап s3)

Все эндпоинты требуют авторизации и принимают `profile_id` (по умолчанию свой профиль; лимит запросов — на аккаунт). Доступен, только если в админке включён `ai_enabled` **и** на сервере задан `AI_API_KEY`; `GET /config` отдаёт `ai_enabled` уже с учётом ключа. Иначе все эндпоинты кроме `/ai/status` отвечают `503 ai_disabled`. Модель — любая OpenAI-совместимая (`AI_BASE_URL`, `AI_MODEL`, `AI_VISION_MODEL`).
Ошибки: `429 ai_limit` (дневной лимит `ai_daily_limit` исчерпан), `502 ai_provider_error` (провайдер упал / вернул мусор — запрос в лимит не засчитывается), `422 profile_incomplete`, `422 bad_image`.
Платные (списывают 1 запрос из лимита): распознавание фото, генерация планов, сообщение в чат. Дневник и чтение — бесплатно.

### `GET /ai/status` (работает и при выключенном ИИ)
→ `{ "enabled": true, "daily_limit": 20, "used_today": 3, "remaining": 17, "disclaimer": "Советы ИИ носят справочный характер…" }`

### `GET /ai/norm?profile_id=` — суточная норма (Миффлин — Сан Жеор × активность × цель)
→ `{ "ready": true, "missing": [], "kcal": 2480, "protein": 144, "fat": 69, "carbs": 331, "bmr": 1780, "factor": 1.55 }`. Активность — по числу тренировок за 28 дней (≤1/нед 1.375 … ≥5/нед 1.725); цель `lose_weight` — дефицит 15 % (не ниже 1500/1200 ккал, детям дефицит не применяется). `ready=false` + `missing` (`gender|weight_kg|height_cm|birth_date`), если профиль неполный.

### `POST /ai/food/recognize` — `multipart/form-data`: `photo` (jpeg/png/webp ≤ 5 МБ), `profile_id`
→ `{ "items": [ { "name": "Плов", "grams": 300, "kcal": 540, "protein": 20.0, "fat": 22.0, "carbs": 62.0, "confidence": 0.8 } ], "comment": "…", "profile_id": 1 }`. Числа — на всю порцию. Ничего не сохраняет: клиент правит и сохраняет через `POST /ai/food`. Не еда → `items: []`.

### Дневник
* `GET /ai/food?date=2026-10-08&profile_id=` → `{ "date", "items": [ FoodEntry ], "totals": { "kcal", "protein", "fat", "carbs" }, "by_meal": { "breakfast|lunch|dinner|snack": { …totals } }, "norm": { …/ai/norm } }`
* `POST /ai/food` (201) — `{ "date": null, "meal": "lunch", "name": "Плов", "grams": 250, "kcal": 450, "protein": 17, "fat": 18, "carbs": 52, "source": "photo|manual", "profile_id": null }` → FoodEntry `{ "id", "date", "meal", "name", "grams", "kcal", "protein", "fat", "carbs", "source" }`
* `PATCH /ai/food/{id}` (любые поля FoodEntry кроме `date`), `DELETE /ai/food/{id}` → `{ "ok": true }`
* `GET /ai/food/history?days=7` → `{ "norm", "items": [ { "date", "kcal", "protein", "fat", "carbs" } ] }` (для мини-графика)

### Планы
* `POST /ai/plans/workout` (201) — `{ "trainings_per_week": 4, "notes": "", "profile_id": null }`. План на 7 дней от сегодняшней даты. Зальные занятия берутся из **реального расписания секций клиента** (по действующим абонементам, иначе по интересам из онбординга; отменённые исключаются) — сервер переписывает такие дни по расписанию, что бы ни ответила модель.
  → `{ "id", "kind": "workout", "params", "created_at", "content": { "summary", "tips": [..], "days": [ { "date", "weekday", "type": "gym|home|rest", "title", "time": "18:00"|null, "end", "section", "trainer", "duration_min", "exercises": [..] } ] } }`
* `POST /ai/plans/nutrition` (201) — `{ "days": 1, "preferences": "без молочного", "profile_id": null }` (`days` 1…7). Нужны пол, рост, вес, дата рождения (`422 profile_incomplete`).
  → `content`: `{ "summary", "tips", "days": [ { "day": 1, "total_kcal", "meals": [ { "meal", "title", "items": ["гречка — 150 г"], "kcal", "protein", "fat", "carbs" } ] } ] }`
* `GET /ai/plans?kind=workout|nutrition&limit=5` → `{ "items": [ Plan ] }` (новые первыми).

### Чат-тренер
* `GET /ai/chat?limit=60` → `{ "items": [ { "id", "role": "user|assistant", "content", "created_at" } ] }` (старые первыми)
* `POST /ai/chat` — `{ "message": "…≤1000", "profile_id": null }` → `{ "user": Msg, "reply": Msg, "remaining": 16 }`. В модель уходят последние 10 сообщений и краткая анкета клиента.
* `DELETE /ai/chat` — очистить историю.

Безопасность: системный промпт запрещает экстремальные сгонки веса, диагнозы, лекарства и добавки, для детей — только общеукрепляющее; приложение обязано показывать `disclaimer`.

---

## 9b. Платный ИИ: подписка IAP и планы по тренажёрам (этап s12)

ИИ — подписка через App Store / Google Play (`ai_monthly` 2 490 ₸, `ai_yearly` 19 900 ₸; цену показывает **стор**, `products[].price` — запасной вариант). Статус подписки на сервере — единственный источник истины: все платные вызовы проверяются здесь, а не в приложении.

### Доступ и ошибки
Платное действие = распознавание фото, генерация планов (тренировок, питания, «следующая неделя»), чат. Просмотр уже созданного (дневник, планы, история чата, отметка выполнения) подписки не требует.
* Без подписки: фото еды — пока осталось `free.food_photos_left` пробных (по умолчанию 3, настройка `ai_free_food_photos` в админке), остальное → **`402 ai_subscription_required`**.
* `429 ai_limit` — дневной лимит подписчика (`ai_daily_limit`), `429 ai_plan_limit` — недельный лимит планов (`ai_plans_per_week`, по умолчанию 3).
* `422 no_equipment` — в админке «Тренажёры» нет ни одного активного тренажёра (план тренировок строится только из них).

### `GET /ai/status` (расширен; работает и при выключенном ИИ)
```json
{ "enabled": true, "daily_limit": 20, "used_today": 3, "remaining": 17, "disclaimer": "…",
  "access": true,
  "subscription": { "active": true, "status": "active", "product_id": "ai_monthly", "platform": "google",
                    "expires_at": "2026-11-11T09:00:00+00:00", "auto_renew": true },
  "free": { "food_photos_total": 3, "food_photos_left": 3 },
  "products": [ { "id": "ai_monthly", "period": "month", "price": 2490 },
                { "id": "ai_yearly", "period": "year", "price": 19900, "save_percent": 33 } ],
  "legal": { "terms_url": "https://…/legal/offer", "privacy_url": "https://…/legal/privacy" } }
```
`subscription.status`: `none | active | grace | canceled` (отменено, но оплаченный срок идёт — доступ есть) `| expired | refunded`. `access = status in (active, grace, canceled)` и срок не истёк. `subscription` у пользователя без покупок: `{ "active": false, "status": "none", … null }`.

### `POST /ai/subscription/verify`
`{ "platform": "google|apple|mock", "product_id": "ai_monthly", "purchase_token": "…" (google), "signed_transaction": "<JWS>" (apple) }` → `{ "subscription": {…как в status}, "access": true }`.
Сервер сам идёт в Google Play Developer API (`subscriptionsv2.get`, затем `acknowledge`) или проверяет подпись JWS App Store (цепочка до корневого сертификата Apple); срок и статус берёт из ответа стора, не от приложения. `platform=mock` работает только в dev (`IAP_ALLOW_MOCK`). Ошибки: `400 iap_invalid` (стор не знает такой покупки / подпись неверна / чужое приложение), `409 iap_taken` (покупка уже привязана к другому аккаунту), `502 iap_store_error` (стор недоступен — повторить), `503 iap_not_configured` (на сервере нет ключей стора).
Приложение вызывает это после каждой покупки/восстановления **до** `completePurchase`.

### `POST /ai/subscription/restore`
`{ "platform": "google|apple", "purchases": [ { "product_id", "purchase_token"|"signed_transaction" } ] }` → как `verify` (берётся лучшая действующая). Пустой список → `404 iap_nothing_to_restore`.

### Серверные уведомления (не для приложения)
* `POST /webhooks/google-play?token=<IAP_WEBHOOK_TOKEN>` — Pub/Sub push (RTDN): продление, отмена, возврат, hold, истечение — сервер перечитывает покупку из Play и обновляет подписку.
* `POST /webhooks/app-store` — App Store Server Notifications v2 (`{"signedPayload": "<JWS>"}`): `DID_RENEW`, `DID_CHANGE_RENEWAL_STATUS`, `EXPIRED`, `GRACE_PERIOD_EXPIRED`, `REFUND`, `REVOKE`.
Каждое событие пишется в `ai_iap_events` (идемпотентность по id события). Каждое продление создаёт платёж `method=apple_iap|google_iap` (выручка ИИ в аналитике), возврат — переводит платёж в `refunded`.

### Планы тренировок по тренажёрам зала
`POST /ai/plans/workout` — `{ "trainings_per_week": 4, "notes": "", "limitations": "болит колено", "profile_id": null }` (201). План на 7 дней строится **только** из активных тренажёров/инвентаря зала (`GET /equipment`) + цель, опыт, расписание секций клиента и дни, когда он обычно ходит; `limitations` — ограничения/травмы. Ответ — Plan; `content` (версия 2):
```json
{ "version": 2, "week": 1, "summary": "…", "tips": ["…"],
  "days": [ { "date": "2026-10-12", "weekday": 0, "type": "gym|workout|rest", "title": "Грудь и трицепс",
              "time": "19:00"|null, "end": "20:30"|null, "section": "Бокс"|null, "trainer": "…"|null, "duration_min": 60,
              "exercises": [ { "name": "Жим лёжа", "equipment_id": 3, "equipment_name": "Скамья для жима", "sets": 3, "reps": "10-12",
                               "rest_sec": 90, "note": "", "alternatives": [ { "equipment_id": 5, "name": "Тренажёр Хаммер" } ] } ] } ] }
```
`type`: `gym` — занятие по расписанию зала (время/тренер из расписания; упражнения — необязательная ОФП-разминка), `workout` — самостоятельная тренировка на тренажёрах (без времени), `rest` — отдых. `equipment_id = null` — упражнение с собственным весом (отжимания, планка, скакалка…); любое упражнение с `equipment_id` ссылается на реальный активный тренажёр. `alternatives` — замена, если тренажёр занят (тот же тип нагрузки, тоже из списка зала). `reps` — строка («10-12», «30 сек»).
Plan дополнен: `"progress": { "2026-10-12": [0, 2] }` (индексы выполненных упражнений по датам), `"done_percent": 40`, `"trainer_edited": false`, `"trainer_edited_at": null`, `"week": 1`.
Старые планы (до s12) приходят в том же формате: строки-упражнения сервер превращает в `{ "name": "…", "equipment_id": null, "sets": null, "reps": "", "rest_sec": null, "note": "", "alternatives": [] }`.
* `POST /ai/plans/workout/{id}/next` — `{ "notes": "" }` (201) — **прогрессия**: следующая неделя на основе прошлой и % выполнения (выполнено ≥ 80 % — добавляет вес/повторы/подход, < 50 % — упрощает), `week` + 1, старт — через 7 дней после старта прошлого (но не раньше сегодня).
* `PUT /ai/plans/{id}/progress` — `{ "date": "2026-10-12", "exercise": 2, "done": true }` → Plan (отметка выполнения; подписка не нужна; чужой план → 404).
Тренер может править план клиента в админке (карточка клиента → «План тренировок ИИ» → «Править»); после правки `trainer_edited = true` — показать «Скорректировано тренером».

## 10. Для справки: сканер администратора (не мобильное API)

Админ-панель (`/admin/scanner`, сессия + CSRF) вызывает `POST /admin/scanner/scan` с `{ "token": "<QR-токен>", "section_id": null }` и получает:

```json
{ "ok": true, "code": "ok", "message": "Пропущен",
  "profile": { "id": 1, "name": "Ерлан Ахметов", "avatar_url": null, "is_child": false, "birth_date": "1999-09-15" },
  "section": { "id": 2, "name": "Бокс", "color": "#F5B301" }, "attendance_id": 210, "method": "qr",
  "membership": { "...Membership после списания": "" },
  "streak": { "current": 35, "best": 35, "week_current": 6, "week_best": 6, "last_attendance": "2026-10-08" },
  "total_visits": 30, "new_achievements": [ { "code": "visits_25", "title": "25 тренировок" } ],
  "checked_at": "2026-10-08T19:02:11+05:00" }
```
Коды `code` для красного экрана: `qr_invalid`, `qr_expired`, `qr_used`, `not_found`, `no_membership`, `expired`, `no_visits`, `already_checked_in`, `other_section` (s10, тренер — чужая группа); `choose_section` — у клиента несколько подходящих секций (в `options`), нужно выбрать.
Приложению клиента после отметки достаточно обновить `/home` (кольцо, стрик) — по пушу `achievement`/по таймеру на экране QR.

---

## 11. API приложения для сотрудников Baibek Staff (s10)

Префикс `/api/v1/staff`. Токены сотрудника — **отдельные** от клиентских (`typ=staff_access/staff_refresh`): клиентский токен сюда не пускает и наоборот. Права проверяет сервер; приложение лишь прячет недоступное по `permissions`. Каждое действие пишется в журнал `audit_log` с `source=staff_app` (кто, что, когда) — для аналитики s11.

Роли и права (`permissions`):

| Роль | Права |
|---|---|
| `owner`, `admin` | `scan`, `checkin`, `sell`, `money`, `clients_create`, `clients_all`, `classes_all` |
| `trainer` | `scan`, `checkin` — только свои секции/группы (карточка тренера привязана к сотруднику в админке), без денег и продаж |

### Вход
* `POST /staff/auth/login` — `{ "login": "+7 701 000 00 01" | "admin", "password": "…" }` → `{ "access_token", "refresh_token", "token_type", "expires_in", "staff": Staff }`. Телефон — в любом формате (8…, +7…, 10 цифр); телефон сотруднику задаёт владелец в админке («Сотрудники и роли»). Неверно → `401 bad_credentials`; 8 неудач за 15 мин → `429 too_many_attempts`.
* `POST /staff/auth/refresh` — `{ "refresh_token" }` → новая пара. Отозван → `401 token_invalid`.
* `POST /staff/auth/logout` — отзывает **все** токены сотрудника (`staff.token_version += 1`). Также токены отзываются при смене пароля/роли и отключении в админке.
* `GET /staff/me` → `Staff = { "id", "name", "login", "phone", "role", "role_title", "trainer_id", "permissions": [..] }`.

### Сканер и ручная отметка
* `POST /staff/scan` — `{ "token": "bf1.…", "section_id": null, "request_id": "a1b2…" }` → **ответ как у сканера админки (§10)** плюс при отказе тоже `profile`, `membership`, `streak` (красный экран с фото и именем). Дополнительный код `other_section` — у клиента абонемент только на чужие группы (тренер). `request_id` (≤64) — один на попытку: повтор после обрыва связи вернёт **тот же** ответ с `"replayed": true`, без второго списания (кэш 10 мин).
* `POST /staff/checkin` — `{ "profile_id", "section_id": null, "request_id" }` — ручная отметка (сел телефон), `method=manual`, `staff_id` — кто отметил. Ответ как у `scan`.

### Клиенты
* `GET /staff/clients?q=` (≥2 символов; имя или цифры телефона) → `{ "items": [ { "id", "name", "avatar_url", "is_child", "phone", "birth_date", "membership": Membership|null } ] }` (≤30; тренер — только клиенты своих секций).
* `POST /staff/clients` (201, `clients_create`) — `{ "phone", "name" }` → клиент + `"created": true|false` (номер уже есть — вернётся существующий).
* `POST /staff/clients/{id}/children` (201) — `{ "name", "birth_date": null }`.
* `GET /staff/clients/{id}` → `{ "profile", "parent"|null, "children": [..], "memberships": [Membership], "streak", "total_visits", "achievements", "attendances": [ { "id", "date", "time", "section", "method", "by" } ], "notes": [ { "id", "text", "by", "created_at" } ], "payments": [ { "id", "amount", "method", "status", "plan", "comment", "by", "created_at" } ] | null }` — `payments=null` у тренера. Чужой клиент для тренера → `403 forbidden`.
* `POST /staff/clients/{id}/notes` (201) — `{ "text" }` — заметка сотрудника (таблица `trainer_notes`).

### Продажа
* `GET /staff/plans` (`sell`) → `{ "items": [ { "id", "name", "price", "visits", "duration_days", "audience", "sections": ["Бокс"], "old_price", "promo_label" } ] }`.
* `POST /staff/sales` (201, `sell`) — `{ "profile_id", "plan_id", "method": "cash|kaspi_transfer|kaspi_qr", "amount": 18000|null, "comment": "", "request_id": "≥8 символов" }` → **чек**: `{ "payment_id", "number": "BF-000123", "created_at", "client", "plan", "amount", "method", "comment", "staff", "membership" }`. Создаёт оплаченный платёж и абонемент, клиенту — уведомление/пуш «Абонемент оформлен». Повтор с тем же `request_id` возвращает тот же чек (`"replayed": true`) — второго платежа нет (`payments.external_id = staff:<request_id>`). Другой способ оплаты → `422 bad_method`.

### Сегодня
* `GET /staff/today?day=` → `{ "date", "checkins": [ { "id", "time", "profile", "section", "method", "by" } ], "cash": { "total", "count", "by_method": { "cash", "kaspi_transfer", "kaspi_qr", "online" } } | null, "sales": [ { "id", "time", "amount", "method", "plan", "client", "by" } ] | null }` — касса и продажи только при `money`; тренер видит отметки своих секций.

### Группа на занятие
* `GET /staff/classes?day=` → `{ "date", "items": [ { "slot_id", "date", "start_time", "end_time", "section": { "id", "name", "color", "is_kids" }, "trainer", "room", "cancelled", "state": "live|upcoming|past|cancelled", "requires_booking" } ], "focus_slot_id" }` — тренер видит только занятия, которые ведёт (с учётом замены на дату); `focus_slot_id` — текущее, иначе ближайшее.
* `GET /staff/classes/{slot_id}?day=` → занятие + `"items": [ { "profile", "booked", "waitlist", "came", "attendance_id", "checked_at", "membership": { "name", "status", "visits_left", "ends_on" } | null } ], "came", "booked"` — записанные и все с действующим абонементом на секцию; пришедшие внизу. Чужая группа для тренера → `403`.
* `POST /staff/classes/{slot_id}/mark` — `{ "profile_ids": [..], "request_id" }` → `{ "results": [ { "profile_id", "ok", "code", "message", "membership" } ], "marked": 2 }`. Только сегодняшнее занятие; отменённое → `409 class_cancelled`.

---

## 12. Для справки: аналитика владельца в админке (s11, не мобильное API)

Раздел `/admin/analytics/{tab}` — HTML, только роль `owner` (остальным `403`). `tab`: `money`, `clients`, `attendance`, `trainers`, `funnel`, `control`, `calls`.
Общие параметры запроса: `period=today|week|month|custom` (по умолчанию `month` = последние 30 дней), для `custom` — `start`, `end` (`YYYY-MM-DD`, не больше 3 лет), `section_id`, `trainer_id` (тренер = секции, которые он ведёт).
Вкладочные: `clients` — `q`, `kind=adults|kids`, `state=active|none|away|new`, `away=N`, `sort=name|new|last|away|ltv|visits`, `page`; `control` — `staff_id`, `action`, `source=admin|staff_app`, `aq`, `page`; `calls` — `away=7|14|30`.

* `GET /admin/analytics/{tab}/export?table=<key>|all&…те же фильтры` → `.xlsx` (таблица целиком, без постраничности). Ключи таблиц: `money_sections`, `money_plans`, `money_methods`, `money_staff`, `money_days`, `clients`, `att_load`, `att_load_sections`, `att_months`, `trainers`, `funnel`, `referrers`, `audit`, `susp_offschedule`, `susp_manual`, `susp_sales`, `susp_double`, `calls_ending`, `calls_away`, `calls_trial`. Выгрузка пишется в журнал действий (`export`).
* `POST /admin/analytics/calls/mark` (сессия + `x-csrf-token`) — `{ "kind": "ending"|"away"|"trial", "ref_id": <profile_id | trial_id>, "undo": false }` → `{ "ok": true, "marked": true, "at": "11.10", "by": "Имя" }`. Для `trial` заявка переводится в `contacted`. Неизвестный `kind` → `422 bad_kind`.
* Доход ИИ-подписки = оплаченные платежи с `method` `apple_iap` / `google_iap` (их пишет s12 при проверке покупки и каждом продлении; возврат → `refunded`). Вкладка «Деньги» показывает доход ИИ, расход на провайдера (таблица `ai_costs` — `GET /admin/analytics/money/export?table=ai_costs`), маржу за вычетом комиссии стора, число подписчиков и стоимость пробных анализов.

## 13. Публичный сайт зала (s16, не мобильное API)
Отдаётся тем же бэкендом, без префикса API. Данные — из CMS (секции, тарифы, расписание на 7 дней с отменами, тренеры, новости
`kind=news`, ачивки, отзывы, контакты, реквизиты, акцент зала); пустой блок не выводится.
* `GET /` (ru), `GET /kk` (kk) — одна длинная страница (SSR Jinja + `static/site/site.js`). SEO: title/description
  (`site_description[_kk]` из админки или собранное из секций и адреса), canonical, hreflang, Open Graph (главное фото сайта или
  `og.jpg`), JSON-LD `SportsActivityLocation` (адрес, координаты, телефон, часы `openingHoursSpecification`, `sameAs`, тарифы
  `makesOffer` в KZT).
* `POST /trial` — форма «Пробное занятие» (`application/x-www-form-urlencoded`): `name`, `phone` (любой формат +7/8),
  `section_id` (необязательно; неактивная/чужая → без секции), `time` = `morning|day|evening|weekend|""` (в заявку пишется русская
  подпись), `consent=on` (обязательно), `lang`, `ts` (подписанное время отрисовки формы), `website` (ловушка, должно быть пустым).
  С заголовком `X-Requested-With: fetch` → `201 {"ok": true}` или `422/429 {"ok": false, "error": {"code": "err_name|err_phone|err_consent|err_rate", "message": "…"}}`;
  без заголовка (браузер без JS) → `303` на `/?trial=<код>#trial`. Спам (ловушка заполнена, форма отправлена быстрее 2 с, `ts`
  подделан) получает тот же `201 ok`, но заявка не создаётся. Лимиты (вне dev): 5 заявок с IP в час, 3 на номер в сутки.
  Заявка → `trial_requests` с `source="site"`, `preferred_time`, `lang`, `consent_at`; заявки из приложения — `source="app"`.
  Новая заявка вызывает подписчиков `services.trials.on_new_trial` (Telegram-бот s17).
* `GET /legal/{privacy|terms|offer|consent|parent-consent}?lang=ru|kk` — документы s15, теперь в оформлении сайта (адреса прежние).
* `GET /robots.txt`, `GET /sitemap.xml` (ru/kk + документы, с `xhtml:link hreflang`), `GET /favicon.ico`,
  `GET /apple-touch-icon.png` — из загруженного лого (растр), иначе временный знак «BF».
* Статика `/static/site/*` (кэш 7 дней, css/js с `?v=<хеш>`). Неизвестный адрес из браузера → HTML-страница 404 сайта; API — JSON как раньше.
* Админка: «Зал → Сайт» (`/admin/site`, owner/admin) — ссылки на сторы (`site_app_store_url`, `site_google_play_url`; пусто →
  ссылки обновления из «Настроек», иначе «скоро»), описание ru/kk, фото сайта (`site_hero`, `site_gallery_1..6` → настройка
  `site_photos`), отзывы (таблица `reviews`: автор, подпись, текст ru/kk, оценка 1–5, ссылка на оригинал, показ, порядок).

## 14. Новые функции для клиентов (s18)

### Промокоды
* `POST /promo/check` — `{ "code": "OCT10", "plan_id": 2 }` → итог для текущего клиента:
  ```json
  { "price": 20000, "amount": 18000, "discount": 2000, "applied": "promo",
    "promo": { "code": "OCT10", "kind": "percent", "value": 10, "price": 20000, "discount": 2000, "amount": 18000, "ends_on": "2026-10-31" } }
  ```
  `applied`: `promo` — сработал промокод; `referral` — реферальная скидка первой покупки выгоднее (не суммируются, берётся лучшая); `null` — без скидки.
  Код без учёта регистра и пробелов. Ошибки (`error.code`): `404 promo_not_found`, `409 promo_inactive | promo_not_started | promo_expired | promo_not_applicable | promo_exhausted | promo_used | promo_new_only`.
* `POST /payments` — новое поле `promo_code` (необязательно). Неверный код → та же ошибка promo_*, платёж не создаётся. В `Payment` добавлены `discount` (скидка в тенге), `promo` (bool), `gift` (bool — платёж за подарок).
* Staff: `POST /staff/promo/check` (`sell`) — `{ "code", "plan_id", "profile_id": null }` → объект `promo` выше (с `profile_id` проверяются и лимиты «на клиента» / «только новым»). `POST /staff/sales` — поле `promo_code`: сумму считает сервер, `amount` игнорируется. В чеке — `discount`, `promo`.

### Подарочные абонементы
* `POST /gifts` (201) — `{ "plan_id", "recipient_name", "recipient_phone": "+7…|8…", "message": "", "promo_code": null }` → `{ "gift": Gift, "payment": Payment, "redirect_url": null }`. Оплата — как обычная покупка (mock сразу; боевые провайдеры — вебхуком, до оплаты подарок не виден). Абонемент покупателю не создаётся.
* `Gift` (покупателю): `{ "code": "K7MP-2XQ9", "plan_name", "plan_id", "recipient_name", "recipient_phone", "message", "status": "active|redeemed|expired|cancelled", "expires_on": "2027-01-10", "created_at", "redeemed_at", "amount", "link": "https://<сайт>/gift/K7MP-2XQ9", "from_name": "" }`. Получателю — без `recipient_phone`, `amount`, `link`, с `from_name` (имя покупателя).
* `GET /gifts` → `{ "sent": [Gift], "received": [Gift] }` — `received`: неактивированные подарки на номер клиента. Получателю, если он уже в приложении, приходит уведомление `kind=gift` (`data.gift_code`).
* `GET /gifts/{code}` → Gift + `"plan": { "visits", "duration_days", "section_ids" }` — что внутри, до активации. `404 gift_not_found`.
* `POST /gifts/redeem` — `{ "code", "profile_id": null }` → `{ "gift", "membership": Membership }` (срок — с дня активации; можно на ребёнка). `409 gift_redeemed`, `409 gift_expired`, `404 gift_not_found`. Покупателю — уведомление «Подарок активирован».
* Публичная открытка (сайт, без авторизации): `GET /gift/{code}?lang=ru|kk` — тариф, от кого, поздравление, код и как активировать; без телефона и суммы, `X-Robots-Tag: noindex`.

### Главная: день рождения, оценка тренировки, подарки
`GET /home` дополнен:
```json
{ "birthday": { "profile_id": 7, "name": "Алихан", "is_child": true, "age": 8,
                "title": "Сегодня день рождения у Алихан! 🎉", "body": "Команда … поздравляет …" } | null,
  "rate_prompt": { "attendance_id": 210, "date": "2026-10-12", "checked_at": "…+05:00",
                   "section": { "id": 2, "name": "Бокс", "name_kk": "", "color": "#F5B301" },
                   "trainer": { "id": 1, "name": "Бауыржан Сериков", "photo_url": null } | null } | null,
  "gifts_received": 1 }
```
* `birthday` — сегодня день рождения выбранного профиля (на своём профиле — и детей). Только поздравление, без скидки. Тексты — шаблоны `birthday` / `birthday_child` из админки, на языке клиента. Пуш `kind=birthday` — утром (с 9:00 по Алматы), один раз в год.
* `rate_prompt` — последняя отметка старше `rating_delay_minutes` (60) и моложе суток, без оценки и не закрытая. Тренер — кто вёл занятие (с учётом замены).
* `POST /attendances/{id}/rating/dismiss` → `{ "ok": true }` — «Не сейчас»: больше об этом занятии не спрашиваем. Оценка (`POST /attendances/{id}/rating`) — как раньше, один раз за занятие (`409 already_rated`).

### Соревнования
* `GET /tournaments` → `{ "upcoming": [T], "past": [T] }` (прошедшие — за год). `T`:
  `{ "id", "name", "name_kk", "date", "date_end", "city", "discipline", "section_id", "link_url", "description", "description_kk", "apply_until", "can_apply", "going_count", "my_entries": [ { "profile_id", "status": "applied|going|declined", "weight_class" } ] }` — `my_entries` по всем профилям аккаунта.
* `GET /tournaments/{id}` → T + `"going": ["Ерлан А.", …]` (короткие имена; скрывшие себя из лидерборда не показываются) + `"results": [Result]`.
* `POST /tournaments/{id}/apply` (201) — `{ "profile_id": null, "weight_class": "", "note": "" }` — «Я участвую», заявка тренеру (и событие Telegram-бота). `409 apply_closed`.
* `DELETE /tournaments/{id}/apply?profile_id=` — отозвать, пока тренер не подтвердил (`409 entry_confirmed`).
* `GET /results` → `{ "items": [Result], "medal_table": [ { "fighter", "profile_id", "gold", "silver", "bronze", "me" } ] }`. (s19) Скрывшие себя из лидерборда и удалённые профили видны только самим себе; `profile_id` отдаётся только для своих профилей, у чужих `null`.
  `Result`: `{ "id", "tournament_id", "tournament", "tournament_kk", "date", "city", "fighter": "Ерлан А.", "profile_id", "place": 1|2|3|0, "category", "photo_url", "me" }` (`place=0` — участие).
* `GET /medals?profile_id=` → `{ "gold", "silver", "bronze", "tournaments", "items": [Result] }`. Медали — ещё и ачивки: `medal_gold`, `medal_silver`, `medal_bronze`, `first_tournament`.

### Семья
* `GET /family` → `{ "items": [ { "profile": Profile, "membership": Membership|null, "memberships_count", "streak", "next_class": ScheduleItem|null, "visits_month", "last_visit": { "date", "checked_at", "section" }|null, "checked_in_today": bool } ] }` — свой профиль первым, затем дети.
* Отметка ребёнка → родителю уведомление `kind=child_visit` (шаблон `child_visit`, `data.profile_id`, `data.attendance_id`).

### Админка (s18, не мобильное API)
«Клиентам → Соревнования» (`/admin/tournaments`, владелец/админ/тренер: турнир, кто едет, результаты с фото), «Подарочные абонементы» (`/admin/gifts`, владелец/админ: список, статусы, +30 дней, отмена), «Промокоды» (`/admin/promos`, владелец). «Аналитика → Деньги» — таблица `money_promos` (продаж по коду, выручка, скидка, новых клиентов) и итог подарков; «Аналитика → Тренеры» — `trainer_ratings` (все оценки с именами, только владелец). Журнал посещений: тренер видит только свой средний балл.

## Приложение: правила, которые важно знать клиенту

* **Кольцо абонемента**: `visits_total − visits_left` из `visits_total`; `null` → символ «∞».
* **Срок**: `ends_on` включительно. `starts_on/ends_on = null` у тарифа «с первого посещения» до первой отметки.
* **Одна отметка на секцию в день**; QR можно показывать повторно, повторный скан даст `already_checked_in`.
* **Деньги**: только целые тенге, формат на клиенте — «20 000 ₸» (неразрывный пробел).
* **Загрузки** лежат на сервере в `/uploads/...`; ссылки в ответах относительные — добавлять базовый хост.
