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
  String get errFreezeLimit => 'Бұл абонемент бойынша тоқтату лимиті бітті';

  @override
  String get errFreezePending => 'Тоқтату сұрауы жіберілген';

  @override
  String get errFreezeDays => 'Тоқтату күндерінің саны жарамсыз';

  @override
  String get errFreezePast => 'Басталу күні өткенде болмауы керек';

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
  String get statusFrozen => 'Тоқтатылған';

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
  String streakFreezes(String n) {
    return 'Стрик тоқтатулары: $n';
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
  String get beltLabel => 'Белдік';

  @override
  String get roundTimer => 'Раунд таймері';

  @override
  String get roundTimerSub => 'Бокс, ММА, табата — интернетсіз жұмыс істейді';

  @override
  String get notifications => 'Хабарландырулар';

  @override
  String get totalVisits => 'Барлық жаттығу';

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
  String get qrSimulate => 'Сканерлеуді имитациялау';

  @override
  String get leaderboardEmpty => 'Рейтингте әзірге ешкім жоқ';

  @override
  String get leaderboardEmptySub =>
      'Жаттығуға келіңіз — айлық рейтингке түсесіз';

  @override
  String get profileFill => 'Толтыру';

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
  String newBelt(String name) {
    return 'Жаңа белдік: $name!';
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
  String freezeUpTo(String n, String days) {
    return 'Тоқтату: $n рет, $days күнге дейін';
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
  String get payMethodDemo => 'Kaspi Pay (демо-имитация)';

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
  String get freezeAction => 'Тоқтату';

  @override
  String get freezeTitle => 'Абонементті тоқтату';

  @override
  String get freezeSub =>
      'Абонемент мерзімі тоқтату уақытына ұзарады. Әкімші сұрауды растайды.';

  @override
  String freezeDaysLabel(String max) {
    return 'Неше күнге ($max күнге дейін)';
  }

  @override
  String get freezeFrom => 'Қай күннен';

  @override
  String get freezeReason => 'Себебі (міндетті емес)';

  @override
  String get freezeSendBtn => 'Сұрау жіберу';

  @override
  String get freezeSent => 'Сұрау жіберілді — растауды күтіңіз';

  @override
  String get freezePendingNote => 'Тоқтату сұрауы қаралуда';

  @override
  String get freezeRevoke => 'Сұрауды қайтару';

  @override
  String get freezeRevoked => 'Сұрау қайтарылды';

  @override
  String freezesUsedOf(String used, String limit) {
    return 'Тоқтату қолданылды: $used / $limit';
  }

  @override
  String frozenUntilDate(String date) {
    return '$date дейін тоқтатылған';
  }

  @override
  String get freezeStatusPending => 'Қаралуда';

  @override
  String get freezeStatusApproved => 'Расталды';

  @override
  String get freezeStatusRejected => 'Қабылданбады';

  @override
  String get freezeStatusEnded => 'Аяқталды';

  @override
  String get freezeHistory => 'Тоқтатулар';

  @override
  String get freezeNotAvailable => 'Бұл абонемент үшін тоқтату қолжетімсіз';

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
  String get tabBelts => 'Белдіктер';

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
  String get currentBelt => 'Сіздің белдігіңіз';

  @override
  String beltToNext(String name, String n) {
    return '«$name» белдігіне дейін: $n';
  }

  @override
  String get beltTop => 'Ең жоғары белдік — сіз аңызсыз!';

  @override
  String beltVisitsFrom(String n) {
    return '$n жаттығудан';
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
      'ЖИ залдағы кестеңізді ескеріп апта жоспарын жасайды: секция сабақтары өз орнында қалады, бос күндерге ЖДД мен демалыс қосылады.';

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
  String get aiPlanHome => 'Үйде';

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
}
