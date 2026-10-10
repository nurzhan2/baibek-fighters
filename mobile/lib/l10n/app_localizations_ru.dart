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
  String get errFreezeLimit => 'Лимит заморозок по этому абонементу исчерпан';

  @override
  String get errFreezePending => 'Запрос на заморозку уже отправлен';

  @override
  String get errFreezeDays => 'Недопустимое число дней заморозки';

  @override
  String get errFreezePast => 'Дата начала не может быть в прошлом';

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
  String get statusFrozen => 'Заморожен';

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
  String streakFreezes(String n) {
    return 'Заморозок стрика: $n';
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
  String get beltLabel => 'Пояс';

  @override
  String get roundTimer => 'Таймер раундов';

  @override
  String get roundTimerSub => 'Бокс, ММА, табата — работает без интернета';

  @override
  String get notifications => 'Уведомления';

  @override
  String get totalVisits => 'Всего тренировок';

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
  String get qrSimulate => 'Симулировать скан';

  @override
  String get leaderboardEmpty => 'Пока никого в рейтинге';

  @override
  String get leaderboardEmptySub =>
      'Отметьтесь на тренировке — и вы появитесь в рейтинге месяца';

  @override
  String get profileFill => 'Заполнить';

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
  String newBelt(String name) {
    return 'Новый пояс: $name!';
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
  String freezeUpTo(String n, String days) {
    return 'Заморозка: $n раз до $days дн.';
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
  String get freezeAction => 'Заморозить';

  @override
  String get freezeTitle => 'Заморозка абонемента';

  @override
  String get freezeSub =>
      'Срок абонемента сдвинется на время заморозки. Администратор подтвердит запрос.';

  @override
  String freezeDaysLabel(String max) {
    return 'На сколько дней (до $max)';
  }

  @override
  String get freezeFrom => 'С какого дня';

  @override
  String get freezeReason => 'Причина (необязательно)';

  @override
  String get freezeSendBtn => 'Отправить запрос';

  @override
  String get freezeSent => 'Запрос отправлен — ждите подтверждения';

  @override
  String get freezePendingNote => 'Запрос на заморозку на рассмотрении';

  @override
  String get freezeRevoke => 'Отозвать запрос';

  @override
  String get freezeRevoked => 'Запрос отозван';

  @override
  String freezesUsedOf(String used, String limit) {
    return 'Заморозок использовано: $used из $limit';
  }

  @override
  String frozenUntilDate(String date) {
    return 'Заморожен до $date';
  }

  @override
  String get freezeStatusPending => 'На рассмотрении';

  @override
  String get freezeStatusApproved => 'Подтверждена';

  @override
  String get freezeStatusRejected => 'Отклонена';

  @override
  String get freezeStatusEnded => 'Завершена';

  @override
  String get freezeHistory => 'Заморозки';

  @override
  String get freezeNotAvailable => 'Заморозка недоступна для этого абонемента';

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
  String get tabBelts => 'Пояса';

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
  String get currentBelt => 'Ваш пояс';

  @override
  String beltToNext(String name, String n) {
    return 'До пояса «$name»: ещё $n';
  }

  @override
  String get beltTop => 'Высший пояс — вы легенда!';

  @override
  String beltVisitsFrom(String n) {
    return 'от $n тренировок';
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
      'ИИ составит неделю с учётом вашего расписания в зале: занятия секций останутся на своих местах, в свободные дни добавим ОФП и отдых.';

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
  String get aiPlanHome => 'Дома';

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
}
