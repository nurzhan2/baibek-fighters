// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Kazakh (`kk`).
class SKk extends S {
  SKk([String locale = 'kk']) : super(locale);

  @override
  String get appName => 'Baibek Fighters';

  @override
  String get retry => 'Қайталау';

  @override
  String get nameRequired => 'Атыңызды жазыңыз';

  @override
  String get cancel => 'Бас тарту';

  @override
  String get save => 'Сақтау';

  @override
  String get done => 'Дайын';

  @override
  String get next => 'Келесі';

  @override
  String get back => 'Артқа';

  @override
  String get skip => 'Өткізіп жіберу';

  @override
  String get delete => 'Жою';

  @override
  String get close => 'Жабу';

  @override
  String get ok => 'Жақсы';

  @override
  String get yes => 'Иә';

  @override
  String get send => 'Жіберу';

  @override
  String get add => 'Қосу';

  @override
  String get all => 'Барлығы';

  @override
  String get today => 'Бүгін';

  @override
  String get tomorrow => 'Ертең';

  @override
  String get errorGeneric => 'Бірдеңе дұрыс болмады. Қайталап көріңіз.';

  @override
  String get errorNetwork => 'Серверге қосылу жоқ';

  @override
  String get errOtpInvalid => 'Код дұрыс емес';

  @override
  String get errPhoneInvalid => 'Телефон нөмірін тексеріңіз';

  @override
  String get errOtpTooOften => 'Кодты минутына бір рет сұрауға болады';

  @override
  String get errNoMembership => 'Бұл секцияға жарамды абонемент қажет';

  @override
  String get errAlreadyBooked => 'Сіз бұл сабаққа жазылғансыз';

  @override
  String get errClassCancelled => 'Бұл сабақ жойылды';

  @override
  String get errClassStarted => 'Сабақ басталып кетті';

  @override
  String get errTooLate => 'Жазылуды болдырмау мерзімі өтті';

  @override
  String get errReferralInvalid => 'Бұл код жарамсыз';

  @override
  String get errAlreadyRated => 'Сіз бұл жаттығуды бағалағансыз';

  @override
  String get errProviderUnavailable => 'Бұл төлем әдісі әзірге қолжетімсіз';

  @override
  String get errMembershipInactive => 'Абонемент қазір белсенді емес';

  @override
  String get errAlreadyCheckedIn => 'Бүгін сіз белгіленгенсіз';

  @override
  String get navHome => 'Басты';

  @override
  String get navSchedule => 'Сабақтар';

  @override
  String get navAi => 'ЖИ';

  @override
  String get navQr => 'QR';

  @override
  String get navProgress => 'Прогресс';

  @override
  String get navProfile => 'Профиль';

  @override
  String get loginTitle => 'Залға кіру';

  @override
  String get loginSub =>
      'Телефон нөміріңізді енгізіңіз — растау кодын жібереміз';

  @override
  String get phoneLabel => 'Телефон нөмірі';

  @override
  String get getCode => 'Код алу';

  @override
  String get codeTitle => 'Кодты енгізіңіз';

  @override
  String codeSentTo(String phone) {
    return 'Код $phone нөміріне жіберілді';
  }

  @override
  String get verify => 'Растау';

  @override
  String resendIn(String sec) {
    return '$sec с кейін қайта жіберу';
  }

  @override
  String get resend => 'Кодты қайта жіберу';

  @override
  String get changeNumber => 'Нөмірді өзгерту';

  @override
  String get referralOptional => 'Дос коды (бар болса)';

  @override
  String get demoLoginHint => 'Демо-режим: кез келген нөмір, код 0000';

  @override
  String get loginAgreement =>
      'Жалғастыру арқылы қолдану шарттарымен келісесіз';

  @override
  String get onbWelcomeTitle => 'Залға қош келдіңіз!';

  @override
  String get onbWelcomeSub =>
      'Өзіңіз туралы аздап айтыңыз — жаттығулар мен тарифтерді таңдаймыз. Бір минут алады.';

  @override
  String get onbNameTitle => 'Атыңыз кім?';

  @override
  String get onbNameHint => 'Аты-жөніңіз';

  @override
  String get onbPhoto => 'Фото қосу';

  @override
  String get onbBirthTitle => 'Қашан туылдыңыз?';

  @override
  String get onbGender => 'Жынысы';

  @override
  String get genderM => 'Ер';

  @override
  String get genderF => 'Әйел';

  @override
  String get onbBodyTitle => 'Бой және салмақ';

  @override
  String get height => 'Бойы, см';

  @override
  String get weight => 'Салмағы, кг';

  @override
  String get onbExpTitle => 'Тәжірибеңіз';

  @override
  String get expNewbie => 'Жаңадан бастаушы';

  @override
  String get exp1_3 => '1–3 жыл';

  @override
  String get exp3plus => '3 жылдан астам';

  @override
  String get expPro => 'Турнирлерде өнер көрсетемін';

  @override
  String get onbGoalTitle => 'Мақсатыңыз';

  @override
  String get goalLose => 'Салмақ тастау';

  @override
  String get goalFit => 'Формаға келу';

  @override
  String get goalLearn => 'Төбелесуді үйрену';

  @override
  String get goalCompete => 'Жарыстар';

  @override
  String get onbSectionsTitle => 'Не қызықты?';

  @override
  String get onbSectionsSub => 'Бір немесе бірнеше секция таңдаңыз';

  @override
  String get onbFinishTitle => 'Бәрі дайын!';

  @override
  String get onbFinishSub =>
      'Профиль жасалды. Кіреберісте QR көрсетіңіз — жаттығуға!';

  @override
  String get letsGo => 'Кеттік!';

  @override
  String stepOf(String a, String b) {
    return '$a-қадам, барлығы $b';
  }

  @override
  String get pickDate => 'Күнді таңдау';

  @override
  String get notSet => 'Көрсетілмеген';

  @override
  String hello(String name) {
    return 'Сәлем, $name!';
  }

  @override
  String get helloNoName => 'Сәлем!';

  @override
  String get membershipCard => 'Абонемент';

  @override
  String visitsOfTotal(String total) {
    return '$total-тен';
  }

  @override
  String visitsLeftN(int n) {
    return '$n келу қалды';
  }

  @override
  String get unlimited => 'Шектеусіз';

  @override
  String validUntil(String date) {
    return '$date дейін';
  }

  @override
  String daysLeftN(int n) {
    return '$n күн қалды';
  }

  @override
  String get statusActive => 'Белсенді';

  @override
  String get statusExpired => 'Мерзімі өтті';

  @override
  String get statusExhausted => 'Келулер бітті';

  @override
  String get statusClosed => 'Жабық';

  @override
  String get noMembership => 'Абонемент жоқ';

  @override
  String get noMembershipSub => 'Тарифті таңдап, жаттығуға келіңіз';

  @override
  String get buyMembership => 'Абонемент сатып алу';

  @override
  String get renew => 'Ұзарту';

  @override
  String get myQr => 'Менің QR';

  @override
  String get streak => 'Стрик';

  @override
  String get streakCaption => 'жаттығу қатарынан';

  @override
  String streakBest(String n) {
    return 'Рекорд: $n';
  }

  @override
  String weekStreak(String n) {
    return 'Қатарынан апта: $n';
  }

  @override
  String get thisWeek => 'Осы апта';

  @override
  String get nextClass => 'Жақын жаттығу';

  @override
  String get noNextClass => 'Жақын сабақтар әзірге жоқ';

  @override
  String inHoursMin(String h, String m) {
    return '$h сағ $m мин кейін';
  }

  @override
  String inMin(String m) {
    return '$m мин кейін';
  }

  @override
  String get startingNow => 'қазір басталады';

  @override
  String get news => 'Зал жаңалықтары';

  @override
  String get roundTimer => 'Раунд таймері';

  @override
  String get roundTimerSub => 'Бокс, ММА, табата — интернетсіз жұмыс істейді';

  @override
  String get notifications => 'Хабарландырулар';

