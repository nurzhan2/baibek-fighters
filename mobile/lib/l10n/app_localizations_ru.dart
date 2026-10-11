// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class SRu extends S {
  SRu([String locale = 'ru']) : super(locale);

  @override
  String get appName => 'Baibek Fighters';

  @override
  String get retry => 'Повторить';

  @override
  String get nameRequired => 'Укажите имя';

  @override
  String get cancel => 'Отмена';

  @override
  String get save => 'Сохранить';

  @override
  String get done => 'Готово';

  @override
  String get next => 'Далее';

  @override
  String get back => 'Назад';

  @override
  String get skip => 'Пропустить';

  @override
  String get delete => 'Удалить';

  @override
  String get close => 'Закрыть';

  @override
  String get ok => 'Хорошо';

  @override
  String get yes => 'Да';

  @override
  String get send => 'Отправить';

  @override
  String get add => 'Добавить';

  @override
  String get all => 'Все';

  @override
  String get today => 'Сегодня';

  @override
  String get tomorrow => 'Завтра';

  @override
  String get errorGeneric => 'Что-то пошло не так. Попробуйте ещё раз.';

  @override
  String get errorNetwork => 'Нет соединения с сервером';

  @override
  String get errOtpInvalid => 'Неверный код';

  @override
  String get errPhoneInvalid => 'Проверьте номер телефона';

  @override
  String get errOtpTooOften => 'Код можно запросить раз в минуту';

  @override
  String get errNoMembership => 'Нужен действующий абонемент на эту секцию';

  @override
  String get errAlreadyBooked => 'Вы уже записаны на это занятие';

  @override
  String get errClassCancelled => 'Это занятие отменено';

  @override
  String get errClassStarted => 'Занятие уже началось';

  @override
  String get errTooLate => 'Отменить запись уже нельзя — слишком поздно';

  @override
  String get errReferralInvalid => 'Этот код не подходит';

  @override
  String get errAlreadyRated => 'Вы уже оценили эту тренировку';

  @override
  String get errProviderUnavailable => 'Этот способ оплаты пока недоступен';

  @override
  String get errMembershipInactive => 'Абонемент сейчас неактивен';

  @override
  String get errAlreadyCheckedIn => 'Сегодня вы уже отмечены';

  @override
  String get navHome => 'Главная';

  @override
  String get navSchedule => 'Занятия';

  @override
  String get navAi => 'ИИ';

  @override
  String get navQr => 'QR';

  @override
  String get navProgress => 'Прогресс';

  @override
  String get navProfile => 'Профиль';

  @override
  String get loginTitle => 'Вход в зал';

  @override
  String get loginSub => 'Введите номер телефона — отправим код подтверждения';

  @override
  String get phoneLabel => 'Номер телефона';

  @override
  String get getCode => 'Получить код';

  @override
  String get codeTitle => 'Введите код';

  @override
  String codeSentTo(String phone) {
    return 'Код отправлен на $phone';
  }

  @override
  String get verify => 'Подтвердить';

  @override
  String resendIn(String sec) {
    return 'Отправить снова через $sec с';
  }

  @override
  String get resend => 'Отправить код снова';

  @override
  String get changeNumber => 'Изменить номер';

  @override
  String get referralOptional => 'Код друга (если есть)';

  @override
  String get demoLoginHint => 'Демо-режим: любой номер, код 0000';

  @override
  String get loginAgreement =>
      'Продолжая, вы соглашаетесь с условиями использования';

  @override
  String get onbWelcomeTitle => 'Добро пожаловать в зал!';

  @override
  String get onbWelcomeSub =>
      'Расскажите немного о себе — подберём тренировки и тарифы. Это займёт минуту.';

  @override
  String get onbNameTitle => 'Как вас зовут?';

  @override
  String get onbNameHint => 'Имя и фамилия';

  @override
  String get onbPhoto => 'Добавить фото';

  @override
  String get onbBirthTitle => 'Когда вы родились?';

  @override
  String get onbGender => 'Пол';

  @override
  String get genderM => 'Мужской';

  @override
  String get genderF => 'Женский';

  @override
  String get onbBodyTitle => 'Рост и вес';

  @override
  String get height => 'Рост, см';

  @override
  String get weight => 'Вес, кг';

  @override
  String get onbExpTitle => 'Ваш опыт';

  @override
  String get expNewbie => 'Новичок';

  @override
  String get exp1_3 => '1–3 года';

  @override
  String get exp3plus => 'Более 3 лет';

  @override
  String get expPro => 'Выступаю на турнирах';

  @override
  String get onbGoalTitle => 'Ваша цель';

  @override
  String get goalLose => 'Похудеть';

  @override
  String get goalFit => 'Набрать форму';

  @override
  String get goalLearn => 'Научиться драться';

  @override
  String get goalCompete => 'Соревнования';

  @override
  String get onbSectionsTitle => 'Что интересно?';

  @override
  String get onbSectionsSub => 'Выберите одну или несколько секций';

  @override
  String get onbFinishTitle => 'Всё готово!';

  @override
  String get onbFinishSub =>
      'Профиль создан. Покажите QR на входе — и вперёд на тренировку.';

  @override
  String get letsGo => 'Поехали!';

  @override
  String stepOf(String a, String b) {
    return 'Шаг $a из $b';
  }

  @override
  String get pickDate => 'Выбрать дату';

  @override
  String get notSet => 'Не указано';

  @override
  String hello(String name) {
    return 'Привет, $name!';
  }

  @override
  String get helloNoName => 'Привет!';

  @override
  String get membershipCard => 'Абонемент';

  @override
  String visitsOfTotal(String total) {
    return 'из $total';
  }

  @override
  String visitsLeftN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Осталось $n визитов',
      many: 'Осталось $n визитов',
      few: 'Осталось $n визита',
      one: 'Остался $n визит',
    );
    return '$_temp0';
  }

  @override
  String get unlimited => 'Безлимит';

  @override
  String validUntil(String date) {
    return 'до $date';
  }

  @override
  String daysLeftN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'осталось $n дней',
      many: 'осталось $n дней',
      few: 'осталось $n дня',
      one: 'остался $n день',
    );
    return '$_temp0';
  }

  @override
  String get statusActive => 'Активен';

  @override
  String get statusExpired => 'Истёк';

  @override
  String get statusExhausted => 'Посещения закончились';

  @override
  String get statusClosed => 'Закрыт';

  @override
  String get noMembership => 'Нет абонемента';

  @override
  String get noMembershipSub => 'Выберите тариф и приходите на тренировку';

  @override
  String get buyMembership => 'Купить абонемент';

  @override
  String get renew => 'Продлить';

  @override
  String get myQr => 'Мой QR';

  @override
  String get streak => 'Стрик';

  @override
  String get streakCaption => 'тренировок подряд';

  @override
  String streakBest(String n) {
    return 'Рекорд: $n';
  }

  @override
  String weekStreak(String n) {
    return 'Недель подряд: $n';
  }

  @override
  String get thisWeek => 'Эта неделя';

  @override
  String get nextClass => 'Ближайшая тренировка';

  @override
  String get noNextClass => 'Ближайших занятий пока нет';

  @override
  String inHoursMin(String h, String m) {
    return 'через $h ч $m мин';
  }

  @override
  String inMin(String m) {
    return 'через $m мин';
  }

  @override
  String get startingNow => 'уже начинается';

  @override
  String get news => 'Новости зала';

  @override
  String get roundTimer => 'Таймер раундов';

  @override
  String get roundTimerSub => 'Бокс, ММА, табата — работает без интернета';

  @override
  String get notifications => 'Уведомления';

  @override
  String get totalVisits => 'Всего тренировок';

  @override
  String get seeAchievements => 'Смотреть ачивки';

  @override
  String get switchProfile => 'Профиль';

  @override
  String get childBadge => 'Ребёнок';

  @override
  String get qrTitle => 'Мой QR-код';

  @override
  String get qrSub => 'Покажите код администратору на входе';

  @override
  String qrExpiresIn(String sec) {
    return 'Обновится через $sec с';
  }

  @override
  String get qrUnavailable => 'Не удалось получить QR';

  @override
  String get qrDemoHint => 'Демо: удерживайте QR — имитация скана';

  @override
  String get qrLive => 'Код обновляется — скриншот не сработает';

  @override
  String get checkedIn => 'Засчитано!';

  @override
  String get checkedInSub => 'Хорошей тренировки, боец';

  @override
  String ringLeft(String n) {
    return 'Осталось в абонементе: $n';
  }

  @override
  String streakNow(String n) {
    return 'Стрик: $n';
  }

  @override
  String get scheduleTitle => 'Расписание';

  @override
  String get allSections => 'Все секции';

  @override
  String get allTrainers => 'Все тренеры';

  @override
  String get filters => 'Фильтры';

  @override
  String get noClasses => 'В этот день занятий нет';

  @override
  String spotsFree(String free, String total) {
    return 'Свободно $free из $total';
  }

  @override
  String get spotsFull => 'Мест нет';

  @override
  String get openAccess => 'Без записи';

  @override
  String get book => 'Записаться';

  @override
  String get joinWaitlist => 'В лист ожидания';

  @override
  String get cancelBooking => 'Отменить запись';

  @override
  String get youBooked => 'Вы записаны';

  @override
  String get onWaitlist => 'В листе ожидания';

  @override
  String get bookedOk => 'Вы записаны на занятие';

  @override
  String get waitlistOk =>
      'Мест нет — вы в листе ожидания. Сообщим, когда освободится место';

  @override
  String get bookingCancelled => 'Запись отменена';

  @override
  String get classCancelled => 'Занятие отменено';

  @override
  String get trainerLabel => 'Тренер';

  @override
  String get roomLabel => 'Зал';

  @override
  String cancelNote(String hours) {
    return 'Отмена записи — не позднее чем за $hours ч до начала';
  }

  @override
  String get bookingNotRequired => 'Запись не нужна — просто приходите';

  @override
  String get myBookings => 'Мои записи';

  @override
  String get noBookings => 'Записей пока нет';

  @override
  String get prevWeek => 'Предыдущая неделя';

  @override
  String get nextWeek => 'Следующая неделя';

  @override
  String get plansTitle => 'Тарифы';

  @override
  String visitsN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n занятий',
      many: '$n занятий',
      few: '$n занятия',
      one: '$n занятие',
    );
    return '$_temp0';
  }

  @override
  String daysN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n дней',
      many: '$n дней',
      few: '$n дня',
      one: '$n день',
    );
    return '$_temp0';
  }

  @override
  String durationValid(String days) {
    return 'Срок: $days';
  }

  @override
  String get buyNow => 'Купить';

  @override
  String get comboBadge => 'Комбо';

  @override
  String get unlimitedBadge => 'Безлимит';

  @override
  String get checkoutTitle => 'Оплата';

  @override
  String get forProfile => 'Для кого';

  @override
  String discountApplied(String percent) {
    return 'Скидка друга −$percent%';
  }

  @override
  String get payTotal => 'К оплате';

  @override
  String payWith(String amount) {
    return 'Оплатить $amount';
  }

  @override
  String get payMethodDemo => 'Kaspi Pay (демо-имитация)';

  @override
  String get payMethodMock => 'Онлайн-оплата';

  @override
  String get payCashHint =>
      'Наличными или переводом можно оплатить у администратора';

  @override
  String get paying => 'Проводим оплату…';

  @override
  String get paySuccess => 'Оплата прошла!';

  @override
  String get paySuccessSub => 'Абонемент уже активен — можно на тренировку';

  @override
  String get myMemberships => 'Мои абонементы';

  @override
  String get noMemberships => 'Абонементов пока нет';

  @override
  String get startsOn => 'Начало';

  @override
  String get endsOn => 'Окончание';

  @override
  String get afterFirstVisit => 'после первого посещения';

  @override
  String get historyTitle => 'История';

  @override
  String get tabVisits => 'Посещения';

  @override
  String get tabPayments => 'Оплаты';

  @override
  String get noVisits => 'Посещений пока нет';

  @override
  String get noPayments => 'Оплат пока нет';

  @override
  String get paymentPaid => 'Оплачено';

  @override
  String get paymentPending => 'Ожидает оплаты';

  @override
  String get paymentFailed => 'Не прошла';

  @override
  String get methodCash => 'Наличные';

  @override
  String get methodTransfer => 'Перевод';

  @override
  String get methodKaspi => 'Kaspi';

  @override
  String get methodOnline => 'Онлайн';

  @override
  String visitsTotalN(String n) {
    return 'Всего: $n';
  }

  @override
  String get rateClass => 'Оцените тренировку';

  @override
  String get rateSub => 'Тренер увидит вашу оценку';

  @override
  String get commentHint => 'Комментарий (необязательно)';

  @override
  String get rateThanks => 'Спасибо за оценку!';

  @override
  String get rateLater => 'Позже';

  @override
  String get notifTitle => 'Уведомления';

  @override
  String get markAllRead => 'Прочитать все';

  @override
  String get noNotifs => 'Уведомлений пока нет';

  @override
  String get noNotifsSub =>
      'Здесь появятся напоминания о тренировках и новости зала';

  @override
  String get achTitle => 'Достижения';

  @override
  String get tabAchievements => 'Ачивки';

  @override
  String get tabLeaderboard => 'Рейтинг';

  @override
  String earnedOfTotal(String a, String b) {
    return 'Получено $a из $b';
  }

  @override
  String get achLocked => 'Ещё не получено';

  @override
  String achEarnedOn(String date) {
    return 'Получено $date';
  }

  @override
  String get leaderboardTitle => 'Лидерборд';

  @override
  String leaderboardMonth(String month) {
    return 'Посещаемость за $month';
  }

  @override
  String yourPlace(String rank) {
    return 'Ваше место: $rank';
  }

  @override
  String get hideFromBoard => 'Скрыть меня из рейтинга';

  @override
  String get hiddenNote => 'Вы скрыты из рейтинга — другие вас не видят';

  @override
  String visitsShort(String n) {
    return '$n посещ.';
  }

  @override
  String get youLabel => 'Вы';

  @override
  String get newAchievement => 'Новая ачивка!';

  @override
  String get progressTitle => 'Прогресс';

  @override
  String get weightTitle => 'Вес';

  @override
  String get currentWeight => 'Сейчас';

  @override
  String get weightChange => 'Изменение';

  @override
  String get addWeight => 'Записать вес';

  @override
  String get weightKgLabel => 'Вес, кг';

  @override
  String get measurements => 'Замеры, см';

  @override
  String get chest => 'Грудь';

  @override
  String get waist => 'Талия';

  @override
  String get hips => 'Бёдра';

  @override
  String get noteLabel => 'Заметка';

  @override
  String get savedOk => 'Сохранено';

  @override
  String get chartEmpty => 'Запишите вес — здесь появится график';

  @override
  String get goalTitle => 'Цель к турниру';

  @override
  String get targetWeight => 'Целевой вес, кг';

  @override
  String get targetDate => 'К какой дате';

  @override
  String get weightClass => 'Весовая категория';

  @override
  String get setGoal => 'Поставить цель';

  @override
  String get editGoal => 'Изменить цель';

  @override
  String get goalDisclaimer =>
      'Безопасный темп — до 1 кг в неделю. План сгонки веса обсуждайте с тренером.';

  @override
  String goalLeft(String kg) {
    return 'До цели: $kg кг';
  }

  @override
  String get goalReached => 'Цель достигнута!';

  @override
  String goalDaysLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'осталось $n дней',
      many: 'осталось $n дней',
      few: 'осталось $n дня',
      one: 'остался $n день',
    );
    return '$_temp0';
  }

  @override
  String get noGoal =>
      'Поставьте целевой вес и дату турнира — мы нарисуем путь';

  @override
  String get photosTitle => 'Фото до / после';

  @override
  String get photoPrivate => 'Видны только вам и хранятся на этом устройстве';

  @override
  String get photoBefore => 'До';

  @override
  String get photoAfter => 'После';

  @override
  String get addPhoto => 'Добавить фото';

  @override
  String get fromCamera => 'Снять на камеру';

  @override
  String get fromGallery => 'Выбрать из галереи';

  @override
  String get noPhotos => 'Фото пока нет';

  @override
  String get deletePhotoQ => 'Удалить фото?';

  @override
  String get bodyMeasurements => 'Последние замеры';

  @override
  String get timerTitle => 'Таймер раундов';

  @override
  String get presetBox => 'Бокс 3×3';

  @override
  String get presetMma => 'ММА 3×5';

  @override
  String get presetSparring => 'Спарринг 6×3';

  @override
  String get presetTabata => 'Табата';

  @override
  String get presetCustom => 'Свой';

  @override
  String get timerPrepare => 'Подготовка';

  @override
  String get timerWork => 'Раунд';

  @override
  String get timerRest => 'Отдых';

  @override
  String get timerRounds => 'Раундов';

  @override
  String roundOfTotal(String n, String total) {
    return 'Раунд $n из $total';
  }

  @override
  String get timerStart => 'Старт';

  @override
  String get timerPause => 'Пауза';

  @override
  String get timerResume => 'Продолжить';

  @override
  String get timerReset => 'Сброс';

  @override
  String get timerReady => 'Приготовьтесь';

  @override
  String get timerFinished => 'Тренировка окончена!';

  @override
  String timerTotal(String time) {
    return 'Всего $time';
  }

  @override
  String get timerSound => 'Звук гонга';

  @override
  String get timerVibration => 'Вибрация';

  @override
  String get timerKeepScreen => 'Экран не гаснет во время таймера';

  @override
  String get secShort => 'с';

  @override
  String get minShort => 'мин';

  @override
  String get trainersTitle => 'Тренеры';

  @override
  String get regaliaLabel => 'Регалии';

  @override
  String get trainerSections => 'Ведёт секции';

  @override
  String get trialTitle => 'Пробное занятие';

  @override
  String get trialSub =>
      'Оставьте заявку — администратор свяжется с вами и подберёт время';

  @override
  String get trialName => 'Имя';

  @override
  String get trialSection => 'Секция';

  @override
  String get trialComment => 'Комментарий';

  @override
  String get trialSent => 'Заявка отправлена!';

  @override
  String get trialSentSub => 'Администратор скоро свяжется с вами';

  @override
  String get referralTitle => 'Приведи друга';

  @override
  String referralSub(String percent, String bonus) {
    return 'Другу — скидка $percent% на первый абонемент, вам — +$bonus посещения после его покупки';
  }

  @override
  String get yourCode => 'Ваш код';

  @override
  String get copyCode => 'Скопировать код';

  @override
  String get codeCopied => 'Код скопирован';

  @override
  String get invitedN => 'Приглашено';

  @override
  String get rewardedN => 'Купили абонемент';

  @override
  String get bonusEarned => 'Бонусных посещений';

  @override
  String get haveFriendCode => 'Есть код друга?';

  @override
  String get applyCode => 'Применить';

  @override
  String codeApplied(String percent) {
    return 'Код применён: скидка $percent% на первую покупку';
  }

  @override
  String get codeAlreadyApplied => 'Код друга уже применён';

  @override
  String shareText(String code) {
    return 'Приходи тренироваться в Baibek Fighters! Мой код: $code';
  }

  @override
  String get profileTitle => 'Профиль';

  @override
  String get editProfile => 'Редактировать';

  @override
  String get personalData => 'Мои данные';

  @override
  String get childrenTitle => 'Дети';

  @override
  String get addChild => 'Добавить ребёнка';

  @override
  String get childName => 'Имя ребёнка';

  @override
  String get birthDate => 'Дата рождения';

  @override
  String get deleteChildQ => 'Удалить профиль ребёнка?';

  @override
  String get deleteChildSub =>
      'История посещений и абонементы ребёнка будут потеряны.';

  @override
  String get languageLabel => 'Язык';

  @override
  String get langRu => 'Русский';

  @override
  String get langKk => 'Қазақша';

  @override
  String get pushNotifications => 'Пуш-уведомления';

  @override
  String get aboutGym => 'О зале';

  @override
  String get contactsLabel => 'Контакты';

  @override
  String get logout => 'Выйти';

  @override
  String get logoutQ => 'Выйти из аккаунта?';

  @override
  String get deleteAccount => 'Удалить аккаунт';

  @override
  String get deleteAccountQ => 'Удалить аккаунт навсегда?';

  @override
  String get deleteAccountBody =>
      'Все ваши данные, абонементы и история будут удалены без возможности восстановления.';

  @override
  String appVersion(String v) {
    return 'Версия $v';
  }

  @override
  String get demoMode => 'Демо-режим';

  @override
  String get menuMore => 'Ещё';

  @override
  String get sectionsLabel => 'Секции';

  @override
  String get goalLabel => 'Цель';

  @override
  String get experienceLabel => 'Опыт';

  @override
  String get changePhoto => 'Сменить фото';

  @override
  String get profileSaved => 'Профиль сохранён';

  @override
  String get pushUnavailable => 'Пуши подключаются вместе с Firebase';

  @override
  String get moreSection => 'Ещё';

  @override
  String get kgShort => 'кг';

  @override
  String get assistantTitle => 'Помощник';

  @override
  String get aiCalToday => 'Калории сегодня';

  @override
  String aiKcalOf(String eaten, String norm) {
    return '$eaten из $norm ккал';
  }

  @override
  String get aiKcalUnit => 'ккал';

  @override
  String aiLeft(String n) {
    return 'Осталось $n ккал';
  }

  @override
  String aiOver(String n) {
    return 'Больше нормы на $n ккал';
  }

  @override
  String get aiSnap => 'Сфотографировать еду';

  @override
  String get aiTabDiary => 'Дневник';

  @override
  String get aiTabPlans => 'Планы';

  @override
  String get aiTabChat => 'Чат';

  @override
  String aiRequestsLeft(String n) {
    return 'Запросов сегодня: $n';
  }

  @override
  String get aiDisclaimerDefault =>
      'Советы ИИ носят справочный характер и не заменяют врача или тренера.';

  @override
  String get aiProtein => 'Белки';

  @override
  String get aiFat => 'Жиры';

  @override
  String get aiCarbs => 'Углеводы';

  @override
  String get aiProteinShort => 'Б';

  @override
  String get aiFatShort => 'Ж';

  @override
  String get aiCarbsShort => 'У';

  @override
  String get mealBreakfast => 'Завтрак';

  @override
  String get mealLunch => 'Обед';

  @override
  String get mealDinner => 'Ужин';

  @override
  String get mealSnack => 'Перекус';

  @override
  String get aiNoFood => 'Пока ничего не добавлено';

  @override
  String get aiAddManual => 'Добавить вручную';

  @override
  String get aiProfileIncomplete =>
      'Чтобы посчитать норму калорий, заполните пол, рост, вес и дату рождения';

  @override
  String get aiFillProfile => 'Заполнить профиль';

  @override
  String get aiNormInfo =>
      'Норма рассчитана по формуле Миффлина — Сан Жеора с учётом ваших тренировок и цели.';

  @override
  String get aiCapTitle => 'Что на тарелке?';

  @override
  String get aiCapSub => 'Снимите блюдо сверху при хорошем свете — так точнее';

  @override
  String get aiCamera => 'Камера';

  @override
  String get aiGallery => 'Галерея';

  @override
  String get aiDemoSample => 'Попробовать на примере';

  @override
  String get aiAnalyzing => 'ИИ смотрит на тарелку…';

  @override
  String get aiResultTitle => 'Проверьте результат';

  @override
  String get aiCheckHint =>
      'ИИ может ошибаться — поправьте граммы и название, если нужно.';

  @override
  String get aiGrams => 'Граммы';

  @override
  String aiConfidence(String p) {
    return 'Уверенность $p%';
  }

  @override
  String get aiLowConfidence => 'Не уверен — проверьте';

  @override
  String get aiNothingFound =>
      'Еду на фото распознать не удалось. Снимите ближе или добавьте вручную.';

  @override
  String get aiSaveDiary => 'Сохранить в дневник';

  @override
  String get aiSaved => 'Добавлено в дневник';

  @override
  String get aiTotal => 'Итого';

  @override
  String get aiManualTitle => 'Новая запись';

  @override
  String get aiEditEntry => 'Изменить запись';

  @override
  String get aiFoodName => 'Название';

  @override
  String get aiFoodKcal => 'Калории, ккал';

  @override
  String get aiWorkoutPlan => 'План тренировок';

  @override
  String get aiNutritionPlan => 'План питания';

  @override
  String get aiWorkoutIntro =>
      'ИИ составит неделю только из тренажёров вашего зала: занятия секций останутся на своих местах, в свободные дни добавим силовые тренировки и отдых.';

  @override
  String get aiNutritionIntro =>
      'Меню под вашу норму калорий с привычными продуктами: плов, гречка, творог, айран.';

  @override
  String get aiPerWeek => 'Тренировок в неделю';

  @override
  String get aiGenerate => 'Составить план';

  @override
  String get aiRegenerate => 'Составить заново';

  @override
  String get aiGenerating => 'Составляем план… это может занять полминуты';

  @override
  String get aiOneDay => 'На день';

  @override
  String get aiWeek => 'На неделю';

  @override
  String get aiPrefs => 'Пожелания (необязательно)';

  @override
  String get aiPrefsHint => 'Например: без молочного';

  @override
  String get aiPlanGym => 'Зал';

  @override
  String get aiPlanHome => 'Самостоятельно';

  @override
  String get aiPlanRest => 'Отдых';

  @override
  String aiDayN(String n) {
    return 'День $n';
  }

  @override
  String aiPlanFrom(String date) {
    return 'Составлен $date';
  }

  @override
  String get aiTips => 'Советы';

  @override
  String get aiChatHint => 'Спросите тренера…';

  @override
  String get aiChatEmpty => 'Спросите про питание, восстановление или технику';

  @override
  String get aiSuggest1 => 'Что съесть перед тренировкой?';

  @override
  String get aiSuggest2 => 'Как восстановиться после спарринга?';

  @override
  String get aiSuggest3 => 'Как быстро сбросить 5 кг за неделю?';

  @override
  String get aiTyping => 'Тренер печатает…';

  @override
  String get aiClearChat => 'Очистить чат';

  @override
  String get aiClearConfirm => 'Удалить всю переписку?';

  @override
  String get aiLimitReached => 'Лимит ИИ-запросов на сегодня исчерпан';

  @override
  String get errAiDisabled => 'ИИ-помощник сейчас недоступен';

  @override
  String get errAiLimit =>
      'Дневной лимит ИИ-запросов исчерпан. Попробуйте завтра.';

  @override
  String get errAiProvider => 'ИИ сейчас не отвечает, попробуйте чуть позже';

  @override
  String get errProfileIncomplete =>
      'Для плана питания укажите пол, рост, вес и дату рождения в профиле';

  @override
  String get errBadImage => 'Нужна фотография (JPEG, PNG или WebP) до 5 МБ';

  @override
  String get gramsShort => 'г';

  @override
  String get aiDisclaimerShort => 'ИИ не заменяет врача и тренера';

  @override
  String get qrSimulate => 'Симулировать скан';

  @override
  String get leaderboardEmpty => 'Пока никого в рейтинге';

  @override
  String get leaderboardEmptySub =>
      'Отметьтесь на тренировке — и вы появитесь в рейтинге месяца';

  @override
  String get profileFill => 'Заполнить';

  @override
  String get planForKids => 'Для детей';

  @override
  String get planForAdults => 'Для взрослых';

  @override
  String get scheduleChanged => 'Изменено';

  @override
  String get newsBannerTag => 'Анонс';

  @override
  String get newsMore => 'Подробнее';

  @override
  String get aboutContacts => 'Контакты';

  @override
  String get aboutOpenMap => 'Открыть на карте';

  @override
  String get aboutHours => 'Часы работы';

  @override
  String get aboutDayOff => 'выходной';

  @override
  String get aboutToday => 'сегодня';

  @override
  String get aboutDocs => 'Документы';

  @override
  String get aboutRules => 'Правила зала';

  @override
  String get aboutOffer => 'Публичная оферта';

  @override
  String get aboutPrivacy => 'Политика конфиденциальности';

  @override
  String get aboutLegal => 'Реквизиты';

  @override
  String get aboutEmpty => 'Зал ещё не заполнил этот раздел';

  @override
  String get legalBin => 'БИН/ИИН';

  @override
  String get legalBank => 'Банк';

  @override
  String get legalAddress => 'Юр. адрес';

  @override
  String sectionAges(String from, String to) {
    return '$from–$to лет';
  }

  @override
  String sectionAgesFrom(String from) {
    return 'с $from лет';
  }

  @override
  String get stAppName => 'Baibek Staff';

  @override
  String get stLoginTitle => 'Вход для сотрудников';

  @override
  String get stLoginSub => 'Администраторы и тренеры зала';

  @override
  String get stLoginField => 'Телефон или логин';

  @override
  String get stPasswordField => 'Пароль';

  @override
  String get stLoginButton => 'Войти';

  @override
  String get stLoginHint => 'Доступ выдаёт владелец зала в админке';

  @override
  String get stBadCredentials => 'Неверный телефон/логин или пароль';

  @override
  String get stTooMany => 'Слишком много попыток — подождите 15 минут';

  @override
  String get stForbidden => 'Недостаточно прав';

  @override
  String get stNavToday => 'Сегодня';

  @override
  String get stNavGroups => 'Группы';

  @override
  String get stNavClients => 'Клиенты';

  @override
  String get stNavMore => 'Профиль';

  @override
  String get stNavScan => 'Сканер';

  @override
  String stHello(String name) {
    return 'Привет, $name';
  }

  @override
  String get stCheckinsToday => 'Отметок сегодня';

  @override
  String get stCashToday => 'Касса за день';

  @override
  String stSalesN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n продажи',
      many: '$n продаж',
      few: '$n продажи',
      one: '$n продажа',
    );
    return '$_temp0';
  }

  @override
  String get stByMethod => 'По способам оплаты';

  @override
  String get stMethodCash => 'Наличные';

  @override
  String get stMethodKaspiTransfer => 'Kaspi перевод';

  @override
  String get stMethodKaspiQr => 'Kaspi QR';

  @override
  String get stMethodOnline => 'Онлайн в приложении';

  @override
  String get stCheckinsList => 'Отметки';

  @override
  String get stNoCheckins => 'Сегодня ещё никого не отмечали';

  @override
  String get stNoCheckinsSub => 'Откройте сканер — отметки появятся здесь';

  @override
  String get stSalesList => 'Продажи';

  @override
  String get stManual => 'вручную';

  @override
  String stByStaff(String name) {
    return 'отметил(а) $name';
  }

  @override
  String get stQuickSell => 'Продать абонемент';

  @override
  String get stQuickManual => 'Отметить вручную';

  @override
  String get stQuickSellShort => 'Продать';

  @override
  String get stQuickManualShort => 'Вручную';

  @override
  String get stScanTitle => 'Наведите камеру на QR клиента';

  @override
  String get stScanHint =>
      'Сканер работает постоянно — следующий клиент сразу после результата';

  @override
  String get stScanOk => 'Отмечен';

  @override
  String get stScanDenied => 'Не пропускать';

  @override
  String get stScanChecking => 'Проверяем…';

  @override
  String get stScanNetwork => 'Нет связи с сервером';

  @override
  String get stScanNetworkSub =>
      'Отметка не прошла. Проверьте интернет и повторите — двойного списания не будет';

  @override
  String get stScanAgain => 'Сканировать дальше';

  @override
  String get stTorch => 'Фонарик';

  @override
  String get stCameraDenied => 'Нет доступа к камере';

  @override
  String get stCameraDeniedSub =>
      'Разрешите камеру в настройках телефона или отметьте клиента вручную';

  @override
  String get stCameraUnavailable => 'Камера недоступна на этом устройстве';

  @override
  String get stDemoScanOk => 'Демо: пропуск';

  @override
  String get stDemoScanFail => 'Демо: отказ';

  @override
  String get stVisitsLeft => 'Осталось';

  @override
  String get stUnlimited => 'Безлимит';

  @override
  String get stStreak => 'Стрик';

  @override
  String stUntil(String date) {
    return 'до $date';
  }

  @override
  String stNewAchievement(String title) {
    return 'Новая ачивка: $title';
  }

  @override
  String get stChooseSection => 'Выберите секцию';

  @override
  String get stNowLabel => 'идёт сейчас';

  @override
  String get stReasonQrInvalid => 'QR недействителен';

  @override
  String get stReasonQrExpired => 'QR просрочен — пусть клиент обновит QR';

  @override
  String get stReasonQrUsed =>
      'QR уже использован — повторный или чужой скриншот';

  @override
  String get stReasonNotFound => 'Клиент не найден';

  @override
  String get stReasonNoMembership => 'Нет абонемента на эту секцию';

  @override
  String get stReasonExpired => 'Абонемент истёк';

  @override
  String get stReasonNoVisits => '0 посещений — абонемент закончился';

  @override
  String get stReasonAlready => 'Уже отмечен сегодня';

  @override
  String get stReasonOtherSection =>
      'Клиент другой группы — отметит администратор';

  @override
  String get stSearchHint => 'Имя или телефон';

  @override
  String get stSearchEmpty => 'Найдите клиента по имени или телефону';

  @override
  String get stSearchNothing => 'Никого не нашли';

  @override
  String get stNewClient => 'Новый клиент';

  @override
  String get stNewClientSub =>
      'Клиент войдёт в приложение позже по этому номеру';

  @override
  String get stClientName => 'Имя и фамилия';

  @override
  String get stClientPhone => 'Телефон';

  @override
  String get stCreate => 'Создать';

  @override
  String get stNoMembership => 'Нет абонемента';

  @override
  String get stCall => 'Позвонить';

  @override
  String get stWhatsApp => 'WhatsApp';

  @override
  String get stMemberships => 'Абонементы';

  @override
  String get stVisits => 'История посещений';

  @override
  String get stPayments => 'Платежи';

  @override
  String get stChildren => 'Дети';

  @override
  String get stParent => 'Родитель';

  @override
  String get stAddChild => 'Добавить ребёнка';

  @override
  String get stChildName => 'Имя ребёнка';

  @override
  String get stNotes => 'Заметки сотрудников';

  @override
  String get stNoteHint => 'Например: травма плеча, хочет в ММА';

  @override
  String get stNoteAdd => 'Добавить заметку';

  @override
  String get stEmptyList => 'Пока пусто';

  @override
  String get stTotalVisits => 'Всего тренировок';

  @override
  String stCheckinConfirm(String name) {
    return 'Отметить $name?';
  }

  @override
  String get stCheckinConfirmSub =>
      'Спишется одно посещение. В журнале будет видно, кто отметил';

  @override
  String get stCheckinDo => 'Отметить';

  @override
  String get stSellTitle => 'Продажа абонемента';

  @override
  String get stSellClient => 'Клиент';

  @override
  String get stSellChooseClient => 'Выбрать клиента';

  @override
  String get stSellPlan => 'Тариф';

  @override
  String get stSellMethod => 'Способ оплаты';

  @override
  String get stSellAmount => 'Сумма, ₸';

  @override
  String get stSellComment => 'Комментарий к чеку';

  @override
  String get stSellCommentHint => 'Необязательно: «скидка за друга»';

  @override
  String stSellDo(String amount) {
    return 'Принять оплату $amount';
  }

  @override
  String get stSellConfirm => 'Оплата получена?';

  @override
  String stSellConfirmSub(String plan, String amount, String method) {
    return '$plan · $amount · $method';
  }

  @override
  String get stReceiptDone => 'Абонемент оформлен';

  @override
  String get stReceiptPush => 'Клиенту отправлено уведомление';

  @override
  String stReceiptNo(String n) {
    return 'Чек № $n';
  }

  @override
  String get stReceiptStaff => 'Принял(а)';

  @override
  String stVisitsN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n посещения',
      many: '$n посещений',
      few: '$n посещения',
      one: '$n посещение',
    );
    return '$_temp0';
  }

  @override
  String stDaysN(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n дня',
      many: '$n дней',
      few: '$n дня',
      one: '$n день',
    );
    return '$_temp0';
  }

  @override
  String get stNoClasses => 'Сегодня занятий нет';

  @override
  String get stNoClassesTrainer => 'Сегодня у вас нет групп';

  @override
  String get stClassLive => 'СЕЙЧАС';

  @override
  String get stClassCancelled => 'Отменено';

  @override
  String stCameN(String came, String total) {
    return 'пришли $came из $total';
  }

  @override
  String get stBooked => 'записан';

  @override
  String get stWaitlist => 'лист ожидания';

  @override
  String stCame(String time) {
    return 'пришёл в $time';
  }

  @override
  String get stRosterCame => 'Пришли';

  @override
  String get stRosterExpected => 'Ждём';

  @override
  String stMarkSelected(String n) {
    return 'Отметить выбранных ($n)';
  }

  @override
  String stMarkedN(String n) {
    return 'Отмечено: $n';
  }

  @override
  String get stMarkOnlyToday => 'Отмечать можно только сегодняшнее занятие';

  @override
  String get stRosterEmpty => 'В группе пока никого';

  @override
  String get stRole => 'Роль';

  @override
  String get stLanguage => 'Язык';

  @override
  String get stLogout => 'Выйти';

  @override
  String get stLogoutConfirm => 'Выйти из аккаунта сотрудника?';

  @override
  String get stRightsTrainer =>
      'Тренер: свои группы, отметки, карточки учеников. Касса и продажи — у администратора';

  @override
  String get stRightsAdmin =>
      'Сканер, продажи, клиенты, касса за день, все группы';

  @override
  String get stDemoBadge => 'Демо-режим: данные не настоящие';

  @override
  String get stSoundOn => 'Звук сканера';

  @override
  String get stDemoLoginHint =>
      'Демо: admin — администратор, trainer — тренер; пароль любой';

  @override
  String get stGroupsToday => 'Групп сегодня';

  @override
  String stNextClass(String time) {
    return 'ближайшая в $time';
  }

  @override
  String get stSaleNo => 'Без продаж';

  @override
  String get stTotal => 'Итого';

  @override
  String get stOpenCard => 'Карточка клиента';

  @override
  String get aiPayTitle => 'ИИ-помощник';

  @override
  String get aiPaySub => 'Подписка открывает все возможности ИИ';

  @override
  String get aiBenefitPhoto => 'Калории по фото';

  @override
  String get aiBenefitPhotoSub =>
      'Сфотографируйте блюдо — ИИ посчитает ккал и БЖУ';

  @override
  String get aiBenefitWorkout => 'План тренировок';

  @override
  String get aiBenefitWorkoutSub =>
      'Только из тренажёров вашего зала, под цель и опыт';

  @override
  String get aiBenefitNutrition => 'План питания';

  @override
  String get aiBenefitNutritionSub => 'Меню под вашу норму калорий';

  @override
  String get aiBenefitChat => 'ИИ-тренер в чате';

  @override
  String get aiBenefitChatSub => 'Ответы о питании, технике и восстановлении';

  @override
  String get aiPayMonthly => 'Месяц';

  @override
  String get aiPayYearly => 'Год';

  @override
  String get aiPayPerMonth => 'в месяц';

  @override
  String get aiPayPerYear => 'в год';

  @override
  String get aiPeriodMonth => 'месяц';

  @override
  String get aiPeriodYear => 'год';

  @override
  String aiSaveBadge(String n) {
    return 'Выгода $n %';
  }

  @override
  String get aiPayCta => 'Оформить подписку';

  @override
  String get aiPayRestore => 'Восстановить покупки';

  @override
  String get aiPayTerms => 'Условия';

  @override
  String get aiPayPrivacy => 'Политика конфиденциальности';

  @override
  String aiPayDisclosure(String price, String period) {
    return 'Подписка на ИИ: $price / $period. Оплата списывается с вашего аккаунта App Store или Google Play при подтверждении покупки. Подписка продлевается автоматически на тот же срок и по той же цене, если не отключить автопродление минимум за 24 часа до конца периода. Управлять подпиской и отменить её можно в настройках аккаунта в магазине приложений.';
  }

  @override
  String aiPayFreeLeft(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Бесплатно: осталось $n анализов фото еды',
      many: 'Бесплатно: осталось $n анализов фото еды',
      few: 'Бесплатно: осталось $n анализа фото еды',
      one: 'Бесплатно: остался $n анализ фото еды',
    );
    return '$_temp0';
  }

  @override
  String get aiPayFreeOver => 'Пробные анализы фото закончились';

  @override
  String get aiPayActive => 'Подписка активна';

  @override
  String get aiPayStoreUnavailable =>
      'Магазин приложений недоступен. Проверьте соединение и попробуйте позже';

  @override
  String get aiPaySuccess => 'Подписка оформлена. Приятных тренировок!';

  @override
  String get aiPayRestored => 'Покупки восстановлены';

  @override
  String get aiPayNothing => 'Активных покупок для восстановления не нашлось';

  @override
  String get aiPayCanceled => 'Покупка отменена';

  @override
  String get aiPayPending =>
      'Оплата ожидает подтверждения. Подписка включится, как только магазин её подтвердит';

  @override
  String get aiPayFailed => 'Не удалось завершить покупку. Попробуйте ещё раз';

  @override
  String get aiPayServerError =>
      'Оплата прошла, но сервер пока не подтвердил подписку. Нажмите «Восстановить покупки» или зайдите позже';

  @override
  String get aiLockedTitle => 'Подписка ИИ';

  @override
  String get aiLockedSub => 'Фото еды, планы тренировок и питания, чат-тренер';

  @override
  String aiSubLineRenews(String date) {
    return 'ИИ-подписка до $date · продлевается';
  }

  @override
  String aiSubLineCanceled(String date) {
    return 'ИИ-подписка до $date · отменена';
  }

  @override
  String get aiSubManage => 'Управление подпиской';

  @override
  String aiFreeChip(String n) {
    return 'Фото бесплатно: $n';
  }

  @override
  String get aiSnapLockedHint =>
      'Пробные анализы закончились — оформите подписку, чтобы продолжить';

  @override
  String get aiPlansLocked => 'Планы тренировок и питания доступны по подписке';

  @override
  String get aiChatLocked => 'Чат с ИИ-тренером доступен по подписке';

  @override
  String get aiUnlock => 'Подключить ИИ';

  @override
  String get errAiSubscriptionRequired => 'Для этого нужна подписка на ИИ';

  @override
  String get errAiPlanLimit =>
      'На этой неделе вы уже создали максимум планов. Попробуйте позже';

  @override
  String get errNoEquipment =>
      'В зале пока нет списка тренажёров — план составить нельзя. Обратитесь к тренеру';

  @override
  String get errIapInvalid => 'Магазин не подтвердил покупку';

  @override
  String get errIapTaken => 'Эта покупка уже привязана к другому аккаунту';

  @override
  String get errIapStore => 'Магазин временно недоступен, повторите позже';

  @override
  String get errIapNotConfigured => 'Оплата подписки пока не настроена';

  @override
  String get aiLimitations => 'Ограничения и травмы';

  @override
  String get aiLimitationsHint => 'Например: болит колено';

  @override
  String get aiWorkoutNotes => 'Пожелания (необязательно)';

  @override
  String get aiWorkoutNotesHint => 'Например: больше упора на спину';

  @override
  String aiEquipmentCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'План строится из $n тренажёров зала',
      many: 'План строится из $n тренажёров зала',
      few: 'План строится из $n тренажёров зала',
      one: 'План строится из $n тренажёра зала',
    );
    return '$_temp0';
  }

  @override
  String aiWeekN(String n) {
    return 'Неделя $n';
  }

  @override
  String aiDonePercent(String n) {
    return 'Выполнено $n %';
  }

  @override
  String aiDoneOf(String done, String total) {
    return '$done из $total';
  }

  @override
  String get aiTrainerEdited => 'Скорректировано тренером';

  @override
  String get aiPlanWorkout => 'Самостоятельно';

  @override
  String get aiBodyweight => 'Свой вес';

  @override
  String aiRestSec(String n) {
    return 'отдых $n с';
  }

  @override
  String get aiSwapBusy => 'Тренажёр занят? Заменить';

  @override
  String get aiSwapTitle => 'Замена тренажёра';

  @override
  String get aiSwapHint =>
      'Аналоги на ту же группу мышц из вашего зала. Замена действует только в этом сеансе';

  @override
  String get aiSwapRestore => 'Вернуть исходный';

  @override
  String get aiSwapped => 'заменено';

  @override
  String get aiNextWeek => 'Следующая неделя';

  @override
  String get aiNextWeekHint =>
      'Вы выполнили план — составим следующую неделю с прогрессией';

  @override
  String get aiNewPlan => 'Новый план';

  @override
  String get aiMarkDone => 'Отметить выполненным';

  @override
  String get aiWorkoutDisclaimer =>
      'Подбирайте вес так, чтобы сохранять технику. При боли прекратите упражнение; при травмах и заболеваниях сначала проконсультируйтесь с врачом.';

  @override
  String get aiPlanSettings => 'Параметры плана';

  @override
  String get netOffline => 'Нет интернета — показываем сохранённые данные';

  @override
  String get netServerDown => 'Сервер зала недоступен — пробуем снова';

  @override
  String get netRestored => 'Связь восстановлена';

  @override
  String get s14RefreshFailed =>
      'Не удалось обновить — показываем прежние данные';

  @override
  String get s14NoPlans => 'Тарифов пока нет';

  @override
  String get s14NoPlansSub => 'Зал скоро их добавит — загляни позже';

  @override
  String get s14NoPlansSection => 'В этой секции пока нет тарифов';

  @override
  String get s14NoTrainers => 'Тренеров пока нет';

  @override
  String get s14NoTrainersSub => 'Зал скоро расскажет о своих тренерах';

  @override
  String get s14NoChildren => 'Детей пока нет';

  @override
  String get s14NoChildrenSub =>
      'Добавь ребёнка, чтобы записывать его на занятия и покупать ему абонементы';

  @override
  String get s14NoAchievements => 'Ачивок пока нет';

  @override
  String get s14NoAchievementsSub => 'Зал скоро добавит награды за тренировки';

  @override
  String get s14SectionsFailed => 'Секции не загрузились';

  @override
  String get s14NoSalePlans =>
      'Нет тарифов для продажи — добавьте их в админке';

  @override
  String get s14MembershipNotFound => 'Абонемент не найден';

  @override
  String get s14PlanNotFound => 'Тариф не найден или больше не продаётся';

  @override
  String get s14Share => 'Поделиться';

  @override
  String get s14ChangePhoto => 'Сменить фото';

  @override
  String get s14PrevDay => 'Предыдущий день';

  @override
  String get s14NextDay => 'Следующий день';

  @override
  String get s14RateVisit => 'Оценить тренировку';

  @override
  String s14StarsN(String n) {
    return 'Оценка $n из 5';
  }

  @override
  String get s14ProfileMenu => 'Профиль и выбор профиля';

  @override
  String s14NotificationsN(String n) {
    return 'Уведомления, непрочитанных: $n';
  }

  @override
  String get s14ReplacePhoto => 'Заменить фото';

  @override
  String get s14RemoveFood => 'Убрать блюдо';

  @override
  String get s14Selected => 'Выбран';

  @override
  String get consentPre => 'Я принимаю ';

  @override
  String get consentTerms => 'Пользовательское соглашение';

  @override
  String get consentAnd => ' и ';

  @override
  String get consentPrivacy => 'Политику конфиденциальности';

  @override
  String get consentMid => ' и даю ';

  @override
  String get consentData => 'согласие на обработку персональных данных';

  @override
  String get consentPost => '.';

  @override
  String get errConsentRequired =>
      'Подтвердите согласие с документами, чтобы войти';

  @override
  String get consentUpdTitle => 'Обновились документы';

  @override
  String get consentUpdBody =>
      'Мы обновили Пользовательское соглашение и Политику конфиденциальности. Чтобы продолжить пользоваться приложением, подтвердите согласие.';

  @override
  String get consentUpdPost => '.';

  @override
  String get consentAccept => 'Принять';

  @override
  String get parentConsentPre =>
      'Я — родитель или законный представитель ребёнка и даю ';

  @override
  String get parentConsentLink =>
      'согласие на обработку его персональных данных';

  @override
  String get parentConsentPost => '.';

  @override
  String get errParentConsentRequired =>
      'Нужно согласие родителя или законного представителя';

  @override
  String get profileDocs => 'Документы и данные';

  @override
  String get legalPrivacy => 'Политика конфиденциальности';

  @override
  String get legalTerms => 'Пользовательское соглашение';

  @override
  String get legalOffer => 'Оферта';

  @override
  String get exportData => 'Скачать мои данные';

  @override
  String get exportDemoNA => 'В демо-режиме недоступно';

  @override
  String get updateTitle => 'Обновите приложение';

  @override
  String get updateBody =>
      'Эта версия больше не поддерживается. Установите свежую версию из магазина, чтобы продолжить.';

  @override
  String get updateButton => 'Обновить';

  @override
  String get s18RateTitle => 'Как прошла тренировка?';

  @override
  String get s18RateAnon => 'Анонимно: тренер видит только средний балл';

  @override
  String get s18RateLater => 'Не сейчас';

  @override
  String get s18RateClose => 'Скрыть оценку';

  @override
  String get s18BirthdayTag => 'День рождения';

  @override
  String get s18GiftWaitingTitle => 'Вам подарили абонемент!';

  @override
  String get s18GiftWaitingSub => 'Нажмите, чтобы активировать';

  @override
  String get s18WhoseProfile => 'Чей кабинет показать';

  @override
  String get s18Me => 'Вы';

  @override
  String get s18Competitions => 'Соревнования';

  @override
  String get s18CompetitionsSub => 'Турниры и результаты зала';

  @override
  String get s18Family => 'Семья';

  @override
  String get s18FamilySub => 'Абонементы, посещения и QR детей';

  @override
  String get s18GiftPlan => 'Подарить абонемент';

  @override
  String get s18GiftPlanSub => 'Код и открытка для друга';

  @override
  String get s18PromoHave => 'Есть промокод?';

  @override
  String get s18PromoHint => 'Промокод';

  @override
  String get s18PromoApply => 'Применить';

  @override
  String s18PromoApplied(String code) {
    return 'Промокод $code';
  }

  @override
  String get s18PromoReferralBetter =>
      'Реферальная скидка выгоднее — применили её';

  @override
  String get s18PromoRemove => 'Убрать промокод';

  @override
  String get s18Discount => 'Скидка';

  @override
  String get s18GiftThis => 'В подарок';

  @override
  String get s18GiftTitle => 'Абонемент в подарок';

  @override
  String get s18GiftRecipientName => 'Имя получателя';

  @override
  String get s18GiftRecipientPhone => 'Телефон получателя';

  @override
  String get s18GiftMessage => 'Поздравление';

  @override
  String get s18GiftMessageHint => 'С днём рождения! Ждём тебя на тренировке';

  @override
  String get s18GiftHow =>
      'После оплаты вы получите код и ссылку. Получатель активирует абонемент в своём приложении — срок начнётся со дня активации.';

  @override
  String get s18ErrRecipient => 'Укажите имя и телефон получателя';

  @override
  String get s18GiftReadyTitle => 'Подарок готов!';

  @override
  String s18GiftReadySub(String name) {
    return 'Для: $name — отправьте код или ссылку';
  }

  @override
  String get s18GiftCode => 'Код подарка';

  @override
  String s18GiftActivateUntil(String date) {
    return 'Активировать до $date';
  }

  @override
  String get s18Copy => 'Скопировать';

  @override
  String get s18Copied => 'Скопировано';

  @override
  String get s18SendWhatsapp => 'Отправить в WhatsApp';

  @override
  String s18GiftShareText(String plan, String code, String link) {
    return 'Вам подарок — абонемент «$plan»! Код: $code. Активируйте в приложении зала: $link';
  }

  @override
  String get s18GiftsTitle => 'Подарки';

  @override
  String get s18GiftsSent => 'Я подарил';

  @override
  String get s18GiftsReceived => 'Мне подарили';

  @override
  String get s18GiftsEmpty => 'Подарков пока нет';

  @override
  String get s18GiftsEmptySub =>
      'Откройте тариф и нажмите «В подарок» — другу придёт код';

  @override
  String s18GiftTo(String name) {
    return 'Для: $name';
  }

  @override
  String get s18GiftStActive => 'Ждёт активации';

  @override
  String get s18GiftStRedeemed => 'Активирован';

  @override
  String get s18GiftStExpired => 'Срок истёк';

  @override
  String get s18GiftStCancelled => 'Отменён';

  @override
  String get s18RedeemGift => 'Активировать подарок';

  @override
  String get s18RedeemHint => 'Код с открытки, например K7MP-2XQ9';

  @override
  String get s18RedeemCheck => 'Проверить код';

  @override
  String s18RedeemFrom(String name) {
    return 'От: $name';
  }

  @override
  String get s18RedeemFor => 'Кому активировать';

  @override
  String get s18RedeemDo => 'Активировать';

  @override
  String get s18RedeemDone => 'Абонемент активирован!';

  @override
  String get s18RedeemDoneSub => 'Срок начался сегодня. Хороших тренировок!';

  @override
  String get s18MyGifts => 'Мои подарки';

  @override
  String get s18CompTournaments => 'Турниры';

  @override
  String get s18CompResults => 'Результаты';

  @override
  String get s18CompEmpty => 'Ближайших турниров пока нет';

  @override
  String get s18CompEmptySub => 'Тренер добавит турнир — он появится здесь';

  @override
  String s18GoingN(String n) {
    return 'От зала едут: $n';
  }

  @override
  String get s18ApplyBtn => 'Я участвую';

  @override
  String get s18Applied => 'Заявка у тренера';

  @override
  String get s18Going => 'Участие подтверждено';

  @override
  String get s18Declined => 'В этот раз без участия';

  @override
  String get s18Withdraw => 'Отозвать заявку';

  @override
  String s18ApplyUntil(String date) {
    return 'Заявки до $date';
  }

  @override
  String get s18ApplyClosed => 'Заявки закрыты';

  @override
  String get s18Regulations => 'Положение турнира';

  @override
  String get s18WeightClass => 'Вес / категория (необязательно)';

  @override
  String get s18ApplySent => 'Заявка отправлена тренеру';

  @override
  String get s18WhoApplies => 'Кто участвует';

  @override
  String get s18GoingList => 'Едут от зала';

  @override
  String get s18Past => 'Прошедшие';

  @override
  String get s18ResultsEmpty => 'Результатов пока нет';

  @override
  String get s18ResultsEmptySub =>
      'После турнира тренер внесёт результаты бойцов зала — медали появятся и в ачивках';

  @override
  String get s18MedalTable => 'Медальный зачёт';

  @override
  String get s18LatestResults => 'Последние результаты';

  @override
  String get s18Place1 => '1 место';

  @override
  String get s18Place2 => '2 место';

  @override
  String get s18Place3 => '3 место';

  @override
  String get s18Participation => 'Участие';

  @override
  String get s18MyMedals => 'Мои медали';

  @override
  String s18MedalsSummary(String g, String s, String b) {
    return 'Золото $g · серебро $s · бронза $b';
  }

  @override
  String get s18FamilyTitle => 'Семья';

  @override
  String get s18CheckedToday => 'Сегодня на тренировке';

  @override
  String s18LastVisit(String date) {
    return 'Последнее посещение: $date';
  }

  @override
  String get s18NoVisits => 'Посещений ещё не было';

  @override
  String s18VisitsMonth(String n) {
    return 'В этом месяце: $n';
  }

  @override
  String get s18BuyFor => 'Абонемент';

  @override
  String get s18Visits => 'Посещения';

  @override
  String get s18FamilyNoKids =>
      'Добавьте ребёнка — у него будет свой QR, абонемент и уведомления о посещениях';

  @override
  String get errPromoNotFound => 'Такого промокода нет';

  @override
  String get errPromoExpired => 'Срок действия промокода закончился';

  @override
  String get errPromoNotStarted => 'Промокод ещё не начал действовать';

  @override
  String get errPromoInactive => 'Промокод больше не действует';

  @override
  String get errPromoNotApplicable => 'Промокод не действует на этот тариф';

  @override
  String get errPromoExhausted =>
      'Промокод уже использовали максимальное число раз';

  @override
  String get errPromoUsed => 'Вы уже использовали этот промокод';

  @override
  String get errPromoNewOnly => 'Промокод только для новых клиентов';

  @override
  String get errGiftNotFound => 'Подарок с таким кодом не найден';

  @override
  String get errGiftRedeemed => 'Этот подарок уже активирован';

  @override
  String get errGiftExpired =>
      'Срок активации подарка истёк — обратитесь в зал';

  @override
  String get errApplyClosed => 'Заявки на этот турнир уже не принимаются';

  @override
  String get errEntryConfirmed =>
      'Тренер уже подтвердил участие — отказаться можно через тренера';

  @override
  String get errTournamentNotFound => 'Турнир не найден или уже скрыт';

  @override
  String get errGiftPlanMissing => 'Тариф подарка удалён — обратитесь в зал';

  @override
  String get errTooManyChildren => 'Можно добавить не больше 10 детей';

  @override
  String get s19PayMethod => 'Способ оплаты';

  @override
  String get s19WeightHint => '70 кг';

  @override
  String get s19WelcomeBack => 'С возвращением';
}