  @override
  String get totalVisits => 'Барлық жаттығу';

  @override
  String get seeAchievements => 'Жетістіктерді көру';

  @override
  String get switchProfile => 'Профиль';

  @override
  String get childBadge => 'Бала';

  @override
  String get qrTitle => 'Менің QR-кодым';

  @override
  String get qrSub => 'Кодты кіреберісте әкімшіге көрсетіңіз';

  @override
  String qrExpiresIn(String sec) {
    return '$sec с кейін жаңарады';
  }

  @override
  String get qrUnavailable => 'QR алу мүмкін болмады';

  @override
  String get qrDemoHint =>
      'Демо: QR-ды басып тұрыңыз — сканерлеуді имитациялау';

  @override
  String get qrLive => 'Код жаңарып тұрады — скриншот жұмыс істемейді';

  @override
  String get checkedIn => 'Есептелді!';

  @override
  String get checkedInSub => 'Сәтті жаттығу, жауынгер';

  @override
  String ringLeft(String n) {
    return 'Абонементте қалды: $n';
  }

  @override
  String streakNow(String n) {
    return 'Стрик: $n';
  }

  @override
  String get scheduleTitle => 'Кесте';

  @override
  String get allSections => 'Барлық секциялар';

  @override
  String get allTrainers => 'Барлық жаттықтырушылар';

  @override
  String get filters => 'Сүзгілер';

  @override
  String get noClasses => 'Бұл күні сабақ жоқ';

  @override
  String spotsFree(String free, String total) {
    return 'Бос орын $free / $total';
  }

  @override
  String get spotsFull => 'Орын жоқ';

  @override
  String get openAccess => 'Жазылусыз';

  @override
  String get book => 'Жазылу';

  @override
  String get joinWaitlist => 'Күту тізіміне';

  @override
  String get cancelBooking => 'Жазылуды болдырмау';

  @override
  String get youBooked => 'Сіз жазылдыңыз';

  @override
  String get onWaitlist => 'Күту тізімінде';

  @override
  String get bookedOk => 'Сіз сабаққа жазылдыңыз';

  @override
  String get waitlistOk =>
      'Орын жоқ — күту тізіміндесіз. Орын босағанда хабарлаймыз';

  @override
  String get bookingCancelled => 'Жазылу болдырылмады';

  @override
  String get classCancelled => 'Сабақ жойылды';

  @override
  String get trainerLabel => 'Жаттықтырушы';

  @override
  String get roomLabel => 'Зал';

  @override
  String cancelNote(String hours) {
    return 'Жазылуды сабақ басталғанға $hours сағат қалғанға дейін болдырмауға болады';
  }

  @override
  String get bookingNotRequired => 'Жазылу қажет емес — келе беріңіз';

  @override
  String get myBookings => 'Менің жазылуларым';

  @override
  String get noBookings => 'Жазылулар әзірге жоқ';

  @override
  String get prevWeek => 'Алдыңғы апта';

  @override
  String get nextWeek => 'Келесі апта';

  @override
  String get plansTitle => 'Тарифтер';

  @override
  String visitsN(int n) {
    return '$n жаттығу';
  }

  @override
  String daysN(int n) {
    return '$n күн';
  }

  @override
  String durationValid(String days) {
    return 'Мерзімі: $days';
  }

  @override
  String get buyNow => 'Сатып алу';

  @override
  String get comboBadge => 'Комбо';

  @override
  String get unlimitedBadge => 'Шектеусіз';

  @override
  String get checkoutTitle => 'Төлем';

  @override
  String get forProfile => 'Кім үшін';

  @override
  String discountApplied(String percent) {
    return 'Дос жеңілдігі −$percent%';
  }

  @override
  String get payTotal => 'Төлеуге';

  @override
  String payWith(String amount) {
    return '$amount төлеу';
  }

  @override
  String get payMethodDemo => 'Kaspi Pay (демо-үлгі)';

  @override
  String get payMethodMock => 'Онлайн-төлем';

  @override
  String get payCashHint =>
      'Қолма-қол немесе аударыммен әкімшіде төлеуге болады';

  @override
  String get paying => 'Төлем жүргізілуде…';

  @override
  String get paySuccess => 'Төлем сәтті өтті!';

  @override
  String get paySuccessSub => 'Абонемент белсенді — жаттығуға болады';

  @override
  String get myMemberships => 'Менің абонементтерім';

  @override
  String get noMemberships => 'Абонементтер әзірге жоқ';

  @override
  String get startsOn => 'Басталуы';

  @override
  String get endsOn => 'Аяқталуы';

  @override
  String get afterFirstVisit => 'бірінші келгеннен кейін';

  @override
  String get historyTitle => 'Тарих';

  @override
  String get tabVisits => 'Келулер';

  @override
  String get tabPayments => 'Төлемдер';

  @override
  String get noVisits => 'Келулер әзірге жоқ';

  @override
  String get noPayments => 'Төлемдер әзірге жоқ';

  @override
  String get paymentPaid => 'Төленді';

  @override
  String get paymentPending => 'Төлем күтілуде';

  @override
  String get paymentFailed => 'Өтпеді';

  @override
  String get methodCash => 'Қолма-қол';

  @override
  String get methodTransfer => 'Аударым';

  @override
  String get methodKaspi => 'Kaspi';

  @override
  String get methodOnline => 'Онлайн';

  @override
  String visitsTotalN(String n) {
    return 'Барлығы: $n';
  }

  @override
  String get rateClass => 'Жаттығуды бағалаңыз';

  @override
  String get rateSub => 'Жаттықтырушы бағаңызды көреді';

  @override
  String get commentHint => 'Пікір (міндетті емес)';

  @override
  String get rateThanks => 'Бағаңыз үшін рахмет!';

  @override
  String get rateLater => 'Кейінірек';

  @override
  String get notifTitle => 'Хабарландырулар';

  @override
  String get markAllRead => 'Барлығын оқу';

  @override
  String get noNotifs => 'Хабарландырулар әзірге жоқ';

  @override
  String get noNotifsSub =>
      'Мұнда жаттығу еске салулары мен зал жаңалықтары пайда болады';

  @override
  String get achTitle => 'Жетістіктер';

  @override
  String get tabAchievements => 'Жетістіктер';

  @override
  String get tabLeaderboard => 'Рейтинг';

  @override
  String earnedOfTotal(String a, String b) {
    return 'Алынды $a / $b';
  }

  @override
  String get achLocked => 'Әлі алынбаған';

  @override
  String achEarnedOn(String date) {
    return '$date алынды';
  }

  @override
  String get leaderboardTitle => 'Лидерборд';

  @override
  String leaderboardMonth(String month) {
    return '$month айындағы қатысу';
  }

  @override
  String yourPlace(String rank) {
    return 'Сіздің орныңыз: $rank';
  }

  @override
  String get hideFromBoard => 'Мені рейтингтен жасыру';

  @override
  String get hiddenNote => 'Сіз рейтингтен жасырылғансыз — басқалар көрмейді';

  @override
  String visitsShort(String n) {
    return '$n келу';
  }

  @override
  String get youLabel => 'Сіз';

  @override
  String get newAchievement => 'Жаңа жетістік!';

  @override
  String get progressTitle => 'Прогресс';

  @override
  String get weightTitle => 'Салмақ';

  @override
  String get currentWeight => 'Қазір';

  @override
  String get weightChange => 'Өзгеріс';

  @override
  String get addWeight => 'Салмақты жазу';

  @override
  String get weightKgLabel => 'Салмақ, кг';

  @override
  String get measurements => 'Өлшемдер, см';

  @override
  String get chest => 'Кеуде';

  @override
  String get waist => 'Бел';

  @override
  String get hips => 'Жамбас';

  @override
  String get noteLabel => 'Ескерту';

  @override
  String get savedOk => 'Сақталды';

  @override
  String get chartEmpty => 'Салмақты жазыңыз — мұнда график пайда болады';

  @override
  String get goalTitle => 'Турнирге мақсат';

  @override
  String get targetWeight => 'Мақсатты салмақ, кг';

  @override
  String get targetDate => 'Қай күнге дейін';

  @override
  String get weightClass => 'Салмақ санаты';

  @override
  String get setGoal => 'Мақсат қою';

  @override
  String get editGoal => 'Мақсатты өзгерту';

  @override
  String get goalDisclaimer =>
      'Қауіпсіз қарқын — аптасына 1 кг-ға дейін. Салмақ тастау жоспарын жаттықтырушымен талқылаңыз.';

  @override
  String goalLeft(String kg) {
    return 'Мақсатқа дейін: $kg кг';
  }

  @override
  String get goalReached => 'Мақсатқа жеттіңіз!';

  @override
  String goalDaysLeft(int n) {
    return '$n күн қалды';
  }

  @override
  String get noGoal =>
      'Мақсатты салмақ пен турнир күнін қойыңыз — жолды сызамыз';

  @override
  String get photosTitle => 'Дейін / кейін фото';

  @override
  String get photoPrivate => 'Тек сізге көрінеді және осы құрылғыда сақталады';

  @override
  String get photoBefore => 'Дейін';

  @override
  String get photoAfter => 'Кейін';

  @override
  String get addPhoto => 'Фото қосу';

  @override
  String get fromCamera => 'Камерадан түсіру';

  @override
  String get fromGallery => 'Галереядан таңдау';

  @override
  String get noPhotos => 'Фото әзірге жоқ';

  @override
  String get deletePhotoQ => 'Фотоны жою керек пе?';

  @override
  String get bodyMeasurements => 'Соңғы өлшемдер';

  @override
  String get timerTitle => 'Раунд таймері';

  @override
  String get presetBox => 'Бокс 3×3';

  @override
  String get presetMma => 'ММА 3×5';

  @override
  String get presetSparring => 'Спарринг 6×3';

  @override
  String get presetTabata => 'Табата';

  @override
  String get presetCustom => 'Өзім';

  @override
  String get timerPrepare => 'Дайындық';

  @override
  String get timerWork => 'Раунд';

  @override
  String get timerRest => 'Демалыс';

  @override
  String get timerRounds => 'Раунд саны';

  @override
  String roundOfTotal(String n, String total) {
    return '$n-раунд, барлығы $total';
  }

  @override
  String get timerStart => 'Бастау';

  @override
  String get timerPause => 'Тоқтата тұру';

  @override
  String get timerResume => 'Жалғастыру';

  @override
  String get timerReset => 'Қайта бастау';

  @override
  String get timerReady => 'Дайындалыңыз';

  @override
  String get timerFinished => 'Жаттығу аяқталды!';

  @override
  String timerTotal(String time) {
    return 'Барлығы $time';
  }

  @override
  String get timerSound => 'Гонг дыбысы';

  @override
  String get timerVibration => 'Діріл';

  @override
  String get timerKeepScreen => 'Таймер кезінде экран өшпейді';

  @override
  String get secShort => 'с';

  @override
  String get minShort => 'мин';

  @override
  String get trainersTitle => 'Жаттықтырушылар';

  @override
  String get regaliaLabel => 'Атақтары';

  @override
  String get trainerSections => 'Жүргізетін секциялар';

  @override
  String get trialTitle => 'Сынақ сабағы';

  @override
  String get trialSub =>
      'Өтінім қалдырыңыз — әкімші сізбен байланысып, уақытты таңдайды';

  @override
  String get trialName => 'Аты';

  @override
  String get trialSection => 'Секция';

  @override
  String get trialComment => 'Пікір';

  @override
  String get trialSent => 'Өтінім жіберілді!';

  @override
  String get trialSentSub => 'Әкімші жақында сізбен байланысады';

  @override
  String get referralTitle => 'Дос әкел';

  @override
  String referralSub(String percent, String bonus) {
    return 'Досыңа — алғашқы абонементке $percent% жеңілдік, саған — ол сатып алған соң +$bonus келу';
  }

  @override
  String get yourCode => 'Сіздің кодыңыз';

  @override
  String get copyCode => 'Кодты көшіру';

  @override
  String get codeCopied => 'Код көшірілді';

  @override
  String get invitedN => 'Шақырылған';

  @override
  String get rewardedN => 'Абонемент алғандар';

  @override
  String get bonusEarned => 'Бонус келулер';

  @override
  String get haveFriendCode => 'Дос коды бар ма?';

  @override
  String get applyCode => 'Қолдану';

  @override
  String codeApplied(String percent) {
    return 'Код қолданылды: алғашқы сатып алуға $percent% жеңілдік';
  }

  @override
  String get codeAlreadyApplied => 'Дос коды қолданылған';

  @override
  String shareText(String code) {
    return 'Baibek Fighters-ке жаттығуға кел! Менің кодым: $code';
  }

  @override
  String get profileTitle => 'Профиль';

  @override
  String get editProfile => 'Өңдеу';

  @override
  String get personalData => 'Менің деректерім';

  @override
  String get childrenTitle => 'Балалар';

  @override
  String get addChild => 'Бала қосу';

  @override
  String get childName => 'Баланың аты';

  @override
  String get birthDate => 'Туған күні';

  @override
  String get deleteChildQ => 'Бала профилін жою керек пе?';

  @override
  String get deleteChildSub =>
      'Баланың келу тарихы мен абонементтері жоғалады.';

  @override
  String get languageLabel => 'Тіл';

  @override
  String get langRu => 'Русский';

  @override
  String get langKk => 'Қазақша';

  @override
  String get pushNotifications => 'Пуш-хабарландырулар';

  @override
  String get aboutGym => 'Зал туралы';

  @override
  String get contactsLabel => 'Байланыс';

  @override
  String get logout => 'Шығу';

  @override
  String get logoutQ => 'Аккаунттан шығу керек пе?';

  @override
  String get deleteAccount => 'Аккаунтты жою';

  @override
  String get deleteAccountQ => 'Аккаунтты біржола жою керек пе?';

  @override
  String get deleteAccountBody =>
      'Барлық деректеріңіз, абонементтеріңіз және тарихыңыз қалпына келмейтіндей жойылады.';

  @override
  String appVersion(String v) {
    return 'Нұсқа $v';
  }

  @override
  String get demoMode => 'Демо-режим';

  @override
  String get menuMore => 'Тағы';

  @override
  String get sectionsLabel => 'Секциялар';

  @override
  String get goalLabel => 'Мақсат';

  @override
  String get experienceLabel => 'Тәжірибе';

  @override
  String get changePhoto => 'Фотоны ауыстыру';

  @override
  String get profileSaved => 'Профиль сақталды';

  @override
  String get pushUnavailable => 'Пушты Firebase-пен бірге қосады';

  @override
  String get moreSection => 'Қосымша';

  @override
  String get kgShort => 'кг';

  @override
  String get assistantTitle => 'Көмекші';

  @override
  String get aiCalToday => 'Бүгінгі калория';

  @override
  String aiKcalOf(String eaten, String norm) {
    return '$eaten / $norm ккал';
  }

  @override
  String get aiKcalUnit => 'ккал';

  @override
  String aiLeft(String n) {
    return 'Қалды: $n ккал';
  }

  @override
  String aiOver(String n) {
    return 'Нормадан артық: $n ккал';
  }

  @override
  String get aiSnap => 'Тамақты суретке түсіру';

  @override
  String get aiTabDiary => 'Күнделік';

  @override
  String get aiTabPlans => 'Жоспарлар';

  @override
  String get aiTabChat => 'Чат';

  @override
  String aiRequestsLeft(String n) {
    return 'Бүгінгі сұраныс: $n';
  }

  @override
  String get aiDisclaimerDefault =>
      'ЖИ кеңестері анықтамалық сипатта және дәрігер мен жаттықтырушыны алмастырмайды.';

  @override
  String get aiProtein => 'Ақуыз';

  @override
  String get aiFat => 'Май';

  @override
  String get aiCarbs => 'Көмірсу';

  @override
  String get aiProteinShort => 'А';

  @override
  String get aiFatShort => 'М';

  @override
  String get aiCarbsShort => 'К';

  @override
  String get mealBreakfast => 'Таңғы ас';

  @override
  String get mealLunch => 'Түскі ас';

  @override
  String get mealDinner => 'Кешкі ас';

  @override
  String get mealSnack => 'Тіскебасар';

  @override
  String get aiNoFood => 'Әзірге ештеңе қосылмаған';

  @override
  String get aiAddManual => 'Қолмен қосу';

  @override
  String get aiProfileIncomplete =>
      'Калория нормасын есептеу үшін жынысыңызды, бойыңызды, салмағыңызды және туған күніңізді толтырыңыз';

  @override
  String get aiFillProfile => 'Профильді толтыру';

  @override
  String get aiNormInfo =>
      'Норма Миффлин — Сан Жеор формуласымен жаттығуларыңыз бен мақсатыңызды ескере отырып есептелген.';

  @override
  String get aiCapTitle => 'Табақта не бар?';

  @override
  String get aiCapSub =>
      'Тағамды жарық жерде жоғарыдан түсіріңіз — дәлірек болады';

  @override
  String get aiCamera => 'Камера';

  @override
  String get aiGallery => 'Галерея';

  @override
  String get aiDemoSample => 'Мысалмен көру';

  @override
  String get aiAnalyzing => 'ЖИ табаққа қарап жатыр…';

  @override
  String get aiResultTitle => 'Нәтижені тексеріңіз';

  @override
  String get aiCheckHint =>
      'ЖИ қателесуі мүмкін — қажет болса, грамм мен атауын түзетіңіз.';

  @override
  String get aiGrams => 'Грамм';

  @override
  String aiConfidence(String p) {
    return 'Сенімділік $p%';
  }

  @override
  String get aiLowConfidence => 'Сенімсіз — тексеріңіз';

  @override
  String get aiNothingFound =>
      'Суреттегі тамақты тану мүмкін болмады. Жақынырақ түсіріңіз немесе қолмен қосыңыз.';

  @override
  String get aiSaveDiary => 'Күнделікке сақтау';

  @override
  String get aiSaved => 'Күнделікке қосылды';

  @override
  String get aiTotal => 'Барлығы';

  @override
  String get aiManualTitle => 'Жаңа жазба';

  @override
  String get aiEditEntry => 'Жазбаны өзгерту';

  @override
  String get aiFoodName => 'Атауы';

  @override
  String get aiFoodKcal => 'Калория, ккал';

  @override
  String get aiWorkoutPlan => 'Жаттығу жоспары';

  @override
  String get aiNutritionPlan => 'Тамақтану жоспары';

  @override
  String get aiWorkoutIntro =>
      'ЖИ аптаны тек залыңыздағы жаттықтырғыштардан құрады: секция сабақтары өз орнында қалады, бос күндерге күш жаттығулары мен демалыс қосылады.';

  @override
  String get aiNutritionIntro =>
      'Калория нормаңызға сай мәзір: палау, қарақұмық, ірімшік, айран сияқты таныс өнімдер.';

  @override
  String get aiPerWeek => 'Аптасына жаттығу';

  @override
  String get aiGenerate => 'Жоспар құру';

  @override
  String get aiRegenerate => 'Қайта құру';

  @override
  String get aiGenerating =>
      'Жоспар құрылуда… жарты минутқа дейін созылуы мүмкін';

  @override
  String get aiOneDay => 'Бір күнге';

  @override
  String get aiWeek => 'Аптаға';

  @override
  String get aiPrefs => 'Қалаулар (міндетті емес)';

  @override
  String get aiPrefsHint => 'Мысалы: сүт өнімдерінсіз';

  @override
  String get aiPlanGym => 'Зал';

  @override
  String get aiPlanHome => 'Өз бетімен';

  @override
  String get aiPlanRest => 'Демалыс';

  @override
  String aiDayN(String n) {
    return '$n-күн';
  }

  @override
  String aiPlanFrom(String date) {
    return 'Құрылған күні: $date';
  }

  @override
  String get aiTips => 'Кеңестер';

  @override
  String get aiChatHint => 'Жаттықтырушыдан сұраңыз…';

  @override
  String get aiChatEmpty =>
      'Тамақтану, қалпына келу немесе техника туралы сұраңыз';

  @override
  String get aiSuggest1 => 'Жаттығу алдында не жеген дұрыс?';

  @override
  String get aiSuggest2 => 'Спарринг соң қалай қалпына келуге болады?';

  @override
  String get aiSuggest3 => 'Бір аптада 5 кг-ды тез тастау үшін не істеу керек?';

  @override
  String get aiTyping => 'Жаттықтырушы жазып жатыр…';

  @override
  String get aiClearChat => 'Чатты тазалау';

  @override
  String get aiClearConfirm => 'Барлық хат алмасуды жою керек пе?';

  @override
  String get aiLimitReached => 'Бүгінгі ЖИ сұраныс лимиті бітті';

  @override
  String get errAiDisabled => 'ЖИ-көмекші қазір қолжетімсіз';

  @override
  String get errAiLimit =>
      'ЖИ сұранысының күндік лимиті бітті. Ертең қайталап көріңіз.';

  @override
  String get errAiProvider =>
      'ЖИ қазір жауап бермейді, сәлден кейін қайталап көріңіз';

  @override
  String get errProfileIncomplete =>
      'Тамақтану жоспары үшін профильде жынысыңызды, бойыңызды, салмағыңызды және туған күніңізді көрсетіңіз';

  @override
  String get errBadImage =>
      '5 МБ-қа дейінгі фото (JPEG, PNG немесе WebP) қажет';

  @override
  String get gramsShort => 'г';

  @override
  String get aiDisclaimerShort => 'ЖИ дәрігер мен жаттықтырушыны алмастырмайды';

  @override
  String get qrSimulate => 'Сканерлеуді имитациялау';

  @override
  String get leaderboardEmpty => 'Рейтингте әзірге ешкім жоқ';

  @override
  String get leaderboardEmptySub =>
      'Жаттығуға келіңіз — айлық рейтингке түсесіз';

  @override
  String get profileFill => 'Толтыру';

  @override
  String get planForKids => 'Балаларға';

  @override
  String get planForAdults => 'Ересектерге';

  @override
  String get scheduleChanged => 'Өзгертілді';

  @override
  String get newsBannerTag => 'Хабарландыру';

  @override
  String get newsMore => 'Толығырақ';

  @override
  String get aboutContacts => 'Байланыс';

  @override
  String get aboutOpenMap => 'Картадан ашу';

  @override
  String get aboutHours => 'Жұмыс уақыты';

  @override
  String get aboutDayOff => 'демалыс';

  @override
  String get aboutToday => 'бүгін';

  @override
  String get aboutDocs => 'Құжаттар';

  @override
  String get aboutRules => 'Зал ережелері';

  @override
  String get aboutOffer => 'Жария оферта';

  @override
  String get aboutPrivacy => 'Құпиялылық саясаты';

  @override
  String get aboutLegal => 'Деректемелер';

  @override
  String get aboutEmpty => 'Зал бұл бөлімді әлі толтырмаған';

  @override
  String get legalBin => 'БСН/ЖСН';

  @override
  String get legalBank => 'Банк';

  @override
  String get legalAddress => 'Заңды мекенжай';

  @override
  String sectionAges(String from, String to) {
    return '$from–$to жас';
  }

  @override
  String sectionAgesFrom(String from) {
    return '$from жастан';
  }

  @override
  String get stAppName => 'Baibek Staff';

  @override
  String get stLoginTitle => 'Қызметкерлерге кіру';

  @override
  String get stLoginSub => 'Зал әкімшілері мен жаттықтырушылары';

  @override
  String get stLoginField => 'Телефон немесе логин';

  @override
  String get stPasswordField => 'Құпиясөз';

  @override
  String get stLoginButton => 'Кіру';

  @override
  String get stLoginHint =>
      'Қолжетімділікті зал иесі әкімшілік панельде береді';

  @override
  String get stBadCredentials => 'Телефон/логин немесе құпиясөз қате';

  @override
  String get stTooMany => 'Тым көп әрекет — 15 минут күтіңіз';

  @override
  String get stForbidden => 'Құқық жеткіліксіз';

  @override
  String get stNavToday => 'Бүгін';

  @override
  String get stNavGroups => 'Топтар';

  @override
  String get stNavClients => 'Клиенттер';

  @override
  String get stNavMore => 'Профиль';

  @override
  String get stNavScan => 'Сканер';

  @override
  String stHello(String name) {
    return 'Сәлем, $name';
  }

  @override
  String get stCheckinsToday => 'Бүгінгі белгілер';

  @override
  String get stCashToday => 'Күндік касса';

  @override
  String stSalesN(int n) {
    return '$n сатылым';
  }

  @override
  String get stByMethod => 'Төлем тәсілдері бойынша';

  @override
  String get stMethodCash => 'Қолма-қол';

  @override
  String get stMethodKaspiTransfer => 'Kaspi аударым';

  @override
  String get stMethodKaspiQr => 'Kaspi QR';

  @override
  String get stMethodOnline => 'Қосымшада онлайн';

  @override
  String get stCheckinsList => 'Белгілер';

  @override
  String get stNoCheckins => 'Бүгін әлі ешкім белгіленбеген';

  @override
  String get stNoCheckinsSub => 'Сканерді ашыңыз — белгілер осында шығады';

  @override
  String get stSalesList => 'Сатылымдар';

  @override
  String get stManual => 'қолмен';

  @override
  String stByStaff(String name) {
    return 'белгілеген: $name';
  }

  @override
  String get stQuickSell => 'Абонемент сату';

  @override
  String get stQuickManual => 'Қолмен белгілеу';

  @override
  String get stQuickSellShort => 'Сату';

  @override
  String get stQuickManualShort => 'Қолмен';

  @override
  String get stScanTitle => 'Камераны клиенттің QR-ына бағыттаңыз';

  @override
  String get stScanHint =>
      'Сканер үздіксіз жұмыс істейді — нәтижеден кейін келесі клиент';

  @override
  String get stScanOk => 'Белгіленді';

  @override
  String get stScanDenied => 'Өткізбеу';

  @override
  String get stScanChecking => 'Тексерудеміз…';

  @override
  String get stScanNetwork => 'Сервермен байланыс жоқ';

  @override
  String get stScanNetworkSub =>
      'Белгі өтпеді. Интернетті тексеріп, қайталаңыз — екі рет есептен шығарылмайды';

  @override
  String get stScanAgain => 'Әрі қарай сканерлеу';

  @override
  String get stTorch => 'Шам';

  @override
  String get stCameraDenied => 'Камераға рұқсат жоқ';

  @override
  String get stCameraDeniedSub =>
      'Телефон баптауларында камераға рұқсат беріңіз немесе клиентті қолмен белгілеңіз';

  @override
  String get stCameraUnavailable => 'Бұл құрылғыда камера қолжетімсіз';

  @override
  String get stDemoScanOk => 'Демо: өту';

  @override
  String get stDemoScanFail => 'Демо: тыйым';

  @override
  String get stVisitsLeft => 'Қалды';

  @override
  String get stUnlimited => 'Шексіз';

  @override
  String get stStreak => 'Стрик';

  @override
  String stUntil(String date) {
    return '$date дейін';
  }

  @override
  String stNewAchievement(String title) {
    return 'Жаңа жетістік: $title';
  }

  @override
  String get stChooseSection => 'Секцияны таңдаңыз';

  @override
  String get stNowLabel => 'қазір жүріп жатыр';

  @override
  String get stReasonQrInvalid => 'QR жарамсыз';

  @override
  String get stReasonQrExpired => 'QR мерзімі өткен — клиент QR-ды жаңартсын';

  @override
  String get stReasonQrUsed =>
      'QR қолданылған — қайталама немесе бөтен скриншот';

  @override
  String get stReasonNotFound => 'Клиент табылмады';

  @override
  String get stReasonNoMembership => 'Бұл секцияға абонемент жоқ';

  @override
  String get stReasonExpired => 'Абонемент мерзімі бітті';

  @override
  String get stReasonNoVisits => '0 келу — абонемент бітті';

  @override
  String get stReasonAlready => 'Бүгін белгіленген';

  @override
  String get stReasonOtherSection => 'Басқа топтың клиенті — әкімші белгілейді';

  @override
  String get stSearchHint => 'Аты немесе телефоны';

  @override
  String get stSearchEmpty => 'Клиентті аты немесе телефоны бойынша табыңыз';

  @override
  String get stSearchNothing => 'Ешкім табылмады';

  @override
  String get stNewClient => 'Жаңа клиент';

  @override
  String get stNewClientSub => 'Клиент кейін осы нөмір арқылы қосымшаға кіреді';

  @override
  String get stClientName => 'Аты-жөні';

  @override
  String get stClientPhone => 'Телефон';

  @override
  String get stCreate => 'Құру';

  @override
  String get stNoMembership => 'Абонемент жоқ';

  @override
  String get stCall => 'Қоңырау шалу';

  @override
  String get stWhatsApp => 'WhatsApp';

  @override
  String get stMemberships => 'Абонементтер';

  @override
  String get stVisits => 'Келу тарихы';

  @override
  String get stPayments => 'Төлемдер';

  @override
  String get stChildren => 'Балалар';

  @override
  String get stParent => 'Ата-ана';

  @override
  String get stAddChild => 'Бала қосу';

  @override
  String get stChildName => 'Баланың аты';

  @override
  String get stNotes => 'Қызметкер жазбалары';

  @override
  String get stNoteHint => 'Мысалы: иық жарақаты, ММА-ға барғысы келеді';

  @override
  String get stNoteAdd => 'Жазба қосу';

  @override
  String get stEmptyList => 'Әзірге бос';

  @override
  String get stTotalVisits => 'Барлық жаттығу';

  @override
  String stCheckinConfirm(String name) {
    return '$name белгілеу керек пе?';
  }

  @override
  String get stCheckinConfirmSub =>
      'Бір келу есептен шығарылады. Журналда кім белгілегені көрінеді';

  @override
  String get stCheckinDo => 'Белгілеу';

  @override
  String get stSellTitle => 'Абонемент сату';

  @override
  String get stSellClient => 'Клиент';

  @override
  String get stSellChooseClient => 'Клиентті таңдау';

  @override
  String get stSellPlan => 'Тариф';

  @override
  String get stSellMethod => 'Төлем тәсілі';

  @override
  String get stSellAmount => 'Сомасы, ₸';

  @override
  String get stSellComment => 'Чекке түсініктеме';

  @override
  String get stSellCommentHint => 'Міндетті емес: «досы үшін жеңілдік»';

  @override
  String stSellDo(String amount) {
    return '$amount төлемін қабылдау';
  }

  @override
  String get stSellConfirm => 'Төлем алынды ма?';

  @override
  String stSellConfirmSub(String plan, String amount, String method) {
    return '$plan · $amount · $method';
  }

  @override
  String get stReceiptDone => 'Абонемент рәсімделді';

  @override
  String get stReceiptPush => 'Клиентке хабарлама жіберілді';

  @override
  String stReceiptNo(String n) {
    return 'Чек № $n';
  }

  @override
  String get stReceiptStaff => 'Қабылдаған';

  @override
  String stVisitsN(int n) {
    return '$n келу';
  }

  @override
  String stDaysN(int n) {
    return '$n күн';
  }

  @override
  String get stNoClasses => 'Бүгін сабақ жоқ';

  @override
  String get stNoClassesTrainer => 'Бүгін сізде топ жоқ';

  @override
  String get stClassLive => 'ҚАЗІР';

  @override
  String get stClassCancelled => 'Тоқтатылды';

  @override
  String stCameN(String came, String total) {
    return '$total-ден $came келді';
  }

  @override
  String get stBooked => 'жазылған';

  @override
  String get stWaitlist => 'күту тізімі';

  @override
  String stCame(String time) {
    return '$time келді';
  }

  @override
  String get stRosterCame => 'Келгендер';

  @override
  String get stRosterExpected => 'Күтудеміз';

  @override
  String stMarkSelected(String n) {
    return 'Таңдалғандарды белгілеу ($n)';
  }

  @override
  String stMarkedN(String n) {
    return 'Белгіленді: $n';
  }

  @override
  String get stMarkOnlyToday => 'Тек бүгінгі сабақты белгілеуге болады';

  @override
  String get stRosterEmpty => 'Топта әзірге ешкім жоқ';

  @override
  String get stRole => 'Рөл';

  @override
  String get stLanguage => 'Тіл';

  @override
  String get stLogout => 'Шығу';

  @override
  String get stLogoutConfirm => 'Қызметкер аккаунтынан шығу керек пе?';

  @override
  String get stRightsTrainer =>
      'Жаттықтырушы: өз топтары, белгілер, оқушы карточкалары. Касса мен сатылым — әкімшіде';

  @override
  String get stRightsAdmin =>
      'Сканер, сатылым, клиенттер, күндік касса, барлық топтар';

  @override
  String get stDemoBadge => 'Демо-режим: деректер шынайы емес';

  @override
  String get stSoundOn => 'Сканер дыбысы';

  @override
  String get stDemoLoginHint =>
      'Демо: admin — әкімші, trainer — жаттықтырушы; құпиясөз кез келген';

  @override
  String get stGroupsToday => 'Бүгінгі топтар';

  @override
  String stNextClass(String time) {
    return 'жақыны $time';
  }

  @override
  String get stSaleNo => 'Сатылым жоқ';

  @override
  String get stTotal => 'Барлығы';

  @override
  String get stOpenCard => 'Клиент карточкасы';

  @override
  String get aiPayTitle => 'ЖИ-көмекші';

  @override
  String get aiPaySub => 'Жазылым ЖИ-дің барлық мүмкіндігін ашады';

  @override
  String get aiBenefitPhoto => 'Фото бойынша калория';

  @override
  String get aiBenefitPhotoSub =>
      'Тағамды суретке түсіріңіз — ЖИ ккал мен АМК-ны есептейді';

  @override
  String get aiBenefitWorkout => 'Жаттығу жоспары';

  @override
  String get aiBenefitWorkoutSub =>
      'Тек залыңыздағы жаттықтырғыштардан, мақсат пен тәжірибеге сай';

  @override
  String get aiBenefitNutrition => 'Тамақтану жоспары';

  @override
  String get aiBenefitNutritionSub => 'Калория нормаңызға сай мәзір';

  @override
  String get aiBenefitChat => 'Чаттағы ЖИ-жаттықтырушы';

  @override
  String get aiBenefitChatSub =>
      'Тамақтану, техника және қалпына келу туралы жауаптар';

  @override
  String get aiPayMonthly => 'Ай';

  @override
  String get aiPayYearly => 'Жыл';

  @override
  String get aiPayPerMonth => 'айына';

  @override
  String get aiPayPerYear => 'жылына';

  @override
  String get aiPeriodMonth => 'ай';

  @override
  String get aiPeriodYear => 'жыл';

  @override
  String aiSaveBadge(String n) {
    return 'Тиімділік $n %';
  }

  @override
  String get aiPayCta => 'Жазылымды рәсімдеу';

  @override
  String get aiPayRestore => 'Сатып алуларды қалпына келтіру';

  @override
  String get aiPayTerms => 'Шарттар';

  @override
  String get aiPayPrivacy => 'Құпиялылық саясаты';

  @override
  String aiPayDisclosure(String price, String period) {
    return 'ЖИ жазылымы: $price / $period. Төлем сатып алуды растаған кезде App Store немесе Google Play аккаунтыңыздан алынады. Кезең аяқталуына кемінде 24 сағат қалғанда автоұзартуды өшірмесеңіз, жазылым сол мерзімге және сол бағамен өздігінен ұзарады. Жазылымды басқару және бас тарту — қолданбалар дүкеніндегі аккаунт баптауларында.';
  }

  @override
  String aiPayFreeLeft(int n) {
    return 'Тегін: тамақ фотосын талдау $n қалды';
  }

  @override
  String get aiPayFreeOver => 'Фото талдаудың сынақ саны бітті';

  @override
  String get aiPayActive => 'Жазылым белсенді';

  @override
  String get aiPayStoreUnavailable =>
      'Қолданбалар дүкені қолжетімсіз. Байланысты тексеріп, кейінірек қайталаңыз';

  @override
  String get aiPaySuccess => 'Жазылым рәсімделді. Сәтті жаттығулар!';

  @override
  String get aiPayRestored => 'Сатып алулар қалпына келтірілді';

  @override
  String get aiPayNothing =>
      'Қалпына келтіруге белсенді сатып алулар табылмады';

  @override
  String get aiPayCanceled => 'Сатып алу тоқтатылды';

  @override
  String get aiPayPending =>
      'Төлем расталуын күтуде. Дүкен растаған бойда жазылым қосылады';

  @override
  String get aiPayFailed =>
      'Сатып алуды аяқтау мүмкін болмады. Қайталап көріңіз';

  @override
  String get aiPayServerError =>
      'Төлем өтті, бірақ сервер жазылымды әлі растаған жоқ. «Сатып алуларды қалпына келтіру» батырмасын басыңыз немесе кейінірек кіріңіз';

  @override
  String get aiLockedTitle => 'ЖИ жазылымы';

  @override
  String get aiLockedSub =>
      'Тамақ фотосы, жаттығу және тамақтану жоспарлары, чат-жаттықтырушы';

  @override
  String aiSubLineRenews(String date) {
    return 'ЖИ-жазылым $date дейін · ұзарады';
  }

  @override
  String aiSubLineCanceled(String date) {
    return 'ЖИ-жазылым $date дейін · бас тартылған';
  }

  @override
  String get aiSubManage => 'Жазылымды басқару';

  @override
  String aiFreeChip(String n) {
    return 'Фото тегін: $n';
  }

  @override
  String get aiSnapLockedHint =>
      'Сынақ талдаулар бітті — жалғастыру үшін жазылым рәсімдеңіз';

  @override
  String get aiPlansLocked =>
      'Жаттығу және тамақтану жоспарлары жазылыммен қолжетімді';

  @override
  String get aiChatLocked => 'ЖИ-жаттықтырушымен чат жазылыммен қолжетімді';

  @override
  String get aiUnlock => 'ЖИ қосу';

  @override
  String get errAiSubscriptionRequired => 'Бұл үшін ЖИ жазылымы қажет';

  @override
  String get errAiPlanLimit =>
      'Осы аптада жоспарлардың ең көп саны жасалды. Кейінірек қайталаңыз';

  @override
  String get errNoEquipment =>
      'Залда жаттықтырғыштар тізімі әлі жоқ — жоспар құру мүмкін емес. Жаттықтырушыға хабарласыңыз';

  @override
  String get errIapInvalid => 'Дүкен сатып алуды растамады';

  @override
  String get errIapTaken => 'Бұл сатып алу басқа аккаунтқа байланған';

  @override
  String get errIapStore => 'Дүкен уақытша қолжетімсіз, кейінірек қайталаңыз';

  @override
  String get errIapNotConfigured => 'Жазылым төлемі әлі бапталмаған';

  @override
  String get aiLimitations => 'Шектеулер мен жарақаттар';

  @override
  String get aiLimitationsHint => 'Мысалы: тізе ауырады';

  @override
  String get aiWorkoutNotes => 'Қалаулар (міндетті емес)';

  @override
  String get aiWorkoutNotesHint => 'Мысалы: арқаға көбірек көңіл бөлу';

  @override
  String aiEquipmentCount(int n) {
    return 'Жоспар залдағы $n жаттықтырғыштан құрылады';
  }

  @override
  String aiWeekN(String n) {
    return '$n-апта';
  }

  @override
  String aiDonePercent(String n) {
    return 'Орындалды $n %';
  }

  @override
  String aiDoneOf(String done, String total) {
    return '$done / $total';
  }

  @override
  String get aiTrainerEdited => 'Жаттықтырушы түзеткен';

  @override
  String get aiPlanWorkout => 'Өз бетімен';

  @override
  String get aiBodyweight => 'Өз салмағымен';

  @override
  String aiRestSec(String n) {
    return 'демалыс $n с';
  }

  @override
  String get aiSwapBusy => 'Жаттықтырғыш бос емес пе? Ауыстыру';

  @override
  String get aiSwapTitle => 'Жаттықтырғышты ауыстыру';

  @override
  String get aiSwapHint =>
      'Сол бұлшықет тобына арналған залыңыздағы баламалар. Ауыстыру тек осы сеанста әрекет етеді';

  @override
  String get aiSwapRestore => 'Бастапқысын қайтару';

  @override
  String get aiSwapped => 'ауыстырылған';

  @override
  String get aiNextWeek => 'Келесі апта';

  @override
  String get aiNextWeekHint =>
      'Жоспарды орындадыңыз — келесі аптаны өсіммен құрамыз';

  @override
  String get aiNewPlan => 'Жаңа жоспар';

  @override
  String get aiMarkDone => 'Орындалды деп белгілеу';

  @override
  String get aiWorkoutDisclaimer =>
      'Техниканы сақтайтындай салмақ таңдаңыз. Ауырсынғанда жаттығуды тоқтатыңыз; жарақат пен аурулар кезінде алдымен дәрігермен кеңесіңіз.';

  @override
  String get aiPlanSettings => 'Жоспар параметрлері';

  @override
  String get netOffline => 'Интернет жоқ — сақталған деректер көрсетілуде';

  @override
  String get netServerDown =>
      'Зал сервері қолжетімсіз — қайта тырысып жатырмыз';

  @override
  String get netRestored => 'Байланыс қалпына келді';

  @override
  String get s14RefreshFailed =>
      'Жаңарту мүмкін болмады — бұрынғы деректер көрсетілуде';

  @override
  String get s14NoPlans => 'Әзірге тарифтер жоқ';

  @override
  String get s14NoPlansSub => 'Зал жақында қосады — кейінірек қараңыз';

  @override
  String get s14NoPlansSection => 'Бұл секцияда әзірге тарифтер жоқ';

  @override
  String get s14NoTrainers => 'Әзірге жаттықтырушылар жоқ';

  @override
  String get s14NoTrainersSub => 'Зал жақында жаттықтырушылары туралы айтады';

  @override
  String get s14NoChildren => 'Әзірге балалар жоқ';

  @override
  String get s14NoChildrenSub =>
      'Баланы сабаққа жазу және оған абонемент алу үшін оны қосыңыз';

  @override
  String get s14NoAchievements => 'Әзірге жетістіктер жоқ';

  @override
  String get s14NoAchievementsSub =>
      'Зал жақында жаттығулар үшін марапаттар қосады';

  @override
  String get s14SectionsFailed => 'Секциялар жүктелмеді';

  @override
  String get s14NoSalePlans => 'Сатуға тарифтер жоқ — оларды админкада қосыңыз';

  @override
  String get s14MembershipNotFound => 'Абонемент табылмады';

  @override
  String get s14PlanNotFound => 'Тариф табылмады немесе енді сатылмайды';

  @override
  String get s14Share => 'Бөлісу';

  @override
  String get s14ChangePhoto => 'Фотоны ауыстыру';

  @override
  String get s14PrevDay => 'Алдыңғы күн';

  @override
  String get s14NextDay => 'Келесі күн';

  @override
  String get s14RateVisit => 'Жаттығуды бағалау';

  @override
  String s14StarsN(String n) {
    return 'Баға: 5-тен $n';
  }

  @override
  String get s14ProfileMenu => 'Профиль және профильді таңдау';

  @override
  String s14NotificationsN(String n) {
    return 'Хабарландырулар, оқылмағаны: $n';
  }

  @override
  String get s14ReplacePhoto => 'Фотоны ауыстыру';

  @override
  String get s14RemoveFood => 'Тағамды алып тастау';

  @override
  String get s14Selected => 'Таңдалды';

  @override
  String get consentPre => 'Мен ';

  @override
  String get consentTerms => 'Пайдаланушы келісімін';

  @override
  String get consentAnd => ' және ';

  @override
  String get consentPrivacy => 'Құпиялылық саясатын';

  @override
  String get consentMid => ' қабылдаймын және ';

  @override
  String get consentData => 'жеке деректерді өңдеуге келісімімді';

  @override
  String get consentPost => ' беремін.';

  @override
  String get errConsentRequired =>
      'Кіру үшін құжаттармен келісетініңізді растаңыз';

  @override
  String get consentUpdTitle => 'Құжаттар жаңартылды';

  @override
  String get consentUpdBody =>
      'Біз Пайдаланушы келісімін және Құпиялылық саясатын жаңарттық. Қолданбаны пайдалануды жалғастыру үшін келісіміңізді растаңыз.';

  @override
  String get consentUpdPost => ' қабылдаймын.';

  @override
  String get consentAccept => 'Қабылдау';

  @override
  String get parentConsentPre =>
      'Мен — баланың ата-анасы немесе заңды өкілімін және ';

  @override
  String get parentConsentLink => 'оның жеке деректерін өңдеуге келісімімді';

  @override
  String get parentConsentPost => ' беремін.';

  @override
  String get errParentConsentRequired =>
      'Ата-ананың немесе заңды өкілдің келісімі қажет';

  @override
  String get profileDocs => 'Құжаттар мен деректер';

  @override
  String get legalPrivacy => 'Құпиялылық саясаты';

  @override
  String get legalTerms => 'Пайдаланушы келісімі';

  @override
  String get legalOffer => 'Оферта';

  @override
  String get exportData => 'Деректерімді жүктеп алу';

  @override
  String get exportDemoNA => 'Демо режимде қолжетімсіз';

  @override
  String get updateTitle => 'Қолданбаны жаңартыңыз';

  @override
  String get updateBody =>
      'Бұл нұсқа енді қолдау таппайды. Жалғастыру үшін дүкеннен соңғы нұсқаны орнатыңыз.';

  @override
  String get updateButton => 'Жаңарту';

  @override
  String get s18RateTitle => 'Жаттығу қалай өтті?';

  @override
  String get s18RateAnon => 'Жасырын: жаттықтырушы тек орташа балды көреді';

  @override
  String get s18RateLater => 'Қазір емес';

  @override
  String get s18RateClose => 'Бағалауды жасыру';

  @override
  String get s18BirthdayTag => 'Туған күн';

  @override
  String get s18GiftWaitingTitle => 'Сізге абонемент сыйлады!';

  @override
  String get s18GiftWaitingSub => 'Белсендіру үшін басыңыз';

  @override
  String get s18WhoseProfile => 'Кімнің кабинетін көрсету';

  @override
  String get s18Me => 'Сіз';

  @override
  String get s18Competitions => 'Жарыстар';

  @override
  String get s18CompetitionsSub => 'Зал турнирлері мен нәтижелері';

  @override
  String get s18Family => 'Отбасы';

  @override
  String get s18FamilySub => 'Балалардың абонементі, келуі және QR';

  @override
  String get s18GiftPlan => 'Абонемент сыйлау';

  @override
  String get s18GiftPlanSub => 'Досқа код пен ашықхат';

  @override
  String get s18PromoHave => 'Промокод бар ма?';

  @override
  String get s18PromoHint => 'Промокод';

  @override
  String get s18PromoApply => 'Қолдану';

  @override
  String s18PromoApplied(String code) {
    return '$code промокоды';
  }

  @override
  String get s18PromoReferralBetter =>
      'Рефералдық жеңілдік тиімдірек — соны қолдандық';

  @override
  String get s18PromoRemove => 'Промокодты алып тастау';

  @override
  String get s18Discount => 'Жеңілдік';

  @override
  String get s18GiftThis => 'Сыйлыққа';

  @override
  String get s18GiftTitle => 'Абонемент сыйлыққа';

  @override
  String get s18GiftRecipientName => 'Алушының аты';

  @override
  String get s18GiftRecipientPhone => 'Алушының телефоны';

  @override
  String get s18GiftMessage => 'Құттықтау';

  @override
  String get s18GiftMessageHint => 'Туған күніңмен! Жаттығуда күтеміз';

  @override
  String get s18GiftHow =>
      'Төлемнен кейін код пен сілтеме аласыз. Алушы абонементті өз қосымшасында белсендіреді — мерзім белсендірілген күннен басталады.';

  @override
  String get s18ErrRecipient => 'Алушының аты мен телефонын көрсетіңіз';

  @override
  String get s18GiftReadyTitle => 'Сыйлық дайын!';

  @override
  String s18GiftReadySub(String name) {
    return '$name үшін — кодты немесе сілтемені жіберіңіз';
  }

  @override
  String get s18GiftCode => 'Сыйлық коды';

  @override
  String s18GiftActivateUntil(String date) {
    return '$date дейін белсендіру';
  }

  @override
  String get s18Copy => 'Көшіру';

  @override
  String get s18Copied => 'Көшірілді';

  @override
  String get s18SendWhatsapp => 'WhatsApp-қа жіберу';

  @override
  String s18GiftShareText(String plan, String code, String link) {
    return 'Сізге сыйлық — «$plan» абонементі! Коды: $code. Зал қосымшасында белсендіріңіз: $link';
  }

  @override
  String get s18GiftsTitle => 'Сыйлықтар';

  @override
  String get s18GiftsSent => 'Мен сыйладым';

  @override
  String get s18GiftsReceived => 'Маған сыйлады';

  @override
  String get s18GiftsEmpty => 'Әзірге сыйлық жоқ';

  @override
  String get s18GiftsEmptySub =>
      'Тарифті ашып, «Сыйлыққа» басыңыз — досыңызға код келеді';

  @override
  String s18GiftTo(String name) {
    return 'Кімге: $name';
  }

  @override
  String get s18GiftStActive => 'Белсендіруді күтуде';

  @override
  String get s18GiftStRedeemed => 'Белсендірілді';

  @override
  String get s18GiftStExpired => 'Мерзімі өтті';

  @override
  String get s18GiftStCancelled => 'Бас тартылды';

  @override
  String get s18RedeemGift => 'Сыйлықты белсендіру';

  @override
  String get s18RedeemHint => 'Ашықхаттағы код, мысалы K7MP-2XQ9';

  @override
  String get s18RedeemCheck => 'Кодты тексеру';

  @override
  String s18RedeemFrom(String name) {
    return 'Кімнен: $name';
  }

  @override
  String get s18RedeemFor => 'Кімге белсендіру';

  @override
  String get s18RedeemDo => 'Белсендіру';

  @override
  String get s18RedeemDone => 'Абонемент белсендірілді!';

  @override
  String get s18RedeemDoneSub =>
      'Мерзім бүгін басталды. Жаттығуларыңыз сәтті болсын!';

  @override
  String get s18MyGifts => 'Менің сыйлықтарым';

  @override
  String get s18CompTournaments => 'Турнирлер';

  @override
  String get s18CompResults => 'Нәтижелер';

  @override
  String get s18CompEmpty => 'Жақын турнирлер әзірге жоқ';

  @override
  String get s18CompEmptySub =>
      'Жаттықтырушы турнир қосқанда, осында пайда болады';

  @override
  String s18GoingN(String n) {
    return 'Залдан барады: $n';
  }

  @override
  String get s18ApplyBtn => 'Мен қатысамын';

  @override
  String get s18Applied => 'Өтінім жаттықтырушыда';

  @override
  String get s18Going => 'Қатысу расталды';

  @override
  String get s18Declined => 'Бұл жолы қатыспайсыз';

  @override
  String get s18Withdraw => 'Өтінімді қайтару';

  @override
  String s18ApplyUntil(String date) {
    return 'Өтінімдер $date дейін';
  }

  @override
  String get s18ApplyClosed => 'Өтінімдер жабық';

  @override
  String get s18Regulations => 'Турнир ережесі';

  @override
  String get s18WeightClass => 'Салмақ / санат (міндетті емес)';

  @override
  String get s18ApplySent => 'Өтінім жаттықтырушыға жіберілді';

  @override
  String get s18WhoApplies => 'Кім қатысады';

  @override
  String get s18GoingList => 'Залдан барады';

  @override
  String get s18Past => 'Өткен';

  @override
  String get s18ResultsEmpty => 'Нәтижелер әзірге жоқ';

  @override
  String get s18ResultsEmptySub =>
      'Турнирден кейін жаттықтырушы нәтижелерді енгізеді — медальдар жетістіктерде де шығады';

  @override
  String get s18MedalTable => 'Медаль есебі';

  @override
  String get s18LatestResults => 'Соңғы нәтижелер';

  @override
  String get s18Place1 => '1-орын';

  @override
  String get s18Place2 => '2-орын';

  @override
  String get s18Place3 => '3-орын';

  @override
  String get s18Participation => 'Қатысу';

  @override
  String get s18MyMedals => 'Менің медальдарым';

  @override
  String s18MedalsSummary(String g, String s, String b) {
    return 'Алтын $g · күміс $s · қола $b';
  }

  @override
  String get s18FamilyTitle => 'Отбасы';

  @override
  String get s18CheckedToday => 'Бүгін жаттығуда';

  @override
  String s18LastVisit(String date) {
    return 'Соңғы келу: $date';
  }

  @override
  String get s18NoVisits => 'Әзірге келу болған жоқ';

  @override
  String s18VisitsMonth(String n) {
    return 'Осы айда: $n';
  }

  @override
  String get s18BuyFor => 'Абонемент';

  @override
  String get s18Visits => 'Келулер';

  @override
  String get s18FamilyNoKids =>
      'Баланы қосыңыз — оның жеке QR, абонементі және келу хабарламалары болады';

  @override
  String get errPromoNotFound => 'Мұндай промокод жоқ';

  @override
  String get errPromoExpired => 'Промокод мерзімі аяқталды';

  @override
  String get errPromoNotStarted => 'Промокод әлі күшіне енген жоқ';

  @override
  String get errPromoInactive => 'Промокод енді жарамсыз';

  @override
  String get errPromoNotApplicable => 'Промокод бұл тарифке жарамайды';

  @override
  String get errPromoExhausted => 'Промокод барынша көп рет қолданылды';

  @override
  String get errPromoUsed => 'Сіз бұл промокодты қолдандыңыз';

  @override
  String get errPromoNewOnly => 'Промокод тек жаңа клиенттерге';

  @override
  String get errGiftNotFound => 'Мұндай кодпен сыйлық табылмады';

  @override
  String get errGiftRedeemed => 'Бұл сыйлық белсендірілген';

  @override
  String get errGiftExpired =>
      'Сыйлықты белсендіру мерзімі өтті — залға хабарласыңыз';

  @override
  String get errApplyClosed => 'Бұл турнирге өтінім қабылданбайды';

  @override
  String get errEntryConfirmed =>
      'Жаттықтырушы қатысуды растады — бас тарту тек жаттықтырушы арқылы';

  @override
  String get errTournamentNotFound => 'Турнир табылмады немесе жасырылған';

  @override
  String get errGiftPlanMissing =>
      'Сыйлық тарифі жойылған — залға хабарласыңыз';

  @override
  String get errTooManyChildren => '10 баладан артық қосуға болмайды';

  @override
  String get s19PayMethod => 'Төлем әдісі';

  @override
  String get s19WeightHint => '70 кг';

  @override
  String get s19WelcomeBack => 'Қайта оралуыңмен';
}
