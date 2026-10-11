import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_kk.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of S
/// returned by `S.of(context)`.
///
/// Applications need to include `S.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: S.localizationsDelegates,
///   supportedLocales: S.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the S.supportedLocales
/// property.
abstract class S {
  S(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static S of(BuildContext context) {
    return Localizations.of<S>(context, S)!;
  }

  static const LocalizationsDelegate<S> delegate = _SDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('kk'),
    Locale('ru'),
  ];

  /// No description provided for @appName.
  ///
  /// In ru, this message translates to:
  /// **'Baibek Fighters'**
  String get appName;

  /// No description provided for @retry.
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get retry;

  /// No description provided for @nameRequired.
  ///
  /// In ru, this message translates to:
  /// **'Укажите имя'**
  String get nameRequired;

  /// No description provided for @cancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get save;

  /// No description provided for @done.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get done;

  /// No description provided for @next.
  ///
  /// In ru, this message translates to:
  /// **'Далее'**
  String get next;

  /// No description provided for @back.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get back;

  /// No description provided for @skip.
  ///
  /// In ru, this message translates to:
  /// **'Пропустить'**
  String get skip;

  /// No description provided for @delete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get delete;

  /// No description provided for @close.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get close;

  /// No description provided for @ok.
  ///
  /// In ru, this message translates to:
  /// **'Хорошо'**
  String get ok;

  /// No description provided for @yes.
  ///
  /// In ru, this message translates to:
  /// **'Да'**
  String get yes;

  /// No description provided for @send.
  ///
  /// In ru, this message translates to:
  /// **'Отправить'**
  String get send;

  /// No description provided for @add.
  ///
  /// In ru, this message translates to:
  /// **'Добавить'**
  String get add;

  /// No description provided for @all.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get all;

  /// No description provided for @today.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня'**
  String get today;

  /// No description provided for @tomorrow.
  ///
  /// In ru, this message translates to:
  /// **'Завтра'**
  String get tomorrow;

  /// No description provided for @errorGeneric.
  ///
  /// In ru, this message translates to:
  /// **'Что-то пошло не так. Попробуйте ещё раз.'**
  String get errorGeneric;

  /// No description provided for @errorNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Нет соединения с сервером'**
  String get errorNetwork;

  /// No description provided for @errOtpInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Неверный код'**
  String get errOtpInvalid;

  /// No description provided for @errPhoneInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Проверьте номер телефона'**
  String get errPhoneInvalid;

  /// No description provided for @errOtpTooOften.
  ///
  /// In ru, this message translates to:
  /// **'Код можно запросить раз в минуту'**
  String get errOtpTooOften;

  /// No description provided for @errNoMembership.
  ///
  /// In ru, this message translates to:
  /// **'Нужен действующий абонемент на эту секцию'**
  String get errNoMembership;

  /// No description provided for @errAlreadyBooked.
  ///
  /// In ru, this message translates to:
  /// **'Вы уже записаны на это занятие'**
  String get errAlreadyBooked;

  /// No description provided for @errClassCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Это занятие отменено'**
  String get errClassCancelled;

  /// No description provided for @errClassStarted.
  ///
  /// In ru, this message translates to:
  /// **'Занятие уже началось'**
  String get errClassStarted;

  /// No description provided for @errTooLate.
  ///
  /// In ru, this message translates to:
  /// **'Отменить запись уже нельзя — слишком поздно'**
  String get errTooLate;

  /// No description provided for @errReferralInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Этот код не подходит'**
  String get errReferralInvalid;

  /// No description provided for @errAlreadyRated.
  ///
  /// In ru, this message translates to:
  /// **'Вы уже оценили эту тренировку'**
  String get errAlreadyRated;

  /// No description provided for @errProviderUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Этот способ оплаты пока недоступен'**
  String get errProviderUnavailable;

  /// No description provided for @errMembershipInactive.
  ///
  /// In ru, this message translates to:
  /// **'Абонемент сейчас неактивен'**
  String get errMembershipInactive;

  /// No description provided for @errAlreadyCheckedIn.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня вы уже отмечены'**
  String get errAlreadyCheckedIn;

  /// No description provided for @navHome.
  ///
  /// In ru, this message translates to:
  /// **'Главная'**
  String get navHome;

  /// No description provided for @navSchedule.
  ///
  /// In ru, this message translates to:
  /// **'Занятия'**
  String get navSchedule;

  /// No description provided for @navAi.
  ///
  /// In ru, this message translates to:
  /// **'ИИ'**
  String get navAi;

  /// No description provided for @navQr.
  ///
  /// In ru, this message translates to:
  /// **'QR'**
  String get navQr;

  /// No description provided for @navProgress.
  ///
  /// In ru, this message translates to:
  /// **'Прогресс'**
  String get navProgress;

  /// No description provided for @navProfile.
  ///
  /// In ru, this message translates to:
  /// **'Профиль'**
  String get navProfile;

  /// No description provided for @loginTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вход в зал'**
  String get loginTitle;

  /// No description provided for @loginSub.
  ///
  /// In ru, this message translates to:
  /// **'Введите номер телефона — отправим код подтверждения'**
  String get loginSub;

  /// No description provided for @phoneLabel.
  ///
  /// In ru, this message translates to:
  /// **'Номер телефона'**
  String get phoneLabel;

  /// No description provided for @getCode.
  ///
  /// In ru, this message translates to:
  /// **'Получить код'**
  String get getCode;

  /// No description provided for @codeTitle.
  ///
  /// In ru, this message translates to:
  /// **'Введите код'**
  String get codeTitle;

  /// No description provided for @codeSentTo.
  ///
  /// In ru, this message translates to:
  /// **'Код отправлен на {phone}'**
  String codeSentTo(String phone);

  /// No description provided for @verify.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердить'**
  String get verify;

  /// No description provided for @resendIn.
  ///
  /// In ru, this message translates to:
  /// **'Отправить снова через {sec} с'**
  String resendIn(String sec);

  /// No description provided for @resend.
  ///
  /// In ru, this message translates to:
  /// **'Отправить код снова'**
  String get resend;

  /// No description provided for @changeNumber.
  ///
  /// In ru, this message translates to:
  /// **'Изменить номер'**
  String get changeNumber;

  /// No description provided for @referralOptional.
  ///
  /// In ru, this message translates to:
  /// **'Код друга (если есть)'**
  String get referralOptional;

  /// No description provided for @demoLoginHint.
  ///
  /// In ru, this message translates to:
  /// **'Демо-режим: любой номер, код 0000'**
  String get demoLoginHint;

  /// No description provided for @loginAgreement.
  ///
  /// In ru, this message translates to:
  /// **'Продолжая, вы соглашаетесь с условиями использования'**
  String get loginAgreement;

  /// No description provided for @onbWelcomeTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добро пожаловать в зал!'**
  String get onbWelcomeTitle;

  /// No description provided for @onbWelcomeSub.
  ///
  /// In ru, this message translates to:
  /// **'Расскажите немного о себе — подберём тренировки и тарифы. Это займёт минуту.'**
  String get onbWelcomeSub;

  /// No description provided for @onbNameTitle.
  ///
  /// In ru, this message translates to:
  /// **'Как вас зовут?'**
  String get onbNameTitle;

  /// No description provided for @onbNameHint.
  ///
  /// In ru, this message translates to:
  /// **'Имя и фамилия'**
  String get onbNameHint;

  /// No description provided for @onbPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Добавить фото'**
  String get onbPhoto;

  /// No description provided for @onbBirthTitle.
  ///
  /// In ru, this message translates to:
  /// **'Когда вы родились?'**
  String get onbBirthTitle;

  /// No description provided for @onbGender.
  ///
  /// In ru, this message translates to:
  /// **'Пол'**
  String get onbGender;

  /// No description provided for @genderM.
  ///
  /// In ru, this message translates to:
  /// **'Мужской'**
  String get genderM;

  /// No description provided for @genderF.
  ///
  /// In ru, this message translates to:
  /// **'Женский'**
  String get genderF;

  /// No description provided for @onbBodyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Рост и вес'**
  String get onbBodyTitle;

  /// No description provided for @height.
  ///
  /// In ru, this message translates to:
  /// **'Рост, см'**
  String get height;

  /// No description provided for @weight.
  ///
  /// In ru, this message translates to:
  /// **'Вес, кг'**
  String get weight;

  /// No description provided for @onbExpTitle.
  ///
  /// In ru, this message translates to:
  /// **'Ваш опыт'**
  String get onbExpTitle;

  /// No description provided for @expNewbie.
  ///
  /// In ru, this message translates to:
  /// **'Новичок'**
  String get expNewbie;

  /// No description provided for @exp1_3.
  ///
  /// In ru, this message translates to:
  /// **'1–3 года'**
  String get exp1_3;

  /// No description provided for @exp3plus.
  ///
  /// In ru, this message translates to:
  /// **'Более 3 лет'**
  String get exp3plus;

  /// No description provided for @expPro.
  ///
  /// In ru, this message translates to:
  /// **'Выступаю на турнирах'**
  String get expPro;

  /// No description provided for @onbGoalTitle.
  ///
  /// In ru, this message translates to:
  /// **'Ваша цель'**
  String get onbGoalTitle;

  /// No description provided for @goalLose.
  ///
  /// In ru, this message translates to:
  /// **'Похудеть'**
  String get goalLose;

  /// No description provided for @goalFit.
  ///
  /// In ru, this message translates to:
  /// **'Набрать форму'**
  String get goalFit;

  /// No description provided for @goalLearn.
  ///
  /// In ru, this message translates to:
  /// **'Научиться драться'**
  String get goalLearn;

  /// No description provided for @goalCompete.
  ///
  /// In ru, this message translates to:
  /// **'Соревнования'**
  String get goalCompete;

  /// No description provided for @onbSectionsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Что интересно?'**
  String get onbSectionsTitle;

  /// No description provided for @onbSectionsSub.
  ///
  /// In ru, this message translates to:
  /// **'Выберите одну или несколько секций'**
  String get onbSectionsSub;

  /// No description provided for @onbFinishTitle.
  ///
  /// In ru, this message translates to:
  /// **'Всё готово!'**
  String get onbFinishTitle;

  /// No description provided for @onbFinishSub.
  ///
  /// In ru, this message translates to:
  /// **'Профиль создан. Покажите QR на входе — и вперёд на тренировку.'**
  String get onbFinishSub;

  /// No description provided for @letsGo.
  ///
  /// In ru, this message translates to:
  /// **'Поехали!'**
  String get letsGo;

  /// No description provided for @stepOf.
  ///
  /// In ru, this message translates to:
  /// **'Шаг {a} из {b}'**
  String stepOf(String a, String b);

  /// No description provided for @pickDate.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать дату'**
  String get pickDate;

  /// No description provided for @notSet.
  ///
  /// In ru, this message translates to:
  /// **'Не указано'**
  String get notSet;

  /// No description provided for @hello.
  ///
  /// In ru, this message translates to:
  /// **'Привет, {name}!'**
  String hello(String name);

  /// No description provided for @helloNoName.
  ///
  /// In ru, this message translates to:
  /// **'Привет!'**
  String get helloNoName;

  /// No description provided for @membershipCard.
  ///
  /// In ru, this message translates to:
  /// **'Абонемент'**
  String get membershipCard;

  /// No description provided for @visitsOfTotal.
  ///
  /// In ru, this message translates to:
  /// **'из {total}'**
  String visitsOfTotal(String total);

  /// No description provided for @visitsLeftN.
  ///
  /// In ru, this message translates to:
  /// **'{n, plural, one{Остался {n} визит} few{Осталось {n} визита} many{Осталось {n} визитов} other{Осталось {n} визитов}}'**
  String visitsLeftN(int n);

  /// No description provided for @unlimited.
  ///
  /// In ru, this message translates to:
  /// **'Безлимит'**
  String get unlimited;

  /// No description provided for @validUntil.
  ///
  /// In ru, this message translates to:
  /// **'до {date}'**
  String validUntil(String date);

  /// No description provided for @daysLeftN.
  ///
  /// In ru, this message translates to:
  /// **'{n, plural, one{остался {n} день} few{осталось {n} дня} many{осталось {n} дней} other{осталось {n} дней}}'**
  String daysLeftN(int n);

  /// No description provided for @statusActive.
  ///
  /// In ru, this message translates to:
  /// **'Активен'**
  String get statusActive;

  /// No description provided for @statusExpired.
  ///
  /// In ru, this message translates to:
  /// **'Истёк'**
  String get statusExpired;

  /// No description provided for @statusExhausted.
  ///
  /// In ru, this message translates to:
  /// **'Посещения закончились'**
  String get statusExhausted;

  /// No description provided for @statusClosed.
  ///
  /// In ru, this message translates to:
  /// **'Закрыт'**
  String get statusClosed;

  /// No description provided for @noMembership.
  ///
  /// In ru, this message translates to:
  /// **'Нет абонемента'**
  String get noMembership;

  /// No description provided for @noMembershipSub.
  ///
  /// In ru, this message translates to:
  /// **'Выберите тариф и приходите на тренировку'**
  String get noMembershipSub;

  /// No description provided for @buyMembership.
  ///
  /// In ru, this message translates to:
  /// **'Купить абонемент'**
  String get buyMembership;

  /// No description provided for @renew.
  ///
  /// In ru, this message translates to:
  /// **'Продлить'**
  String get renew;

  /// No description provided for @myQr.
  ///
  /// In ru, this message translates to:
  /// **'Мой QR'**
  String get myQr;

  /// No description provided for @streak.
  ///
  /// In ru, this message translates to:
  /// **'Стрик'**
  String get streak;

  /// No description provided for @streakCaption.
  ///
  /// In ru, this message translates to:
  /// **'тренировок подряд'**
  String get streakCaption;

  /// No description provided for @streakBest.
  ///
  /// In ru, this message translates to:
  /// **'Рекорд: {n}'**
  String streakBest(String n);

  /// No description provided for @weekStreak.
  ///
  /// In ru, this message translates to:
  /// **'Недель подряд: {n}'**
  String weekStreak(String n);

  /// No description provided for @thisWeek.
  ///
  /// In ru, this message translates to:
  /// **'Эта неделя'**
  String get thisWeek;

  /// No description provided for @nextClass.
  ///
  /// In ru, this message translates to:
  /// **'Ближайшая тренировка'**
  String get nextClass;

  /// No description provided for @noNextClass.
  ///
  /// In ru, this message translates to:
  /// **'Ближайших занятий пока нет'**
  String get noNextClass;

  /// No description provided for @inHoursMin.
  ///
  /// In ru, this message translates to:
  /// **'через {h} ч {m} мин'**
  String inHoursMin(String h, String m);

  /// No description provided for @inMin.
  ///
  /// In ru, this message translates to:
  /// **'через {m} мин'**
  String inMin(String m);

  /// No description provided for @startingNow.
  ///
  /// In ru, this message translates to:
  /// **'уже начинается'**
  String get startingNow;

  /// No description provided for @news.
  ///
  /// In ru, this message translates to:
  /// **'Новости зала'**
  String get news;

  /// No description provided for @roundTimer.
  ///
  /// In ru, this message translates to:
  /// **'Таймер раундов'**
  String get roundTimer;

  /// No description provided for @roundTimerSub.
  ///
  /// In ru, this message translates to:
  /// **'Бокс, ММА, табата — работает без интернета'**
  String get roundTimerSub;

  /// No description provided for @notifications.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления'**
  String get notifications;

  /// No description provided for @totalVisits.
  ///
  /// In ru, this message translates to:
  /// **'Всего тренировок'**
  String get totalVisits;

  /// No description provided for @seeAchievements.
  ///
  /// In ru, this message translates to:
  /// **'Смотреть ачивки'**
  String get seeAchievements;

  /// No description provided for @switchProfile.
  ///
  /// In ru, this message translates to:
  /// **'Профиль'**
  String get switchProfile;

  /// No description provided for @childBadge.
  ///
  /// In ru, this message translates to:
  /// **'Ребёнок'**
  String get childBadge;

  /// No description provided for @qrTitle.
  ///
  /// In ru, this message translates to:
  /// **'Мой QR-код'**
  String get qrTitle;

  /// No description provided for @qrSub.
  ///
  /// In ru, this message translates to:
  /// **'Покажите код администратору на входе'**
  String get qrSub;

  /// No description provided for @qrExpiresIn.
  ///
  /// In ru, this message translates to:
  /// **'Обновится через {sec} с'**
  String qrExpiresIn(String sec);

  /// No description provided for @qrUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось получить QR'**
  String get qrUnavailable;

  /// No description provided for @qrDemoHint.
  ///
  /// In ru, this message translates to:
  /// **'Демо: удерживайте QR — имитация скана'**
  String get qrDemoHint;

  /// No description provided for @qrLive.
  ///
  /// In ru, this message translates to:
  /// **'Код обновляется — скриншот не сработает'**
  String get qrLive;

  /// No description provided for @checkedIn.
  ///
  /// In ru, this message translates to:
  /// **'Засчитано!'**
  String get checkedIn;

  /// No description provided for @checkedInSub.
  ///
  /// In ru, this message translates to:
  /// **'Хорошей тренировки, боец'**
  String get checkedInSub;

  /// No description provided for @ringLeft.
  ///
  /// In ru, this message translates to:
  /// **'Осталось в абонементе: {n}'**
  String ringLeft(String n);

  /// No description provided for @streakNow.
  ///
  /// In ru, this message translates to:
  /// **'Стрик: {n}'**
  String streakNow(String n);

  /// No description provided for @scheduleTitle.
  ///
  /// In ru, this message translates to:
  /// **'Расписание'**
  String get scheduleTitle;

  /// No description provided for @allSections.
  ///
  /// In ru, this message translates to:
  /// **'Все секции'**
  String get allSections;

  /// No description provided for @allTrainers.
  ///
  /// In ru, this message translates to:
  /// **'Все тренеры'**
  String get allTrainers;

  /// No description provided for @filters.
  ///
  /// In ru, this message translates to:
  /// **'Фильтры'**
  String get filters;

  /// No description provided for @noClasses.
  ///
  /// In ru, this message translates to:
  /// **'В этот день занятий нет'**
  String get noClasses;

  /// No description provided for @spotsFree.
  ///
  /// In ru, this message translates to:
  /// **'Свободно {free} из {total}'**
  String spotsFree(String free, String total);

  /// No description provided for @spotsFull.
  ///
  /// In ru, this message translates to:
  /// **'Мест нет'**
  String get spotsFull;

  /// No description provided for @openAccess.
  ///
  /// In ru, this message translates to:
  /// **'Без записи'**
  String get openAccess;

  /// No description provided for @book.
  ///
  /// In ru, this message translates to:
  /// **'Записаться'**
  String get book;

  /// No description provided for @joinWaitlist.
  ///
  /// In ru, this message translates to:
  /// **'В лист ожидания'**
  String get joinWaitlist;

  /// No description provided for @cancelBooking.
  ///
  /// In ru, this message translates to:
  /// **'Отменить запись'**
  String get cancelBooking;

  /// No description provided for @youBooked.
  ///
  /// In ru, this message translates to:
  /// **'Вы записаны'**
  String get youBooked;

  /// No description provided for @onWaitlist.
  ///
  /// In ru, this message translates to:
  /// **'В листе ожидания'**
  String get onWaitlist;

  /// No description provided for @bookedOk.
  ///
  /// In ru, this message translates to:
  /// **'Вы записаны на занятие'**
  String get bookedOk;

  /// No description provided for @waitlistOk.
  ///
  /// In ru, this message translates to:
  /// **'Мест нет — вы в листе ожидания. Сообщим, когда освободится место'**
  String get waitlistOk;

  /// No description provided for @bookingCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Запись отменена'**
  String get bookingCancelled;

  /// No description provided for @classCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Занятие отменено'**
  String get classCancelled;

  /// No description provided for @trainerLabel.
  ///
  /// In ru, this message translates to:
  /// **'Тренер'**
  String get trainerLabel;

  /// No description provided for @roomLabel.
  ///
  /// In ru, this message translates to:
  /// **'Зал'**
  String get roomLabel;

  /// No description provided for @cancelNote.
  ///
  /// In ru, this message translates to:
  /// **'Отмена записи — не позднее чем за {hours} ч до начала'**
  String cancelNote(String hours);

  /// No description provided for @bookingNotRequired.
  ///
  /// In ru, this message translates to:
  /// **'Запись не нужна — просто приходите'**
  String get bookingNotRequired;

  /// No description provided for @myBookings.
  ///
  /// In ru, this message translates to:
  /// **'Мои записи'**
  String get myBookings;

  /// No description provided for @noBookings.
  ///
  /// In ru, this message translates to:
  /// **'Записей пока нет'**
  String get noBookings;

  /// No description provided for @prevWeek.
  ///
  /// In ru, this message translates to:
  /// **'Предыдущая неделя'**
  String get prevWeek;

  /// No description provided for @nextWeek.
  ///
  /// In ru, this message translates to:
  /// **'Следующая неделя'**
  String get nextWeek;

  /// No description provided for @plansTitle.
  ///
  /// In ru, this message translates to:
  /// **'Тарифы'**
  String get plansTitle;

  /// No description provided for @visitsN.
  ///
  /// In ru, this message translates to:
  /// **'{n, plural, one{{n} занятие} few{{n} занятия} many{{n} занятий} other{{n} занятий}}'**
  String visitsN(int n);

  /// No description provided for @daysN.
  ///
  /// In ru, this message translates to:
  /// **'{n, plural, one{{n} день} few{{n} дня} many{{n} дней} other{{n} дней}}'**
  String daysN(int n);

  /// No description provided for @durationValid.
  ///
  /// In ru, this message translates to:
  /// **'Срок: {days}'**
  String durationValid(String days);

  /// No description provided for @buyNow.
  ///
  /// In ru, this message translates to:
  /// **'Купить'**
  String get buyNow;

  /// No description provided for @comboBadge.
  ///
  /// In ru, this message translates to:
  /// **'Комбо'**
  String get comboBadge;

  /// No description provided for @unlimitedBadge.
  ///
  /// In ru, this message translates to:
  /// **'Безлимит'**
  String get unlimitedBadge;

  /// No description provided for @checkoutTitle.
  ///
  /// In ru, this message translates to:
  /// **'Оплата'**
  String get checkoutTitle;

  /// No description provided for @forProfile.
  ///
  /// In ru, this message translates to:
  /// **'Для кого'**
  String get forProfile;

  /// No description provided for @discountApplied.
  ///
  /// In ru, this message translates to:
  /// **'Скидка друга −{percent}%'**
  String discountApplied(String percent);

  /// No description provided for @payTotal.
  ///
  /// In ru, this message translates to:
  /// **'К оплате'**
  String get payTotal;

  /// No description provided for @payWith.
  ///
  /// In ru, this message translates to:
  /// **'Оплатить {amount}'**
  String payWith(String amount);

  /// No description provided for @payMethodDemo.
  ///
  /// In ru, this message translates to:
  /// **'Kaspi Pay (демо-имитация)'**
  String get payMethodDemo;

  /// No description provided for @payMethodMock.
  ///
  /// In ru, this message translates to:
  /// **'Онлайн-оплата'**
  String get payMethodMock;

  /// No description provided for @payCashHint.
  ///
  /// In ru, this message translates to:
  /// **'Наличными или переводом можно оплатить у администратора'**
  String get payCashHint;

  /// No description provided for @paying.
  ///
  /// In ru, this message translates to:
  /// **'Проводим оплату…'**
  String get paying;

  /// No description provided for @paySuccess.
  ///
  /// In ru, this message translates to:
  /// **'Оплата прошла!'**
  String get paySuccess;

  /// No description provided for @paySuccessSub.
  ///
  /// In ru, this message translates to:
  /// **'Абонемент уже активен — можно на тренировку'**
  String get paySuccessSub;

  /// No description provided for @myMemberships.
  ///
  /// In ru, this message translates to:
  /// **'Мои абонементы'**
  String get myMemberships;

  /// No description provided for @noMemberships.
  ///
  /// In ru, this message translates to:
  /// **'Абонементов пока нет'**
  String get noMemberships;

  /// No description provided for @startsOn.
  ///
  /// In ru, this message translates to:
  /// **'Начало'**
  String get startsOn;

  /// No description provided for @endsOn.
  ///
  /// In ru, this message translates to:
  /// **'Окончание'**
  String get endsOn;

  /// No description provided for @afterFirstVisit.
  ///
  /// In ru, this message translates to:
  /// **'после первого посещения'**
  String get afterFirstVisit;

  /// No description provided for @historyTitle.
  ///
  /// In ru, this message translates to:
  /// **'История'**
  String get historyTitle;

  /// No description provided for @tabVisits.
  ///
  /// In ru, this message translates to:
  /// **'Посещения'**
  String get tabVisits;

  /// No description provided for @tabPayments.
  ///
  /// In ru, this message translates to:
  /// **'Оплаты'**
  String get tabPayments;

  /// No description provided for @noVisits.
  ///
  /// In ru, this message translates to:
  /// **'Посещений пока нет'**
  String get noVisits;

  /// No description provided for @noPayments.
  ///
  /// In ru, this message translates to:
  /// **'Оплат пока нет'**
  String get noPayments;

  /// No description provided for @paymentPaid.
  ///
  /// In ru, this message translates to:
  /// **'Оплачено'**
  String get paymentPaid;

  /// No description provided for @paymentPending.
  ///
  /// In ru, this message translates to:
  /// **'Ожидает оплаты'**
  String get paymentPending;

  /// No description provided for @paymentFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не прошла'**
  String get paymentFailed;

  /// No description provided for @methodCash.
  ///
  /// In ru, this message translates to:
  /// **'Наличные'**
  String get methodCash;

  /// No description provided for @methodTransfer.
  ///
  /// In ru, this message translates to:
  /// **'Перевод'**
  String get methodTransfer;

  /// No description provided for @methodKaspi.
  ///
  /// In ru, this message translates to:
  /// **'Kaspi'**
  String get methodKaspi;

  /// No description provided for @methodOnline.
  ///
  /// In ru, this message translates to:
  /// **'Онлайн'**
  String get methodOnline;

  /// No description provided for @visitsTotalN.
  ///
  /// In ru, this message translates to:
  /// **'Всего: {n}'**
  String visitsTotalN(String n);

  /// No description provided for @rateClass.
  ///
  /// In ru, this message translates to:
  /// **'Оцените тренировку'**
  String get rateClass;

  /// No description provided for @rateSub.
  ///
  /// In ru, this message translates to:
  /// **'Тренер увидит вашу оценку'**
  String get rateSub;

  /// No description provided for @commentHint.
  ///
  /// In ru, this message translates to:
  /// **'Комментарий (необязательно)'**
  String get commentHint;

  /// No description provided for @rateThanks.
  ///
  /// In ru, this message translates to:
  /// **'Спасибо за оценку!'**
  String get rateThanks;

  /// No description provided for @rateLater.
  ///
  /// In ru, this message translates to:
  /// **'Позже'**
  String get rateLater;

  /// No description provided for @notifTitle.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления'**
  String get notifTitle;

  /// No description provided for @markAllRead.
  ///
  /// In ru, this message translates to:
  /// **'Прочитать все'**
  String get markAllRead;

  /// No description provided for @noNotifs.
  ///
  /// In ru, this message translates to:
  /// **'Уведомлений пока нет'**
  String get noNotifs;

  /// No description provided for @noNotifsSub.
  ///
  /// In ru, this message translates to:
  /// **'Здесь появятся напоминания о тренировках и новости зала'**
  String get noNotifsSub;

  /// No description provided for @achTitle.
  ///
  /// In ru, this message translates to:
  /// **'Достижения'**
  String get achTitle;

  /// No description provided for @tabAchievements.
  ///
  /// In ru, this message translates to:
  /// **'Ачивки'**
  String get tabAchievements;

  /// No description provided for @tabLeaderboard.
  ///
  /// In ru, this message translates to:
  /// **'Рейтинг'**
  String get tabLeaderboard;

  /// No description provided for @earnedOfTotal.
  ///
  /// In ru, this message translates to:
  /// **'Получено {a} из {b}'**
  String earnedOfTotal(String a, String b);

  /// No description provided for @achLocked.
  ///
  /// In ru, this message translates to:
  /// **'Ещё не получено'**
  String get achLocked;

  /// No description provided for @achEarnedOn.
  ///
  /// In ru, this message translates to:
  /// **'Получено {date}'**
  String achEarnedOn(String date);

  /// No description provided for @leaderboardTitle.
  ///
  /// In ru, this message translates to:
  /// **'Лидерборд'**
  String get leaderboardTitle;

  /// No description provided for @leaderboardMonth.
  ///
  /// In ru, this message translates to:
  /// **'Посещаемость за {month}'**
  String leaderboardMonth(String month);

  /// No description provided for @yourPlace.
  ///
  /// In ru, this message translates to:
  /// **'Ваше место: {rank}'**
  String yourPlace(String rank);

  /// No description provided for @hideFromBoard.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть меня из рейтинга'**
  String get hideFromBoard;

  /// No description provided for @hiddenNote.
  ///
  /// In ru, this message translates to:
  /// **'Вы скрыты из рейтинга — другие вас не видят'**
  String get hiddenNote;

  /// No description provided for @visitsShort.
  ///
  /// In ru, this message translates to:
  /// **'{n} посещ.'**
  String visitsShort(String n);

  /// No description provided for @youLabel.
  ///
  /// In ru, this message translates to:
  /// **'Вы'**
  String get youLabel;

  /// No description provided for @newAchievement.
  ///
  /// In ru, this message translates to:
  /// **'Новая ачивка!'**
  String get newAchievement;

  /// No description provided for @progressTitle.
  ///
  /// In ru, this message translates to:
  /// **'Прогресс'**
  String get progressTitle;

  /// No description provided for @weightTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вес'**
  String get weightTitle;

  /// No description provided for @currentWeight.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас'**
  String get currentWeight;

  /// No description provided for @weightChange.
  ///
  /// In ru, this message translates to:
  /// **'Изменение'**
  String get weightChange;

  /// No description provided for @addWeight.
  ///
  /// In ru, this message translates to:
  /// **'Записать вес'**
  String get addWeight;

  /// No description provided for @weightKgLabel.
  ///
  /// In ru, this message translates to:
  /// **'Вес, кг'**
  String get weightKgLabel;

  /// No description provided for @measurements.
  ///
  /// In ru, this message translates to:
  /// **'Замеры, см'**
  String get measurements;

  /// No description provided for @chest.
  ///
  /// In ru, this message translates to:
  /// **'Грудь'**
  String get chest;

  /// No description provided for @waist.
  ///
  /// In ru, this message translates to:
  /// **'Талия'**
  String get waist;

  /// No description provided for @hips.
  ///
  /// In ru, this message translates to:
  /// **'Бёдра'**
  String get hips;

  /// No description provided for @noteLabel.
  ///
  /// In ru, this message translates to:
  /// **'Заметка'**
  String get noteLabel;

  /// No description provided for @savedOk.
  ///
  /// In ru, this message translates to:
  /// **'Сохранено'**
  String get savedOk;

  /// No description provided for @chartEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Запишите вес — здесь появится график'**
  String get chartEmpty;

  /// No description provided for @goalTitle.
  ///
  /// In ru, this message translates to:
  /// **'Цель к турниру'**
  String get goalTitle;

  /// No description provided for @targetWeight.
  ///
  /// In ru, this message translates to:
  /// **'Целевой вес, кг'**
  String get targetWeight;

  /// No description provided for @targetDate.
  ///
  /// In ru, this message translates to:
  /// **'К какой дате'**
  String get targetDate;

  /// No description provided for @weightClass.
  ///
  /// In ru, this message translates to:
  /// **'Весовая категория'**
  String get weightClass;

  /// No description provided for @setGoal.
  ///
  /// In ru, this message translates to:
  /// **'Поставить цель'**
  String get setGoal;

  /// No description provided for @editGoal.
  ///
  /// In ru, this message translates to:
  /// **'Изменить цель'**
  String get editGoal;

  /// No description provided for @goalDisclaimer.
  ///
  /// In ru, this message translates to:
  /// **'Безопасный темп — до 1 кг в неделю. План сгонки веса обсуждайте с тренером.'**
  String get goalDisclaimer;

  /// No description provided for @goalLeft.
  ///
  /// In ru, this message translates to:
  /// **'До цели: {kg} кг'**
  String goalLeft(String kg);

  /// No description provided for @goalReached.
  ///
  /// In ru, this message translates to:
  /// **'Цель достигнута!'**
  String get goalReached;

  /// No description provided for @goalDaysLeft.
  ///
  /// In ru, this message translates to:
  /// **'{n, plural, one{остался {n} день} few{осталось {n} дня} many{осталось {n} дней} other{осталось {n} дней}}'**
  String goalDaysLeft(int n);

  /// No description provided for @noGoal.
  ///
  /// In ru, this message translates to:
  /// **'Поставьте целевой вес и дату турнира — мы нарисуем путь'**
  String get noGoal;

  /// No description provided for @photosTitle.
  ///
  /// In ru, this message translates to:
  /// **'Фото до / после'**
  String get photosTitle;

  /// No description provided for @photoPrivate.
  ///
  /// In ru, this message translates to:
  /// **'Видны только вам и хранятся на этом устройстве'**
  String get photoPrivate;

  /// No description provided for @photoBefore.
  ///
  /// In ru, this message translates to:
  /// **'До'**
  String get photoBefore;

  /// No description provided for @photoAfter.
  ///
  /// In ru, this message translates to:
  /// **'После'**
  String get photoAfter;

  /// No description provided for @addPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Добавить фото'**
  String get addPhoto;

  /// No description provided for @fromCamera.
  ///
  /// In ru, this message translates to:
  /// **'Снять на камеру'**
  String get fromCamera;

  /// No description provided for @fromGallery.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать из галереи'**
  String get fromGallery;

  /// No description provided for @noPhotos.
  ///
  /// In ru, this message translates to:
  /// **'Фото пока нет'**
  String get noPhotos;

  /// No description provided for @deletePhotoQ.
  ///
  /// In ru, this message translates to:
  /// **'Удалить фото?'**
  String get deletePhotoQ;

  /// No description provided for @bodyMeasurements.
  ///
  /// In ru, this message translates to:
  /// **'Последние замеры'**
  String get bodyMeasurements;

  /// No description provided for @timerTitle.
  ///
  /// In ru, this message translates to:
  /// **'Таймер раундов'**
  String get timerTitle;

  /// No description provided for @presetBox.
  ///
  /// In ru, this message translates to:
  /// **'Бокс 3×3'**
  String get presetBox;

  /// No description provided for @presetMma.
  ///
  /// In ru, this message translates to:
  /// **'ММА 3×5'**
  String get presetMma;

  /// No description provided for @presetSparring.
  ///
  /// In ru, this message translates to:
  /// **'Спарринг 6×3'**
  String get presetSparring;

  /// No description provided for @presetTabata.
  ///
  /// In ru, this message translates to:
  /// **'Табата'**
  String get presetTabata;

  /// No description provided for @presetCustom.
  ///
  /// In ru, this message translates to:
  /// **'Свой'**
  String get presetCustom;

  /// No description provided for @timerPrepare.
  ///
  /// In ru, this message translates to:
  /// **'Подготовка'**
  String get timerPrepare;

  /// No description provided for @timerWork.
  ///
  /// In ru, this message translates to:
  /// **'Раунд'**
  String get timerWork;

  /// No description provided for @timerRest.
  ///
  /// In ru, this message translates to:
  /// **'Отдых'**
  String get timerRest;

  /// No description provided for @timerRounds.
  ///
  /// In ru, this message translates to:
  /// **'Раундов'**
  String get timerRounds;

  /// No description provided for @roundOfTotal.
  ///
  /// In ru, this message translates to:
  /// **'Раунд {n} из {total}'**
  String roundOfTotal(String n, String total);

  /// No description provided for @timerStart.
  ///
  /// In ru, this message translates to:
  /// **'Старт'**
  String get timerStart;

  /// No description provided for @timerPause.
  ///
  /// In ru, this message translates to:
  /// **'Пауза'**
  String get timerPause;

  /// No description provided for @timerResume.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить'**
  String get timerResume;

  /// No description provided for @timerReset.
  ///
  /// In ru, this message translates to:
  /// **'Сброс'**
  String get timerReset;

  /// No description provided for @timerReady.
  ///
  /// In ru, this message translates to:
  /// **'Приготовьтесь'**
  String get timerReady;

  /// No description provided for @timerFinished.
  ///
  /// In ru, this message translates to:
  /// **'Тренировка окончена!'**
  String get timerFinished;

  /// No description provided for @timerTotal.
  ///
  /// In ru, this message translates to:
  /// **'Всего {time}'**
  String timerTotal(String time);

  /// No description provided for @timerSound.
  ///
  /// In ru, this message translates to:
  /// **'Звук гонга'**
  String get timerSound;

  /// No description provided for @timerVibration.
  ///
  /// In ru, this message translates to:
  /// **'Вибрация'**
  String get timerVibration;

  /// No description provided for @timerKeepScreen.
  ///
  /// In ru, this message translates to:
  /// **'Экран не гаснет во время таймера'**
  String get timerKeepScreen;

  /// No description provided for @secShort.
  ///
  /// In ru, this message translates to:
  /// **'с'**
  String get secShort;

  /// No description provided for @minShort.
  ///
  /// In ru, this message translates to:
  /// **'мин'**
  String get minShort;

  /// No description provided for @trainersTitle.
  ///
  /// In ru, this message translates to:
  /// **'Тренеры'**
  String get trainersTitle;

  /// No description provided for @regaliaLabel.
  ///
  /// In ru, this message translates to:
  /// **'Регалии'**
  String get regaliaLabel;

  /// No description provided for @trainerSections.
  ///
  /// In ru, this message translates to:
  /// **'Ведёт секции'**
  String get trainerSections;

  /// No description provided for @trialTitle.
  ///
  /// In ru, this message translates to:
  /// **'Пробное занятие'**
  String get trialTitle;

  /// No description provided for @trialSub.
  ///
  /// In ru, this message translates to:
  /// **'Оставьте заявку — администратор свяжется с вами и подберёт время'**
  String get trialSub;

  /// No description provided for @trialName.
  ///
  /// In ru, this message translates to:
  /// **'Имя'**
  String get trialName;

  /// No description provided for @trialSection.
  ///
  /// In ru, this message translates to:
  /// **'Секция'**
  String get trialSection;

  /// No description provided for @trialComment.
  ///
  /// In ru, this message translates to:
  /// **'Комментарий'**
  String get trialComment;

  /// No description provided for @trialSent.
  ///
  /// In ru, this message translates to:
  /// **'Заявка отправлена!'**
  String get trialSent;

  /// No description provided for @trialSentSub.
  ///
  /// In ru, this message translates to:
  /// **'Администратор скоро свяжется с вами'**
  String get trialSentSub;

  /// No description provided for @referralTitle.
  ///
  /// In ru, this message translates to:
  /// **'Приведи друга'**
  String get referralTitle;

  /// No description provided for @referralSub.
  ///
  /// In ru, this message translates to:
  /// **'Другу — скидка {percent}% на первый абонемент, вам — +{bonus} посещения после его покупки'**
  String referralSub(String percent, String bonus);

  /// No description provided for @yourCode.
  ///
  /// In ru, this message translates to:
  /// **'Ваш код'**
  String get yourCode;

  /// No description provided for @copyCode.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать код'**
  String get copyCode;

  /// No description provided for @codeCopied.
  ///
  /// In ru, this message translates to:
  /// **'Код скопирован'**
  String get codeCopied;

  /// No description provided for @invitedN.
  ///
  /// In ru, this message translates to:
  /// **'Приглашено'**
  String get invitedN;

  /// No description provided for @rewardedN.
  ///
  /// In ru, this message translates to:
  /// **'Купили абонемент'**
  String get rewardedN;

  /// No description provided for @bonusEarned.
  ///
  /// In ru, this message translates to:
  /// **'Бонусных посещений'**
  String get bonusEarned;

  /// No description provided for @haveFriendCode.
  ///
  /// In ru, this message translates to:
  /// **'Есть код друга?'**
  String get haveFriendCode;

  /// No description provided for @applyCode.
  ///
  /// In ru, this message translates to:
  /// **'Применить'**
  String get applyCode;

  /// No description provided for @codeApplied.
  ///
  /// In ru, this message translates to:
  /// **'Код применён: скидка {percent}% на первую покупку'**
  String codeApplied(String percent);

  /// No description provided for @codeAlreadyApplied.
  ///
  /// In ru, this message translates to:
  /// **'Код друга уже применён'**
  String get codeAlreadyApplied;

  /// No description provided for @shareText.
  ///
  /// In ru, this message translates to:
  /// **'Приходи тренироваться в Baibek Fighters! Мой код: {code}'**
  String shareText(String code);

  /// No description provided for @profileTitle.
  ///
  /// In ru, this message translates to:
  /// **'Профиль'**
  String get profileTitle;

  /// No description provided for @editProfile.
  ///
  /// In ru, this message translates to:
  /// **'Редактировать'**
  String get editProfile;

  /// No description provided for @personalData.
  ///
  /// In ru, this message translates to:
  /// **'Мои данные'**
  String get personalData;

  /// No description provided for @childrenTitle.
  ///
  /// In ru, this message translates to:
  /// **'Дети'**
  String get childrenTitle;

  /// No description provided for @addChild.
  ///
  /// In ru, this message translates to:
  /// **'Добавить ребёнка'**
  String get addChild;

  /// No description provided for @childName.
  ///
  /// In ru, this message translates to:
  /// **'Имя ребёнка'**
  String get childName;

  /// No description provided for @birthDate.
  ///
  /// In ru, this message translates to:
  /// **'Дата рождения'**
  String get birthDate;

  /// No description provided for @deleteChildQ.
  ///
  /// In ru, this message translates to:
  /// **'Удалить профиль ребёнка?'**
  String get deleteChildQ;

  /// No description provided for @deleteChildSub.
  ///
  /// In ru, this message translates to:
  /// **'История посещений и абонементы ребёнка будут потеряны.'**
  String get deleteChildSub;

  /// No description provided for @languageLabel.
  ///
  /// In ru, this message translates to:
  /// **'Язык'**
  String get languageLabel;

  /// No description provided for @langRu.
  ///
  /// In ru, this message translates to:
  /// **'Русский'**
  String get langRu;

  /// No description provided for @langKk.
  ///
  /// In ru, this message translates to:
  /// **'Қазақша'**
  String get langKk;

  /// No description provided for @pushNotifications.
  ///
  /// In ru, this message translates to:
  /// **'Пуш-уведомления'**
  String get pushNotifications;

  /// No description provided for @aboutGym.
  ///
  /// In ru, this message translates to:
  /// **'О зале'**
  String get aboutGym;

  /// No description provided for @contactsLabel.
  ///
  /// In ru, this message translates to:
  /// **'Контакты'**
  String get contactsLabel;

  /// No description provided for @logout.
  ///
  /// In ru, this message translates to:
  /// **'Выйти'**
  String get logout;

  /// No description provided for @logoutQ.
  ///
  /// In ru, this message translates to:
  /// **'Выйти из аккаунта?'**
  String get logoutQ;

  /// No description provided for @deleteAccount.
  ///
  /// In ru, this message translates to:
  /// **'Удалить аккаунт'**
  String get deleteAccount;

  /// No description provided for @deleteAccountQ.
  ///
  /// In ru, this message translates to:
  /// **'Удалить аккаунт навсегда?'**
  String get deleteAccountQ;

  /// No description provided for @deleteAccountBody.
  ///
  /// In ru, this message translates to:
  /// **'Все ваши данные, абонементы и история будут удалены без возможности восстановления.'**
  String get deleteAccountBody;

  /// No description provided for @appVersion.
  ///
  /// In ru, this message translates to:
  /// **'Версия {v}'**
  String appVersion(String v);

  /// No description provided for @demoMode.
  ///
  /// In ru, this message translates to:
  /// **'Демо-режим'**
  String get demoMode;

  /// No description provided for @menuMore.
  ///
  /// In ru, this message translates to:
  /// **'Ещё'**
  String get menuMore;

  /// No description provided for @sectionsLabel.
  ///
  /// In ru, this message translates to:
  /// **'Секции'**
  String get sectionsLabel;

  /// No description provided for @goalLabel.
  ///
  /// In ru, this message translates to:
  /// **'Цель'**
  String get goalLabel;

  /// No description provided for @experienceLabel.
  ///
  /// In ru, this message translates to:
  /// **'Опыт'**
  String get experienceLabel;

  /// No description provided for @changePhoto.
  ///
  /// In ru, this message translates to:
  /// **'Сменить фото'**
  String get changePhoto;

  /// No description provided for @profileSaved.
  ///
  /// In ru, this message translates to:
  /// **'Профиль сохранён'**
  String get profileSaved;

  /// No description provided for @pushUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Пуши подключаются вместе с Firebase'**
  String get pushUnavailable;

  /// No description provided for @moreSection.
  ///
  /// In ru, this message translates to:
  /// **'Ещё'**
  String get moreSection;

  /// No description provided for @kgShort.
  ///
  /// In ru, this message translates to:
  /// **'кг'**
  String get kgShort;

  /// No description provided for @assistantTitle.
  ///
  /// In ru, this message translates to:
  /// **'Помощник'**
  String get assistantTitle;

  /// No description provided for @aiCalToday.
  ///
  /// In ru, this message translates to:
  /// **'Калории сегодня'**
  String get aiCalToday;

  /// No description provided for @aiKcalOf.
  ///
  /// In ru, this message translates to:
  /// **'{eaten} из {norm} ккал'**
  String aiKcalOf(String eaten, String norm);

  /// No description provided for @aiKcalUnit.
  ///
  /// In ru, this message translates to:
  /// **'ккал'**
  String get aiKcalUnit;

  /// No description provided for @aiLeft.
  ///
  /// In ru, this message translates to:
  /// **'Осталось {n} ккал'**
  String aiLeft(String n);

  /// No description provided for @aiOver.
  ///
  /// In ru, this message translates to:
  /// **'Больше нормы на {n} ккал'**
  String aiOver(String n);

  /// No description provided for @aiSnap.
  ///
  /// In ru, this message translates to:
  /// **'Сфотографировать еду'**
  String get aiSnap;

  /// No description provided for @aiTabDiary.
  ///
  /// In ru, this message translates to:
  /// **'Дневник'**
  String get aiTabDiary;

  /// No description provided for @aiTabPlans.
  ///
  /// In ru, this message translates to:
  /// **'Планы'**
  String get aiTabPlans;

  /// No description provided for @aiTabChat.
  ///
  /// In ru, this message translates to:
  /// **'Чат'**
  String get aiTabChat;

  /// No description provided for @aiRequestsLeft.
  ///
  /// In ru, this message translates to:
  /// **'Запросов сегодня: {n}'**
  String aiRequestsLeft(String n);

  /// No description provided for @aiDisclaimerDefault.
  ///
  /// In ru, this message translates to:
  /// **'Советы ИИ носят справочный характер и не заменяют врача или тренера.'**
  String get aiDisclaimerDefault;

  /// No description provided for @aiProtein.
  ///
  /// In ru, this message translates to:
  /// **'Белки'**
  String get aiProtein;

  /// No description provided for @aiFat.
  ///
  /// In ru, this message translates to:
  /// **'Жиры'**
  String get aiFat;

  /// No description provided for @aiCarbs.
  ///
  /// In ru, this message translates to:
  /// **'Углеводы'**
  String get aiCarbs;

  /// No description provided for @aiProteinShort.
  ///
  /// In ru, this message translates to:
  /// **'Б'**
  String get aiProteinShort;

  /// No description provided for @aiFatShort.
  ///
  /// In ru, this message translates to:
  /// **'Ж'**
  String get aiFatShort;

  /// No description provided for @aiCarbsShort.
  ///
  /// In ru, this message translates to:
  /// **'У'**
  String get aiCarbsShort;

  /// No description provided for @mealBreakfast.
  ///
  /// In ru, this message translates to:
  /// **'Завтрак'**
  String get mealBreakfast;

  /// No description provided for @mealLunch.
  ///
  /// In ru, this message translates to:
  /// **'Обед'**
  String get mealLunch;

  /// No description provided for @mealDinner.
  ///
  /// In ru, this message translates to:
  /// **'Ужин'**
  String get mealDinner;

  /// No description provided for @mealSnack.
  ///
  /// In ru, this message translates to:
  /// **'Перекус'**
  String get mealSnack;

  /// No description provided for @aiNoFood.
  ///
  /// In ru, this message translates to:
  /// **'Пока ничего не добавлено'**
  String get aiNoFood;

  /// No description provided for @aiAddManual.
  ///
  /// In ru, this message translates to:
  /// **'Добавить вручную'**
  String get aiAddManual;

  /// No description provided for @aiProfileIncomplete.
  ///
  /// In ru, this message translates to:
  /// **'Чтобы посчитать норму калорий, заполните пол, рост, вес и дату рождения'**
  String get aiProfileIncomplete;

  /// No description provided for @aiFillProfile.
  ///
  /// In ru, this message translates to:
  /// **'Заполнить профиль'**
  String get aiFillProfile;

  /// No description provided for @aiNormInfo.
  ///
  /// In ru, this message translates to:
  /// **'Норма рассчитана по формуле Миффлина — Сан Жеора с учётом ваших тренировок и цели.'**
  String get aiNormInfo;

  /// No description provided for @aiCapTitle.
  ///
  /// In ru, this message translates to:
  /// **'Что на тарелке?'**
  String get aiCapTitle;

  /// No description provided for @aiCapSub.
  ///
  /// In ru, this message translates to:
  /// **'Снимите блюдо сверху при хорошем свете — так точнее'**
  String get aiCapSub;

  /// No description provided for @aiCamera.
  ///
  /// In ru, this message translates to:
  /// **'Камера'**
  String get aiCamera;

  /// No description provided for @aiGallery.
  ///
  /// In ru, this message translates to:
  /// **'Галерея'**
  String get aiGallery;

  /// No description provided for @aiDemoSample.
  ///
  /// In ru, this message translates to:
  /// **'Попробовать на примере'**
  String get aiDemoSample;

  /// No description provided for @aiAnalyzing.
  ///
  /// In ru, this message translates to:
  /// **'ИИ смотрит на тарелку…'**
  String get aiAnalyzing;

  /// No description provided for @aiResultTitle.
  ///
  /// In ru, this message translates to:
  /// **'Проверьте результат'**
  String get aiResultTitle;

  /// No description provided for @aiCheckHint.
  ///
  /// In ru, this message translates to:
  /// **'ИИ может ошибаться — поправьте граммы и название, если нужно.'**
  String get aiCheckHint;

  /// No description provided for @aiGrams.
  ///
  /// In ru, this message translates to:
  /// **'Граммы'**
  String get aiGrams;

  /// No description provided for @aiConfidence.
  ///
  /// In ru, this message translates to:
  /// **'Уверенность {p}%'**
  String aiConfidence(String p);

  /// No description provided for @aiLowConfidence.
  ///
  /// In ru, this message translates to:
  /// **'Не уверен — проверьте'**
  String get aiLowConfidence;

  /// No description provided for @aiNothingFound.
  ///
  /// In ru, this message translates to:
  /// **'Еду на фото распознать не удалось. Снимите ближе или добавьте вручную.'**
  String get aiNothingFound;

  /// No description provided for @aiSaveDiary.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить в дневник'**
  String get aiSaveDiary;

  /// No description provided for @aiSaved.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено в дневник'**
  String get aiSaved;

  /// No description provided for @aiTotal.
  ///
  /// In ru, this message translates to:
  /// **'Итого'**
  String get aiTotal;

  /// No description provided for @aiManualTitle.
  ///
  /// In ru, this message translates to:
  /// **'Новая запись'**
  String get aiManualTitle;

  /// No description provided for @aiEditEntry.
  ///
  /// In ru, this message translates to:
  /// **'Изменить запись'**
  String get aiEditEntry;

  /// No description provided for @aiFoodName.
  ///
  /// In ru, this message translates to:
  /// **'Название'**
  String get aiFoodName;

  /// No description provided for @aiFoodKcal.
  ///
  /// In ru, this message translates to:
  /// **'Калории, ккал'**
  String get aiFoodKcal;

  /// No description provided for @aiWorkoutPlan.
  ///
  /// In ru, this message translates to:
  /// **'План тренировок'**
  String get aiWorkoutPlan;

  /// No description provided for @aiNutritionPlan.
  ///
  /// In ru, this message translates to:
  /// **'План питания'**
  String get aiNutritionPlan;

  /// No description provided for @aiWorkoutIntro.
  ///
  /// In ru, this message translates to:
  /// **'ИИ составит неделю только из тренажёров вашего зала: занятия секций останутся на своих местах, в свободные дни добавим силовые тренировки и отдых.'**
  String get aiWorkoutIntro;

  /// No description provided for @aiNutritionIntro.
  ///
  /// In ru, this message translates to:
  /// **'Меню под вашу норму калорий с привычными продуктами: плов, гречка, творог, айран.'**
  String get aiNutritionIntro;

  /// No description provided for @aiPerWeek.
  ///
  /// In ru, this message translates to:
  /// **'Тренировок в неделю'**
  String get aiPerWeek;

  /// No description provided for @aiGenerate.
  ///
  /// In ru, this message translates to:
  /// **'Составить план'**
  String get aiGenerate;

  /// No description provided for @aiRegenerate.
  ///
  /// In ru, this message translates to:
  /// **'Составить заново'**
  String get aiRegenerate;

  /// No description provided for @aiGenerating.
  ///
  /// In ru, this message translates to:
  /// **'Составляем план… это может занять полминуты'**
  String get aiGenerating;

  /// No description provided for @aiOneDay.
  ///
  /// In ru, this message translates to:
  /// **'На день'**
  String get aiOneDay;

  /// No description provided for @aiWeek.
  ///
  /// In ru, this message translates to:
  /// **'На неделю'**
  String get aiWeek;

  /// No description provided for @aiPrefs.
  ///
  /// In ru, this message translates to:
  /// **'Пожелания (необязательно)'**
  String get aiPrefs;

  /// No description provided for @aiPrefsHint.
  ///
  /// In ru, this message translates to:
  /// **'Например: без молочного'**
  String get aiPrefsHint;

  /// No description provided for @aiPlanGym.
  ///
  /// In ru, this message translates to:
  /// **'Зал'**
  String get aiPlanGym;

  /// No description provided for @aiPlanHome.
  ///
  /// In ru, this message translates to:
  /// **'Самостоятельно'**
  String get aiPlanHome;

  /// No description provided for @aiPlanRest.
  ///
  /// In ru, this message translates to:
  /// **'Отдых'**
  String get aiPlanRest;

  /// No description provided for @aiDayN.
  ///
  /// In ru, this message translates to:
  /// **'День {n}'**
  String aiDayN(String n);

  /// No description provided for @aiPlanFrom.
  ///
  /// In ru, this message translates to:
  /// **'Составлен {date}'**
  String aiPlanFrom(String date);

  /// No description provided for @aiTips.
  ///
  /// In ru, this message translates to:
  /// **'Советы'**
  String get aiTips;

  /// No description provided for @aiChatHint.
  ///
  /// In ru, this message translates to:
  /// **'Спросите тренера…'**
  String get aiChatHint;

  /// No description provided for @aiChatEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Спросите про питание, восстановление или технику'**
  String get aiChatEmpty;

  /// No description provided for @aiSuggest1.
  ///
  /// In ru, this message translates to:
  /// **'Что съесть перед тренировкой?'**
  String get aiSuggest1;

  /// No description provided for @aiSuggest2.
  ///
  /// In ru, this message translates to:
  /// **'Как восстановиться после спарринга?'**
  String get aiSuggest2;

  /// No description provided for @aiSuggest3.
  ///
  /// In ru, this message translates to:
  /// **'Как быстро сбросить 5 кг за неделю?'**
  String get aiSuggest3;

  /// No description provided for @aiTyping.
  ///
  /// In ru, this message translates to:
  /// **'Тренер печатает…'**
  String get aiTyping;

  /// No description provided for @aiClearChat.
  ///
  /// In ru, this message translates to:
  /// **'Очистить чат'**
  String get aiClearChat;

  /// No description provided for @aiClearConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Удалить всю переписку?'**
  String get aiClearConfirm;

  /// No description provided for @aiLimitReached.
  ///
  /// In ru, this message translates to:
  /// **'Лимит ИИ-запросов на сегодня исчерпан'**
  String get aiLimitReached;

  /// No description provided for @errAiDisabled.
  ///
  /// In ru, this message translates to:
  /// **'ИИ-помощник сейчас недоступен'**
  String get errAiDisabled;

  /// No description provided for @errAiLimit.
  ///
  /// In ru, this message translates to:
  /// **'Дневной лимит ИИ-запросов исчерпан. Попробуйте завтра.'**
  String get errAiLimit;

  /// No description provided for @errAiProvider.
  ///
  /// In ru, this message translates to:
  /// **'ИИ сейчас не отвечает, попробуйте чуть позже'**
  String get errAiProvider;

  /// No description provided for @errProfileIncomplete.
  ///
  /// In ru, this message translates to:
  /// **'Для плана питания укажите пол, рост, вес и дату рождения в профиле'**
  String get errProfileIncomplete;

  /// No description provided for @errBadImage.
  ///
  /// In ru, this message translates to:
  /// **'Нужна фотография (JPEG, PNG или WebP) до 5 МБ'**
  String get errBadImage;

  /// No description provided for @gramsShort.
  ///
  /// In ru, this message translates to:
  /// **'г'**
  String get gramsShort;

  /// No description provided for @aiDisclaimerShort.
  ///
  /// In ru, this message translates to:
  /// **'ИИ не заменяет врача и тренера'**
  String get aiDisclaimerShort;

  /// No description provided for @qrSimulate.
  ///
  /// In ru, this message translates to:
  /// **'Симулировать скан'**
  String get qrSimulate;

  /// No description provided for @leaderboardEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Пока никого в рейтинге'**
  String get leaderboardEmpty;

  /// No description provided for @leaderboardEmptySub.
  ///
  /// In ru, this message translates to:
  /// **'Отметьтесь на тренировке — и вы появитесь в рейтинге месяца'**
  String get leaderboardEmptySub;

  /// No description provided for @profileFill.
  ///
  /// In ru, this message translates to:
  /// **'Заполнить'**
  String get profileFill;

  /// No description provided for @planForKids.
  ///
  /// In ru, this message translates to:
  /// **'Для детей'**
  String get planForKids;

  /// No description provided for @planForAdults.
  ///
  /// In ru, this message translates to:
  /// **'Для взрослых'**
  String get planForAdults;

  /// No description provided for @scheduleChanged.
  ///
  /// In ru, this message translates to:
  /// **'Изменено'**
  String get scheduleChanged;

  /// No description provided for @newsBannerTag.
  ///
  /// In ru, this message translates to:
  /// **'Анонс'**
  String get newsBannerTag;

  /// No description provided for @newsMore.
  ///
  /// In ru, this message translates to:
  /// **'Подробнее'**
  String get newsMore;

  /// No description provided for @aboutContacts.
  ///
  /// In ru, this message translates to:
  /// **'Контакты'**
  String get aboutContacts;

  /// No description provided for @aboutOpenMap.
  ///
  /// In ru, this message translates to:
  /// **'Открыть на карте'**
  String get aboutOpenMap;

  /// No description provided for @aboutHours.
  ///
  /// In ru, this message translates to:
  /// **'Часы работы'**
  String get aboutHours;

  /// No description provided for @aboutDayOff.
  ///
  /// In ru, this message translates to:
  /// **'выходной'**
  String get aboutDayOff;

  /// No description provided for @aboutToday.
  ///
  /// In ru, this message translates to:
  /// **'сегодня'**
  String get aboutToday;

  /// No description provided for @aboutDocs.
  ///
  /// In ru, this message translates to:
  /// **'Документы'**
  String get aboutDocs;

  /// No description provided for @aboutRules.
  ///
  /// In ru, this message translates to:
  /// **'Правила зала'**
  String get aboutRules;

  /// No description provided for @aboutOffer.
  ///
  /// In ru, this message translates to:
  /// **'Публичная оферта'**
  String get aboutOffer;

  /// No description provided for @aboutPrivacy.
  ///
  /// In ru, this message translates to:
  /// **'Политика конфиденциальности'**
  String get aboutPrivacy;

  /// No description provided for @aboutLegal.
  ///
  /// In ru, this message translates to:
  /// **'Реквизиты'**
  String get aboutLegal;

  /// No description provided for @aboutEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Зал ещё не заполнил этот раздел'**
  String get aboutEmpty;

  /// No description provided for @legalBin.
  ///
  /// In ru, this message translates to:
  /// **'БИН/ИИН'**
  String get legalBin;

  /// No description provided for @legalBank.
  ///
  /// In ru, this message translates to:
  /// **'Банк'**
  String get legalBank;

  /// No description provided for @legalAddress.
  ///
  /// In ru, this message translates to:
  /// **'Юр. адрес'**
  String get legalAddress;

  /// No description provided for @sectionAges.
  ///
  /// In ru, this message translates to:
  /// **'{from}–{to} лет'**
  String sectionAges(String from, String to);

  /// No description provided for @sectionAgesFrom.
  ///
  /// In ru, this message translates to:
  /// **'с {from} лет'**
  String sectionAgesFrom(String from);

  /// No description provided for @stAppName.
  ///
  /// In ru, this message translates to:
  /// **'Baibek Staff'**
  String get stAppName;

  /// No description provided for @stLoginTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вход для сотрудников'**
  String get stLoginTitle;

  /// No description provided for @stLoginSub.
  ///
  /// In ru, this message translates to:
  /// **'Администраторы и тренеры зала'**
  String get stLoginSub;

  /// No description provided for @stLoginField.
  ///
  /// In ru, this message translates to:
  /// **'Телефон или логин'**
  String get stLoginField;

  /// No description provided for @stPasswordField.
  ///
  /// In ru, this message translates to:
  /// **'Пароль'**
  String get stPasswordField;

  /// No description provided for @stLoginButton.
  ///
  /// In ru, this message translates to:
  /// **'Войти'**
  String get stLoginButton;

  /// No description provided for @stLoginHint.
  ///
  /// In ru, this message translates to:
  /// **'Доступ выдаёт владелец зала в админке'**
  String get stLoginHint;

  /// No description provided for @stBadCredentials.
  ///
  /// In ru, this message translates to:
  /// **'Неверный телефон/логин или пароль'**
  String get stBadCredentials;

  /// No description provided for @stTooMany.
  ///
  /// In ru, this message translates to:
  /// **'Слишком много попыток — подождите 15 минут'**
  String get stTooMany;

  /// No description provided for @stForbidden.
  ///
  /// In ru, this message translates to:
  /// **'Недостаточно прав'**
  String get stForbidden;

  /// No description provided for @stNavToday.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня'**
  String get stNavToday;

  /// No description provided for @stNavGroups.
  ///
  /// In ru, this message translates to:
  /// **'Группы'**
  String get stNavGroups;

  /// No description provided for @stNavClients.
  ///
  /// In ru, this message translates to:
  /// **'Клиенты'**
  String get stNavClients;

  /// No description provided for @stNavMore.
  ///
  /// In ru, this message translates to:
  /// **'Профиль'**
  String get stNavMore;

  /// No description provided for @stNavScan.
  ///
  /// In ru, this message translates to:
  /// **'Сканер'**
  String get stNavScan;

  /// No description provided for @stHello.
  ///
  /// In ru, this message translates to:
  /// **'Привет, {name}'**
  String stHello(String name);

  /// No description provided for @stCheckinsToday.
  ///
  /// In ru, this message translates to:
  /// **'Отметок сегодня'**
  String get stCheckinsToday;

  /// No description provided for @stCashToday.
  ///
  /// In ru, this message translates to:
  /// **'Касса за день'**
  String get stCashToday;

  /// No description provided for @stSalesN.
  ///
  /// In ru, this message translates to:
  /// **'{n, plural, one{{n} продажа} few{{n} продажи} many{{n} продаж} other{{n} продажи}}'**
  String stSalesN(int n);

  /// No description provided for @stByMethod.
  ///
  /// In ru, this message translates to:
  /// **'По способам оплаты'**
  String get stByMethod;

  /// No description provided for @stMethodCash.
  ///
  /// In ru, this message translates to:
  /// **'Наличные'**
  String get stMethodCash;

  /// No description provided for @stMethodKaspiTransfer.
  ///
  /// In ru, this message translates to:
  /// **'Kaspi перевод'**
  String get stMethodKaspiTransfer;

  /// No description provided for @stMethodKaspiQr.
  ///
  /// In ru, this message translates to:
  /// **'Kaspi QR'**
  String get stMethodKaspiQr;

  /// No description provided for @stMethodOnline.
  ///
  /// In ru, this message translates to:
  /// **'Онлайн в приложении'**
  String get stMethodOnline;

  /// No description provided for @stCheckinsList.
  ///
  /// In ru, this message translates to:
  /// **'Отметки'**
  String get stCheckinsList;

  /// No description provided for @stNoCheckins.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня ещё никого не отмечали'**
  String get stNoCheckins;

  /// No description provided for @stNoCheckinsSub.
  ///
  /// In ru, this message translates to:
  /// **'Откройте сканер — отметки появятся здесь'**
  String get stNoCheckinsSub;

  /// No description provided for @stSalesList.
  ///
  /// In ru, this message translates to:
  /// **'Продажи'**
  String get stSalesList;

  /// No description provided for @stManual.
  ///
  /// In ru, this message translates to:
  /// **'вручную'**
  String get stManual;

  /// No description provided for @stByStaff.
  ///
  /// In ru, this message translates to:
  /// **'отметил(а) {name}'**
  String stByStaff(String name);

  /// No description provided for @stQuickSell.
  ///
  /// In ru, this message translates to:
  /// **'Продать абонемент'**
  String get stQuickSell;

  /// No description provided for @stQuickManual.
  ///
  /// In ru, this message translates to:
  /// **'Отметить вручную'**
  String get stQuickManual;

  /// No description provided for @stQuickSellShort.
  ///
  /// In ru, this message translates to:
  /// **'Продать'**
  String get stQuickSellShort;

  /// No description provided for @stQuickManualShort.
  ///
  /// In ru, this message translates to:
  /// **'Вручную'**
  String get stQuickManualShort;

  /// No description provided for @stScanTitle.
  ///
  /// In ru, this message translates to:
  /// **'Наведите камеру на QR клиента'**
  String get stScanTitle;

  /// No description provided for @stScanHint.
  ///
  /// In ru, this message translates to:
  /// **'Сканер работает постоянно — следующий клиент сразу после результата'**
  String get stScanHint;

  /// No description provided for @stScanOk.
  ///
  /// In ru, this message translates to:
  /// **'Отмечен'**
  String get stScanOk;

  /// No description provided for @stScanDenied.
  ///
  /// In ru, this message translates to:
  /// **'Не пропускать'**
  String get stScanDenied;

  /// No description provided for @stScanChecking.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем…'**
  String get stScanChecking;

  /// No description provided for @stScanNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Нет связи с сервером'**
  String get stScanNetwork;

  /// No description provided for @stScanNetworkSub.
  ///
  /// In ru, this message translates to:
  /// **'Отметка не прошла. Проверьте интернет и повторите — двойного списания не будет'**
  String get stScanNetworkSub;

  /// No description provided for @stScanAgain.
  ///
  /// In ru, this message translates to:
  /// **'Сканировать дальше'**
  String get stScanAgain;

  /// No description provided for @stTorch.
  ///
  /// In ru, this message translates to:
  /// **'Фонарик'**
  String get stTorch;

  /// No description provided for @stCameraDenied.
  ///
  /// In ru, this message translates to:
  /// **'Нет доступа к камере'**
  String get stCameraDenied;

  /// No description provided for @stCameraDeniedSub.
  ///
  /// In ru, this message translates to:
  /// **'Разрешите камеру в настройках телефона или отметьте клиента вручную'**
  String get stCameraDeniedSub;

  /// No description provided for @stCameraUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Камера недоступна на этом устройстве'**
  String get stCameraUnavailable;

  /// No description provided for @stDemoScanOk.
  ///
  /// In ru, this message translates to:
  /// **'Демо: пропуск'**
  String get stDemoScanOk;

  /// No description provided for @stDemoScanFail.
  ///
  /// In ru, this message translates to:
  /// **'Демо: отказ'**
  String get stDemoScanFail;

  /// No description provided for @stVisitsLeft.
  ///
  /// In ru, this message translates to:
  /// **'Осталось'**
  String get stVisitsLeft;

  /// No description provided for @stUnlimited.
  ///
  /// In ru, this message translates to:
  /// **'Безлимит'**
  String get stUnlimited;

  /// No description provided for @stStreak.
  ///
  /// In ru, this message translates to:
  /// **'Стрик'**
  String get stStreak;

  /// No description provided for @stUntil.
  ///
  /// In ru, this message translates to:
  /// **'до {date}'**
  String stUntil(String date);

  /// No description provided for @stNewAchievement.
  ///
  /// In ru, this message translates to:
  /// **'Новая ачивка: {title}'**
  String stNewAchievement(String title);

  /// No description provided for @stChooseSection.
  ///
  /// In ru, this message translates to:
  /// **'Выберите секцию'**
  String get stChooseSection;

  /// No description provided for @stNowLabel.
  ///
  /// In ru, this message translates to:
  /// **'идёт сейчас'**
  String get stNowLabel;

  /// No description provided for @stReasonQrInvalid.
  ///
  /// In ru, this message translates to:
  /// **'QR недействителен'**
  String get stReasonQrInvalid;

  /// No description provided for @stReasonQrExpired.
  ///
  /// In ru, this message translates to:
  /// **'QR просрочен — пусть клиент обновит QR'**
  String get stReasonQrExpired;

  /// No description provided for @stReasonQrUsed.
  ///
  /// In ru, this message translates to:
  /// **'QR уже использован — повторный или чужой скриншот'**
  String get stReasonQrUsed;

  /// No description provided for @stReasonNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Клиент не найден'**
  String get stReasonNotFound;

  /// No description provided for @stReasonNoMembership.
  ///
  /// In ru, this message translates to:
  /// **'Нет абонемента на эту секцию'**
  String get stReasonNoMembership;

  /// No description provided for @stReasonExpired.
  ///
  /// In ru, this message translates to:
  /// **'Абонемент истёк'**
  String get stReasonExpired;

  /// No description provided for @stReasonNoVisits.
  ///
  /// In ru, this message translates to:
  /// **'0 посещений — абонемент закончился'**
  String get stReasonNoVisits;

  /// No description provided for @stReasonAlready.
  ///
  /// In ru, this message translates to:
  /// **'Уже отмечен сегодня'**
  String get stReasonAlready;

  /// No description provided for @stReasonOtherSection.
  ///
  /// In ru, this message translates to:
  /// **'Клиент другой группы — отметит администратор'**
  String get stReasonOtherSection;

  /// No description provided for @stSearchHint.
  ///
  /// In ru, this message translates to:
  /// **'Имя или телефон'**
  String get stSearchHint;

  /// No description provided for @stSearchEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Найдите клиента по имени или телефону'**
  String get stSearchEmpty;

  /// No description provided for @stSearchNothing.
  ///
  /// In ru, this message translates to:
  /// **'Никого не нашли'**
  String get stSearchNothing;

  /// No description provided for @stNewClient.
  ///
  /// In ru, this message translates to:
  /// **'Новый клиент'**
  String get stNewClient;

  /// No description provided for @stNewClientSub.
  ///
  /// In ru, this message translates to:
  /// **'Клиент войдёт в приложение позже по этому номеру'**
  String get stNewClientSub;

  /// No description provided for @stClientName.
  ///
  /// In ru, this message translates to:
  /// **'Имя и фамилия'**
  String get stClientName;

  /// No description provided for @stClientPhone.
  ///
  /// In ru, this message translates to:
  /// **'Телефон'**
  String get stClientPhone;

  /// No description provided for @stCreate.
  ///
  /// In ru, this message translates to:
  /// **'Создать'**
  String get stCreate;

  /// No description provided for @stNoMembership.
  ///
  /// In ru, this message translates to:
  /// **'Нет абонемента'**
  String get stNoMembership;

  /// No description provided for @stCall.
  ///
  /// In ru, this message translates to:
  /// **'Позвонить'**
  String get stCall;

  /// No description provided for @stWhatsApp.
  ///
  /// In ru, this message translates to:
  /// **'WhatsApp'**
  String get stWhatsApp;

  /// No description provided for @stMemberships.
  ///
  /// In ru, this message translates to:
  /// **'Абонементы'**
  String get stMemberships;

  /// No description provided for @stVisits.
  ///
  /// In ru, this message translates to:
  /// **'История посещений'**
  String get stVisits;

  /// No description provided for @stPayments.
  ///
  /// In ru, this message translates to:
  /// **'Платежи'**
  String get stPayments;

  /// No description provided for @stChildren.
  ///
  /// In ru, this message translates to:
  /// **'Дети'**
  String get stChildren;

  /// No description provided for @stParent.
  ///
  /// In ru, this message translates to:
  /// **'Родитель'**
  String get stParent;

  /// No description provided for @stAddChild.
  ///
  /// In ru, this message translates to:
  /// **'Добавить ребёнка'**
  String get stAddChild;

  /// No description provided for @stChildName.
  ///
  /// In ru, this message translates to:
  /// **'Имя ребёнка'**
  String get stChildName;

  /// No description provided for @stNotes.
  ///
  /// In ru, this message translates to:
  /// **'Заметки сотрудников'**
  String get stNotes;

  /// No description provided for @stNoteHint.
  ///
  /// In ru, this message translates to:
  /// **'Например: травма плеча, хочет в ММА'**
  String get stNoteHint;

  /// No description provided for @stNoteAdd.
  ///
  /// In ru, this message translates to:
  /// **'Добавить заметку'**
  String get stNoteAdd;

  /// No description provided for @stEmptyList.
  ///
  /// In ru, this message translates to:
  /// **'Пока пусто'**
  String get stEmptyList;

  /// No description provided for @stTotalVisits.
  ///
  /// In ru, this message translates to:
  /// **'Всего тренировок'**
  String get stTotalVisits;

  /// No description provided for @stCheckinConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Отметить {name}?'**
  String stCheckinConfirm(String name);

  /// No description provided for @stCheckinConfirmSub.
  ///
  /// In ru, this message translates to:
  /// **'Спишется одно посещение. В журнале будет видно, кто отметил'**
  String get stCheckinConfirmSub;

  /// No description provided for @stCheckinDo.
  ///
  /// In ru, this message translates to:
  /// **'Отметить'**
  String get stCheckinDo;

  /// No description provided for @stSellTitle.
  ///
  /// In ru, this message translates to:
  /// **'Продажа абонемента'**
  String get stSellTitle;

  /// No description provided for @stSellClient.
  ///
  /// In ru, this message translates to:
  /// **'Клиент'**
  String get stSellClient;

  /// No description provided for @stSellChooseClient.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать клиента'**
  String get stSellChooseClient;

  /// No description provided for @stSellPlan.
  ///
  /// In ru, this message translates to:
  /// **'Тариф'**
  String get stSellPlan;

  /// No description provided for @stSellMethod.
  ///
  /// In ru, this message translates to:
  /// **'Способ оплаты'**
  String get stSellMethod;

  /// No description provided for @stSellAmount.
  ///
  /// In ru, this message translates to:
  /// **'Сумма, ₸'**
  String get stSellAmount;

  /// No description provided for @stSellComment.
  ///
  /// In ru, this message translates to:
  /// **'Комментарий к чеку'**
  String get stSellComment;

  /// No description provided for @stSellCommentHint.
  ///
  /// In ru, this message translates to:
  /// **'Необязательно: «скидка за друга»'**
  String get stSellCommentHint;

  /// No description provided for @stSellDo.
  ///
  /// In ru, this message translates to:
  /// **'Принять оплату {amount}'**
  String stSellDo(String amount);

  /// No description provided for @stSellConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Оплата получена?'**
  String get stSellConfirm;

  /// No description provided for @stSellConfirmSub.
  ///
  /// In ru, this message translates to:
  /// **'{plan} · {amount} · {method}'**
  String stSellConfirmSub(String plan, String amount, String method);

  /// No description provided for @stReceiptDone.
  ///
  /// In ru, this message translates to:
  /// **'Абонемент оформлен'**
  String get stReceiptDone;

  /// No description provided for @stReceiptPush.
  ///
  /// In ru, this message translates to:
  /// **'Клиенту отправлено уведомление'**
  String get stReceiptPush;

  /// No description provided for @stReceiptNo.
  ///
  /// In ru, this message translates to:
  /// **'Чек № {n}'**
  String stReceiptNo(String n);

  /// No description provided for @stReceiptStaff.
  ///
  /// In ru, this message translates to:
  /// **'Принял(а)'**
  String get stReceiptStaff;

  /// No description provided for @stVisitsN.
  ///
  /// In ru, this message translates to:
  /// **'{n, plural, one{{n} посещение} few{{n} посещения} many{{n} посещений} other{{n} посещения}}'**
  String stVisitsN(int n);

  /// No description provided for @stDaysN.
  ///
  /// In ru, this message translates to:
  /// **'{n, plural, one{{n} день} few{{n} дня} many{{n} дней} other{{n} дня}}'**
  String stDaysN(int n);

  /// No description provided for @stNoClasses.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня занятий нет'**
  String get stNoClasses;

  /// No description provided for @stNoClassesTrainer.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня у вас нет групп'**
  String get stNoClassesTrainer;

  /// No description provided for @stClassLive.
  ///
  /// In ru, this message translates to:
  /// **'СЕЙЧАС'**
  String get stClassLive;

  /// No description provided for @stClassCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Отменено'**
  String get stClassCancelled;

  /// No description provided for @stCameN.
  ///
  /// In ru, this message translates to:
  /// **'пришли {came} из {total}'**
  String stCameN(String came, String total);

  /// No description provided for @stBooked.
  ///
  /// In ru, this message translates to:
  /// **'записан'**
  String get stBooked;

  /// No description provided for @stWaitlist.
  ///
  /// In ru, this message translates to:
  /// **'лист ожидания'**
  String get stWaitlist;

  /// No description provided for @stCame.
  ///
  /// In ru, this message translates to:
  /// **'пришёл в {time}'**
  String stCame(String time);

  /// No description provided for @stRosterCame.
  ///
  /// In ru, this message translates to:
  /// **'Пришли'**
  String get stRosterCame;

  /// No description provided for @stRosterExpected.
  ///
  /// In ru, this message translates to:
  /// **'Ждём'**
  String get stRosterExpected;

  /// No description provided for @stMarkSelected.
  ///
  /// In ru, this message translates to:
  /// **'Отметить выбранных ({n})'**
  String stMarkSelected(String n);

  /// No description provided for @stMarkedN.
  ///
  /// In ru, this message translates to:
  /// **'Отмечено: {n}'**
  String stMarkedN(String n);

  /// No description provided for @stMarkOnlyToday.
  ///
  /// In ru, this message translates to:
  /// **'Отмечать можно только сегодняшнее занятие'**
  String get stMarkOnlyToday;

  /// No description provided for @stRosterEmpty.
  ///
  /// In ru, this message translates to:
  /// **'В группе пока никого'**
  String get stRosterEmpty;

  /// No description provided for @stRole.
  ///
  /// In ru, this message translates to:
  /// **'Роль'**
  String get stRole;

  /// No description provided for @stLanguage.
  ///
  /// In ru, this message translates to:
  /// **'Язык'**
  String get stLanguage;

  /// No description provided for @stLogout.
  ///
  /// In ru, this message translates to:
  /// **'Выйти'**
  String get stLogout;

  /// No description provided for @stLogoutConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Выйти из аккаунта сотрудника?'**
  String get stLogoutConfirm;

  /// No description provided for @stRightsTrainer.
  ///
  /// In ru, this message translates to:
  /// **'Тренер: свои группы, отметки, карточки учеников. Касса и продажи — у администратора'**
  String get stRightsTrainer;

  /// No description provided for @stRightsAdmin.
  ///
  /// In ru, this message translates to:
  /// **'Сканер, продажи, клиенты, касса за день, все группы'**
  String get stRightsAdmin;

  /// No description provided for @stDemoBadge.
  ///
  /// In ru, this message translates to:
  /// **'Демо-режим: данные не настоящие'**
  String get stDemoBadge;

  /// No description provided for @stSoundOn.
  ///
  /// In ru, this message translates to:
  /// **'Звук сканера'**
  String get stSoundOn;

  /// No description provided for @stDemoLoginHint.
  ///
  /// In ru, this message translates to:
  /// **'Демо: admin — администратор, trainer — тренер; пароль любой'**
  String get stDemoLoginHint;

  /// No description provided for @stGroupsToday.
  ///
  /// In ru, this message translates to:
  /// **'Групп сегодня'**
  String get stGroupsToday;

  /// No description provided for @stNextClass.
  ///
  /// In ru, this message translates to:
  /// **'ближайшая в {time}'**
  String stNextClass(String time);

  /// No description provided for @stSaleNo.
  ///
  /// In ru, this message translates to:
  /// **'Без продаж'**
  String get stSaleNo;

  /// No description provided for @stTotal.
  ///
  /// In ru, this message translates to:
  /// **'Итого'**
  String get stTotal;

  /// No description provided for @stOpenCard.
  ///
  /// In ru, this message translates to:
  /// **'Карточка клиента'**
  String get stOpenCard;

  /// No description provided for @aiPayTitle.
  ///
  /// In ru, this message translates to:
  /// **'ИИ-помощник'**
  String get aiPayTitle;

  /// No description provided for @aiPaySub.
  ///
  /// In ru, this message translates to:
  /// **'Подписка открывает все возможности ИИ'**
  String get aiPaySub;

  /// No description provided for @aiBenefitPhoto.
  ///
  /// In ru, this message translates to:
  /// **'Калории по фото'**
  String get aiBenefitPhoto;

  /// No description provided for @aiBenefitPhotoSub.
  ///
  /// In ru, this message translates to:
  /// **'Сфотографируйте блюдо — ИИ посчитает ккал и БЖУ'**
  String get aiBenefitPhotoSub;

  /// No description provided for @aiBenefitWorkout.
  ///
  /// In ru, this message translates to:
  /// **'План тренировок'**
  String get aiBenefitWorkout;

  /// No description provided for @aiBenefitWorkoutSub.
  ///
  /// In ru, this message translates to:
  /// **'Только из тренажёров вашего зала, под цель и опыт'**
  String get aiBenefitWorkoutSub;

  /// No description provided for @aiBenefitNutrition.
  ///
  /// In ru, this message translates to:
  /// **'План питания'**
  String get aiBenefitNutrition;

  /// No description provided for @aiBenefitNutritionSub.
  ///
  /// In ru, this message translates to:
  /// **'Меню под вашу норму калорий'**
  String get aiBenefitNutritionSub;

  /// No description provided for @aiBenefitChat.
  ///
  /// In ru, this message translates to:
  /// **'ИИ-тренер в чате'**
  String get aiBenefitChat;

  /// No description provided for @aiBenefitChatSub.
  ///
  /// In ru, this message translates to:
  /// **'Ответы о питании, технике и восстановлении'**
  String get aiBenefitChatSub;

  /// No description provided for @aiPayMonthly.
  ///
  /// In ru, this message translates to:
  /// **'Месяц'**
  String get aiPayMonthly;

  /// No description provided for @aiPayYearly.
  ///
  /// In ru, this message translates to:
  /// **'Год'**
  String get aiPayYearly;

  /// No description provided for @aiPayPerMonth.
  ///
  /// In ru, this message translates to:
  /// **'в месяц'**
  String get aiPayPerMonth;

  /// No description provided for @aiPayPerYear.
  ///
  /// In ru, this message translates to:
  /// **'в год'**
  String get aiPayPerYear;

  /// No description provided for @aiPeriodMonth.
  ///
  /// In ru, this message translates to:
  /// **'месяц'**
  String get aiPeriodMonth;

  /// No description provided for @aiPeriodYear.
  ///
  /// In ru, this message translates to:
  /// **'год'**
  String get aiPeriodYear;

  /// No description provided for @aiSaveBadge.
  ///
  /// In ru, this message translates to:
  /// **'Выгода {n} %'**
  String aiSaveBadge(String n);

  /// No description provided for @aiPayCta.
  ///
  /// In ru, this message translates to:
  /// **'Оформить подписку'**
  String get aiPayCta;

  /// No description provided for @aiPayRestore.
  ///
  /// In ru, this message translates to:
  /// **'Восстановить покупки'**
  String get aiPayRestore;

  /// No description provided for @aiPayTerms.
  ///
  /// In ru, this message translates to:
  /// **'Условия'**
  String get aiPayTerms;

  /// No description provided for @aiPayPrivacy.
  ///
  /// In ru, this message translates to:
  /// **'Политика конфиденциальности'**
  String get aiPayPrivacy;

  /// No description provided for @aiPayDisclosure.
  ///
  /// In ru, this message translates to:
  /// **'Подписка на ИИ: {price} / {period}. Оплата списывается с вашего аккаунта App Store или Google Play при подтверждении покупки. Подписка продлевается автоматически на тот же срок и по той же цене, если не отключить автопродление минимум за 24 часа до конца периода. Управлять подпиской и отменить её можно в настройках аккаунта в магазине приложений.'**
  String aiPayDisclosure(String price, String period);

  /// No description provided for @aiPayFreeLeft.
  ///
  /// In ru, this message translates to:
  /// **'{n, plural, one{Бесплатно: остался {n} анализ фото еды} few{Бесплатно: осталось {n} анализа фото еды} many{Бесплатно: осталось {n} анализов фото еды} other{Бесплатно: осталось {n} анализов фото еды}}'**
  String aiPayFreeLeft(int n);

  /// No description provided for @aiPayFreeOver.
  ///
  /// In ru, this message translates to:
  /// **'Пробные анализы фото закончились'**
  String get aiPayFreeOver;

  /// No description provided for @aiPayActive.
  ///
  /// In ru, this message translates to:
  /// **'Подписка активна'**
  String get aiPayActive;

  /// No description provided for @aiPayStoreUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Магазин приложений недоступен. Проверьте соединение и попробуйте позже'**
  String get aiPayStoreUnavailable;

  /// No description provided for @aiPaySuccess.
  ///
  /// In ru, this message translates to:
  /// **'Подписка оформлена. Приятных тренировок!'**
  String get aiPaySuccess;

  /// No description provided for @aiPayRestored.
  ///
  /// In ru, this message translates to:
  /// **'Покупки восстановлены'**
  String get aiPayRestored;

  /// No description provided for @aiPayNothing.
  ///
  /// In ru, this message translates to:
  /// **'Активных покупок для восстановления не нашлось'**
  String get aiPayNothing;

  /// No description provided for @aiPayCanceled.
  ///
  /// In ru, this message translates to:
  /// **'Покупка отменена'**
  String get aiPayCanceled;

  /// No description provided for @aiPayPending.
  ///
  /// In ru, this message translates to:
  /// **'Оплата ожидает подтверждения. Подписка включится, как только магазин её подтвердит'**
  String get aiPayPending;

  /// No description provided for @aiPayFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось завершить покупку. Попробуйте ещё раз'**
  String get aiPayFailed;

  /// No description provided for @aiPayServerError.
  ///
  /// In ru, this message translates to:
  /// **'Оплата прошла, но сервер пока не подтвердил подписку. Нажмите «Восстановить покупки» или зайдите позже'**
  String get aiPayServerError;

  /// No description provided for @aiLockedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Подписка ИИ'**
  String get aiLockedTitle;

  /// No description provided for @aiLockedSub.
  ///
  /// In ru, this message translates to:
  /// **'Фото еды, планы тренировок и питания, чат-тренер'**
  String get aiLockedSub;

  /// No description provided for @aiSubLineRenews.
  ///
  /// In ru, this message translates to:
  /// **'ИИ-подписка до {date} · продлевается'**
  String aiSubLineRenews(String date);

  /// No description provided for @aiSubLineCanceled.
  ///
  /// In ru, this message translates to:
  /// **'ИИ-подписка до {date} · отменена'**
  String aiSubLineCanceled(String date);

  /// No description provided for @aiSubManage.
  ///
  /// In ru, this message translates to:
  /// **'Управление подпиской'**
  String get aiSubManage;

  /// No description provided for @aiFreeChip.
  ///
  /// In ru, this message translates to:
  /// **'Фото бесплатно: {n}'**
  String aiFreeChip(String n);

  /// No description provided for @aiSnapLockedHint.
  ///
  /// In ru, this message translates to:
  /// **'Пробные анализы закончились — оформите подписку, чтобы продолжить'**
  String get aiSnapLockedHint;

  /// No description provided for @aiPlansLocked.
  ///
  /// In ru, this message translates to:
  /// **'Планы тренировок и питания доступны по подписке'**
  String get aiPlansLocked;

  /// No description provided for @aiChatLocked.
  ///
  /// In ru, this message translates to:
  /// **'Чат с ИИ-тренером доступен по подписке'**
  String get aiChatLocked;

  /// No description provided for @aiUnlock.
  ///
  /// In ru, this message translates to:
  /// **'Подключить ИИ'**
  String get aiUnlock;

  /// No description provided for @errAiSubscriptionRequired.
  ///
  /// In ru, this message translates to:
  /// **'Для этого нужна подписка на ИИ'**
  String get errAiSubscriptionRequired;

  /// No description provided for @errAiPlanLimit.
  ///
  /// In ru, this message translates to:
  /// **'На этой неделе вы уже создали максимум планов. Попробуйте позже'**
  String get errAiPlanLimit;

  /// No description provided for @errNoEquipment.
  ///
  /// In ru, this message translates to:
  /// **'В зале пока нет списка тренажёров — план составить нельзя. Обратитесь к тренеру'**
  String get errNoEquipment;

  /// No description provided for @errIapInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Магазин не подтвердил покупку'**
  String get errIapInvalid;

  /// No description provided for @errIapTaken.
  ///
  /// In ru, this message translates to:
  /// **'Эта покупка уже привязана к другому аккаунту'**
  String get errIapTaken;

  /// No description provided for @errIapStore.
  ///
  /// In ru, this message translates to:
  /// **'Магазин временно недоступен, повторите позже'**
  String get errIapStore;

  /// No description provided for @errIapNotConfigured.
  ///
  /// In ru, this message translates to:
  /// **'Оплата подписки пока не настроена'**
  String get errIapNotConfigured;

  /// No description provided for @aiLimitations.
  ///
  /// In ru, this message translates to:
  /// **'Ограничения и травмы'**
  String get aiLimitations;

  /// No description provided for @aiLimitationsHint.
  ///
  /// In ru, this message translates to:
  /// **'Например: болит колено'**
  String get aiLimitationsHint;

  /// No description provided for @aiWorkoutNotes.
  ///
  /// In ru, this message translates to:
  /// **'Пожелания (необязательно)'**
  String get aiWorkoutNotes;

  /// No description provided for @aiWorkoutNotesHint.
  ///
  /// In ru, this message translates to:
  /// **'Например: больше упора на спину'**
  String get aiWorkoutNotesHint;

  /// No description provided for @aiEquipmentCount.
  ///
  /// In ru, this message translates to:
  /// **'{n, plural, one{План строится из {n} тренажёра зала} few{План строится из {n} тренажёров зала} many{План строится из {n} тренажёров зала} other{План строится из {n} тренажёров зала}}'**
  String aiEquipmentCount(int n);

  /// No description provided for @aiWeekN.
  ///
  /// In ru, this message translates to:
  /// **'Неделя {n}'**
  String aiWeekN(String n);

  /// No description provided for @aiDonePercent.
  ///
  /// In ru, this message translates to:
  /// **'Выполнено {n} %'**
  String aiDonePercent(String n);

  /// No description provided for @aiDoneOf.
  ///
  /// In ru, this message translates to:
  /// **'{done} из {total}'**
  String aiDoneOf(String done, String total);

  /// No description provided for @aiTrainerEdited.
  ///
  /// In ru, this message translates to:
  /// **'Скорректировано тренером'**
  String get aiTrainerEdited;

  /// No description provided for @aiPlanWorkout.
  ///
  /// In ru, this message translates to:
  /// **'Самостоятельно'**
  String get aiPlanWorkout;

  /// No description provided for @aiBodyweight.
  ///
  /// In ru, this message translates to:
  /// **'Свой вес'**
  String get aiBodyweight;

  /// No description provided for @aiRestSec.
  ///
  /// In ru, this message translates to:
  /// **'отдых {n} с'**
  String aiRestSec(String n);

  /// No description provided for @aiSwapBusy.
  ///
  /// In ru, this message translates to:
  /// **'Тренажёр занят? Заменить'**
  String get aiSwapBusy;

  /// No description provided for @aiSwapTitle.
  ///
  /// In ru, this message translates to:
  /// **'Замена тренажёра'**
  String get aiSwapTitle;

  /// No description provided for @aiSwapHint.
  ///
  /// In ru, this message translates to:
  /// **'Аналоги на ту же группу мышц из вашего зала. Замена действует только в этом сеансе'**
  String get aiSwapHint;

  /// No description provided for @aiSwapRestore.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть исходный'**
  String get aiSwapRestore;

  /// No description provided for @aiSwapped.
  ///
  /// In ru, this message translates to:
  /// **'заменено'**
  String get aiSwapped;

  /// No description provided for @aiNextWeek.
  ///
  /// In ru, this message translates to:
  /// **'Следующая неделя'**
  String get aiNextWeek;

  /// No description provided for @aiNextWeekHint.
  ///
  /// In ru, this message translates to:
  /// **'Вы выполнили план — составим следующую неделю с прогрессией'**
  String get aiNextWeekHint;

  /// No description provided for @aiNewPlan.
  ///
  /// In ru, this message translates to:
  /// **'Новый план'**
  String get aiNewPlan;

  /// No description provided for @aiMarkDone.
  ///
  /// In ru, this message translates to:
  /// **'Отметить выполненным'**
  String get aiMarkDone;

  /// No description provided for @aiWorkoutDisclaimer.
  ///
  /// In ru, this message translates to:
  /// **'Подбирайте вес так, чтобы сохранять технику. При боли прекратите упражнение; при травмах и заболеваниях сначала проконсультируйтесь с врачом.'**
  String get aiWorkoutDisclaimer;

  /// No description provided for @aiPlanSettings.
  ///
  /// In ru, this message translates to:
  /// **'Параметры плана'**
  String get aiPlanSettings;

  /// No description provided for @netOffline.
  ///
  /// In ru, this message translates to:
  /// **'Нет интернета — показываем сохранённые данные'**
  String get netOffline;

  /// No description provided for @netServerDown.
  ///
  /// In ru, this message translates to:
  /// **'Сервер зала недоступен — пробуем снова'**
  String get netServerDown;

  /// No description provided for @netRestored.
  ///
  /// In ru, this message translates to:
  /// **'Связь восстановлена'**
  String get netRestored;

  /// No description provided for @s14RefreshFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось обновить — показываем прежние данные'**
  String get s14RefreshFailed;

  /// No description provided for @s14NoPlans.
  ///
  /// In ru, this message translates to:
  /// **'Тарифов пока нет'**
  String get s14NoPlans;

  /// No description provided for @s14NoPlansSub.
  ///
  /// In ru, this message translates to:
  /// **'Зал скоро их добавит — загляни позже'**
  String get s14NoPlansSub;

  /// No description provided for @s14NoPlansSection.
  ///
  /// In ru, this message translates to:
  /// **'В этой секции пока нет тарифов'**
  String get s14NoPlansSection;

  /// No description provided for @s14NoTrainers.
  ///
  /// In ru, this message translates to:
  /// **'Тренеров пока нет'**
  String get s14NoTrainers;

  /// No description provided for @s14NoTrainersSub.
  ///
  /// In ru, this message translates to:
  /// **'Зал скоро расскажет о своих тренерах'**
  String get s14NoTrainersSub;

  /// No description provided for @s14NoChildren.
  ///
  /// In ru, this message translates to:
  /// **'Детей пока нет'**
  String get s14NoChildren;

  /// No description provided for @s14NoChildrenSub.
  ///
  /// In ru, this message translates to:
  /// **'Добавь ребёнка, чтобы записывать его на занятия и покупать ему абонементы'**
  String get s14NoChildrenSub;

  /// No description provided for @s14NoAchievements.
  ///
  /// In ru, this message translates to:
  /// **'Ачивок пока нет'**
  String get s14NoAchievements;

  /// No description provided for @s14NoAchievementsSub.
  ///
  /// In ru, this message translates to:
  /// **'Зал скоро добавит награды за тренировки'**
  String get s14NoAchievementsSub;

  /// No description provided for @s14SectionsFailed.
  ///
  /// In ru, this message translates to:
  /// **'Секции не загрузились'**
  String get s14SectionsFailed;

  /// No description provided for @s14NoSalePlans.
  ///
  /// In ru, this message translates to:
  /// **'Нет тарифов для продажи — добавьте их в админке'**
  String get s14NoSalePlans;

  /// No description provided for @s14MembershipNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Абонемент не найден'**
  String get s14MembershipNotFound;

  /// No description provided for @s14PlanNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Тариф не найден или больше не продаётся'**
  String get s14PlanNotFound;

  /// No description provided for @s14Share.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться'**
  String get s14Share;

  /// No description provided for @s14ChangePhoto.
  ///
  /// In ru, this message translates to:
  /// **'Сменить фото'**
  String get s14ChangePhoto;

  /// No description provided for @s14PrevDay.
  ///
  /// In ru, this message translates to:
  /// **'Предыдущий день'**
  String get s14PrevDay;

  /// No description provided for @s14NextDay.
  ///
  /// In ru, this message translates to:
  /// **'Следующий день'**
  String get s14NextDay;

  /// No description provided for @s14RateVisit.
  ///
  /// In ru, this message translates to:
  /// **'Оценить тренировку'**
  String get s14RateVisit;

  /// No description provided for @s14StarsN.
  ///
  /// In ru, this message translates to:
  /// **'Оценка {n} из 5'**
  String s14StarsN(String n);

  /// No description provided for @s14ProfileMenu.
  ///
  /// In ru, this message translates to:
  /// **'Профиль и выбор профиля'**
  String get s14ProfileMenu;

  /// No description provided for @s14NotificationsN.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления, непрочитанных: {n}'**
  String s14NotificationsN(String n);

  /// No description provided for @s14ReplacePhoto.
  ///
  /// In ru, this message translates to:
  /// **'Заменить фото'**
  String get s14ReplacePhoto;

  /// No description provided for @s14RemoveFood.
  ///
  /// In ru, this message translates to:
  /// **'Убрать блюдо'**
  String get s14RemoveFood;

  /// No description provided for @s14Selected.
  ///
  /// In ru, this message translates to:
  /// **'Выбран'**
  String get s14Selected;

  /// No description provided for @consentPre.
  ///
  /// In ru, this message translates to:
  /// **'Я принимаю '**
  String get consentPre;

  /// No description provided for @consentTerms.
  ///
  /// In ru, this message translates to:
  /// **'Пользовательское соглашение'**
  String get consentTerms;

  /// No description provided for @consentAnd.
  ///
  /// In ru, this message translates to:
  /// **' и '**
  String get consentAnd;

  /// No description provided for @consentPrivacy.
  ///
  /// In ru, this message translates to:
  /// **'Политику конфиденциальности'**
  String get consentPrivacy;

  /// No description provided for @consentMid.
  ///
  /// In ru, this message translates to:
  /// **' и даю '**
  String get consentMid;

  /// No description provided for @consentData.
  ///
  /// In ru, this message translates to:
  /// **'согласие на обработку персональных данных'**
  String get consentData;

  /// No description provided for @consentPost.
  ///
  /// In ru, this message translates to:
  /// **'.'**
  String get consentPost;

  /// No description provided for @errConsentRequired.
  ///
  /// In ru, this message translates to:
  /// **'Подтвердите согласие с документами, чтобы войти'**
  String get errConsentRequired;

  /// No description provided for @consentUpdTitle.
  ///
  /// In ru, this message translates to:
  /// **'Обновились документы'**
  String get consentUpdTitle;

  /// No description provided for @consentUpdBody.
  ///
  /// In ru, this message translates to:
  /// **'Мы обновили Пользовательское соглашение и Политику конфиденциальности. Чтобы продолжить пользоваться приложением, подтвердите согласие.'**
  String get consentUpdBody;

  /// No description provided for @consentUpdPost.
  ///
  /// In ru, this message translates to:
  /// **'.'**
  String get consentUpdPost;

  /// No description provided for @consentAccept.
  ///
  /// In ru, this message translates to:
  /// **'Принять'**
  String get consentAccept;

  /// No description provided for @parentConsentPre.
  ///
  /// In ru, this message translates to:
  /// **'Я — родитель или законный представитель ребёнка и даю '**
  String get parentConsentPre;

  /// No description provided for @parentConsentLink.
  ///
  /// In ru, this message translates to:
  /// **'согласие на обработку его персональных данных'**
  String get parentConsentLink;

  /// No description provided for @parentConsentPost.
  ///
  /// In ru, this message translates to:
  /// **'.'**
  String get parentConsentPost;

  /// No description provided for @errParentConsentRequired.
  ///
  /// In ru, this message translates to:
  /// **'Нужно согласие родителя или законного представителя'**
  String get errParentConsentRequired;

  /// No description provided for @profileDocs.
  ///
  /// In ru, this message translates to:
  /// **'Документы и данные'**
  String get profileDocs;

  /// No description provided for @legalPrivacy.
  ///
  /// In ru, this message translates to:
  /// **'Политика конфиденциальности'**
  String get legalPrivacy;

  /// No description provided for @legalTerms.
  ///
  /// In ru, this message translates to:
  /// **'Пользовательское соглашение'**
  String get legalTerms;

  /// No description provided for @legalOffer.
  ///
  /// In ru, this message translates to:
  /// **'Оферта'**
  String get legalOffer;

  /// No description provided for @exportData.
  ///
  /// In ru, this message translates to:
  /// **'Скачать мои данные'**
  String get exportData;

  /// No description provided for @exportDemoNA.
  ///
  /// In ru, this message translates to:
  /// **'В демо-режиме недоступно'**
  String get exportDemoNA;

  /// No description provided for @updateTitle.
  ///
  /// In ru, this message translates to:
  /// **'Обновите приложение'**
  String get updateTitle;

  /// No description provided for @updateBody.
  ///
  /// In ru, this message translates to:
  /// **'Эта версия больше не поддерживается. Установите свежую версию из магазина, чтобы продолжить.'**
  String get updateBody;

  /// No description provided for @updateButton.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get updateButton;

  /// No description provided for @s18RateTitle.
  ///
  /// In ru, this message translates to:
  /// **'Как прошла тренировка?'**
  String get s18RateTitle;

  /// No description provided for @s18RateAnon.
  ///
  /// In ru, this message translates to:
  /// **'Анонимно: тренер видит только средний балл'**
  String get s18RateAnon;

  /// No description provided for @s18RateLater.
  ///
  /// In ru, this message translates to:
  /// **'Не сейчас'**
  String get s18RateLater;

  /// No description provided for @s18RateClose.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть оценку'**
  String get s18RateClose;

  /// No description provided for @s18BirthdayTag.
  ///
  /// In ru, this message translates to:
  /// **'День рождения'**
  String get s18BirthdayTag;

  /// No description provided for @s18GiftWaitingTitle.
  ///
  /// In ru, this message translates to:
  /// **'Вам подарили абонемент!'**
  String get s18GiftWaitingTitle;

  /// No description provided for @s18GiftWaitingSub.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите, чтобы активировать'**
  String get s18GiftWaitingSub;

  /// No description provided for @s18WhoseProfile.
  ///
  /// In ru, this message translates to:
  /// **'Чей кабинет показать'**
  String get s18WhoseProfile;

  /// No description provided for @s18Me.
  ///
  /// In ru, this message translates to:
  /// **'Вы'**
  String get s18Me;

  /// No description provided for @s18Competitions.
  ///
  /// In ru, this message translates to:
  /// **'Соревнования'**
  String get s18Competitions;

  /// No description provided for @s18CompetitionsSub.
  ///
  /// In ru, this message translates to:
  /// **'Турниры и результаты зала'**
  String get s18CompetitionsSub;

  /// No description provided for @s18Family.
  ///
  /// In ru, this message translates to:
  /// **'Семья'**
  String get s18Family;

  /// No description provided for @s18FamilySub.
  ///
  /// In ru, this message translates to:
  /// **'Абонементы, посещения и QR детей'**
  String get s18FamilySub;

  /// No description provided for @s18GiftPlan.
  ///
  /// In ru, this message translates to:
  /// **'Подарить абонемент'**
  String get s18GiftPlan;

  /// No description provided for @s18GiftPlanSub.
  ///
  /// In ru, this message translates to:
  /// **'Код и открытка для друга'**
  String get s18GiftPlanSub;

  /// No description provided for @s18PromoHave.
  ///
  /// In ru, this message translates to:
  /// **'Есть промокод?'**
  String get s18PromoHave;

  /// No description provided for @s18PromoHint.
  ///
  /// In ru, this message translates to:
  /// **'Промокод'**
  String get s18PromoHint;

  /// No description provided for @s18PromoApply.
  ///
  /// In ru, this message translates to:
  /// **'Применить'**
  String get s18PromoApply;

  /// No description provided for @s18PromoApplied.
  ///
  /// In ru, this message translates to:
  /// **'Промокод {code}'**
  String s18PromoApplied(String code);

  /// No description provided for @s18PromoReferralBetter.
  ///
  /// In ru, this message translates to:
  /// **'Реферальная скидка выгоднее — применили её'**
  String get s18PromoReferralBetter;

  /// No description provided for @s18PromoRemove.
  ///
  /// In ru, this message translates to:
  /// **'Убрать промокод'**
  String get s18PromoRemove;

  /// No description provided for @s18Discount.
  ///
  /// In ru, this message translates to:
  /// **'Скидка'**
  String get s18Discount;

  /// No description provided for @s18GiftThis.
  ///
  /// In ru, this message translates to:
  /// **'В подарок'**
  String get s18GiftThis;

  /// No description provided for @s18GiftTitle.
  ///
  /// In ru, this message translates to:
  /// **'Абонемент в подарок'**
  String get s18GiftTitle;

  /// No description provided for @s18GiftRecipientName.
  ///
  /// In ru, this message translates to:
  /// **'Имя получателя'**
  String get s18GiftRecipientName;

  /// No description provided for @s18GiftRecipientPhone.
  ///
  /// In ru, this message translates to:
  /// **'Телефон получателя'**
  String get s18GiftRecipientPhone;

  /// No description provided for @s18GiftMessage.
  ///
  /// In ru, this message translates to:
  /// **'Поздравление'**
  String get s18GiftMessage;

  /// No description provided for @s18GiftMessageHint.
  ///
  /// In ru, this message translates to:
  /// **'С днём рождения! Ждём тебя на тренировке'**
  String get s18GiftMessageHint;

  /// No description provided for @s18GiftHow.
  ///
  /// In ru, this message translates to:
  /// **'После оплаты вы получите код и ссылку. Получатель активирует абонемент в своём приложении — срок начнётся со дня активации.'**
  String get s18GiftHow;

  /// No description provided for @s18ErrRecipient.
  ///
  /// In ru, this message translates to:
  /// **'Укажите имя и телефон получателя'**
  String get s18ErrRecipient;

  /// No description provided for @s18GiftReadyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Подарок готов!'**
  String get s18GiftReadyTitle;

  /// No description provided for @s18GiftReadySub.
  ///
  /// In ru, this message translates to:
  /// **'Для: {name} — отправьте код или ссылку'**
  String s18GiftReadySub(String name);

  /// No description provided for @s18GiftCode.
  ///
  /// In ru, this message translates to:
  /// **'Код подарка'**
  String get s18GiftCode;

  /// No description provided for @s18GiftActivateUntil.
  ///
  /// In ru, this message translates to:
  /// **'Активировать до {date}'**
  String s18GiftActivateUntil(String date);

  /// No description provided for @s18Copy.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать'**
  String get s18Copy;

  /// No description provided for @s18Copied.
  ///
  /// In ru, this message translates to:
  /// **'Скопировано'**
  String get s18Copied;

  /// No description provided for @s18SendWhatsapp.
  ///
  /// In ru, this message translates to:
  /// **'Отправить в WhatsApp'**
  String get s18SendWhatsapp;

  /// No description provided for @s18GiftShareText.
  ///
  /// In ru, this message translates to:
  /// **'Вам подарок — абонемент «{plan}»! Код: {code}. Активируйте в приложении зала: {link}'**
  String s18GiftShareText(String plan, String code, String link);

  /// No description provided for @s18GiftsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Подарки'**
  String get s18GiftsTitle;

  /// No description provided for @s18GiftsSent.
  ///
  /// In ru, this message translates to:
  /// **'Я подарил'**
  String get s18GiftsSent;

  /// No description provided for @s18GiftsReceived.
  ///
  /// In ru, this message translates to:
  /// **'Мне подарили'**
  String get s18GiftsReceived;

  /// No description provided for @s18GiftsEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Подарков пока нет'**
  String get s18GiftsEmpty;

  /// No description provided for @s18GiftsEmptySub.
  ///
  /// In ru, this message translates to:
  /// **'Откройте тариф и нажмите «В подарок» — другу придёт код'**
  String get s18GiftsEmptySub;

  /// No description provided for @s18GiftTo.
  ///
  /// In ru, this message translates to:
  /// **'Для: {name}'**
  String s18GiftTo(String name);

  /// No description provided for @s18GiftStActive.
  ///
  /// In ru, this message translates to:
  /// **'Ждёт активации'**
  String get s18GiftStActive;

  /// No description provided for @s18GiftStRedeemed.
  ///
  /// In ru, this message translates to:
  /// **'Активирован'**
  String get s18GiftStRedeemed;

  /// No description provided for @s18GiftStExpired.
  ///
  /// In ru, this message translates to:
  /// **'Срок истёк'**
  String get s18GiftStExpired;

  /// No description provided for @s18GiftStCancelled.
  ///
  /// In ru, this message translates to:
  /// **'Отменён'**
  String get s18GiftStCancelled;

  /// No description provided for @s18RedeemGift.
  ///
  /// In ru, this message translates to:
  /// **'Активировать подарок'**
  String get s18RedeemGift;

  /// No description provided for @s18RedeemHint.
  ///
  /// In ru, this message translates to:
  /// **'Код с открытки, например K7MP-2XQ9'**
  String get s18RedeemHint;

  /// No description provided for @s18RedeemCheck.
  ///
  /// In ru, this message translates to:
  /// **'Проверить код'**
  String get s18RedeemCheck;

  /// No description provided for @s18RedeemFrom.
  ///
  /// In ru, this message translates to:
  /// **'От: {name}'**
  String s18RedeemFrom(String name);

  /// No description provided for @s18RedeemFor.
  ///
  /// In ru, this message translates to:
  /// **'Кому активировать'**
  String get s18RedeemFor;

  /// No description provided for @s18RedeemDo.
  ///
  /// In ru, this message translates to:
  /// **'Активировать'**
  String get s18RedeemDo;

  /// No description provided for @s18RedeemDone.
  ///
  /// In ru, this message translates to:
  /// **'Абонемент активирован!'**
  String get s18RedeemDone;

  /// No description provided for @s18RedeemDoneSub.
  ///
  /// In ru, this message translates to:
  /// **'Срок начался сегодня. Хороших тренировок!'**
  String get s18RedeemDoneSub;

  /// No description provided for @s18MyGifts.
  ///
  /// In ru, this message translates to:
  /// **'Мои подарки'**
  String get s18MyGifts;

  /// No description provided for @s18CompTournaments.
  ///
  /// In ru, this message translates to:
  /// **'Турниры'**
  String get s18CompTournaments;

  /// No description provided for @s18CompResults.
  ///
  /// In ru, this message translates to:
  /// **'Результаты'**
  String get s18CompResults;

  /// No description provided for @s18CompEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Ближайших турниров пока нет'**
  String get s18CompEmpty;

  /// No description provided for @s18CompEmptySub.
  ///
  /// In ru, this message translates to:
  /// **'Тренер добавит турнир — он появится здесь'**
  String get s18CompEmptySub;

  /// No description provided for @s18GoingN.
  ///
  /// In ru, this message translates to:
  /// **'От зала едут: {n}'**
  String s18GoingN(String n);

  /// No description provided for @s18ApplyBtn.
  ///
  /// In ru, this message translates to:
  /// **'Я участвую'**
  String get s18ApplyBtn;

  /// No description provided for @s18Applied.
  ///
  /// In ru, this message translates to:
  /// **'Заявка у тренера'**
  String get s18Applied;

  /// No description provided for @s18Going.
  ///
  /// In ru, this message translates to:
  /// **'Участие подтверждено'**
  String get s18Going;

  /// No description provided for @s18Declined.
  ///
  /// In ru, this message translates to:
  /// **'В этот раз без участия'**
  String get s18Declined;

  /// No description provided for @s18Withdraw.
  ///
  /// In ru, this message translates to:
  /// **'Отозвать заявку'**
  String get s18Withdraw;

  /// No description provided for @s18ApplyUntil.
  ///
  /// In ru, this message translates to:
  /// **'Заявки до {date}'**
  String s18ApplyUntil(String date);

  /// No description provided for @s18ApplyClosed.
  ///
  /// In ru, this message translates to:
  /// **'Заявки закрыты'**
  String get s18ApplyClosed;

  /// No description provided for @s18Regulations.
  ///
  /// In ru, this message translates to:
  /// **'Положение турнира'**
  String get s18Regulations;

  /// No description provided for @s18WeightClass.
  ///
  /// In ru, this message translates to:
  /// **'Вес / категория (необязательно)'**
  String get s18WeightClass;

  /// No description provided for @s18ApplySent.
  ///
  /// In ru, this message translates to:
  /// **'Заявка отправлена тренеру'**
  String get s18ApplySent;

  /// No description provided for @s18WhoApplies.
  ///
  /// In ru, this message translates to:
  /// **'Кто участвует'**
  String get s18WhoApplies;

  /// No description provided for @s18GoingList.
  ///
  /// In ru, this message translates to:
  /// **'Едут от зала'**
  String get s18GoingList;

  /// No description provided for @s18Past.
  ///
  /// In ru, this message translates to:
  /// **'Прошедшие'**
  String get s18Past;

  /// No description provided for @s18ResultsEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Результатов пока нет'**
  String get s18ResultsEmpty;

  /// No description provided for @s18ResultsEmptySub.
  ///
  /// In ru, this message translates to:
  /// **'После турнира тренер внесёт результаты бойцов зала — медали появятся и в ачивках'**
  String get s18ResultsEmptySub;

  /// No description provided for @s18MedalTable.
  ///
  /// In ru, this message translates to:
  /// **'Медальный зачёт'**
  String get s18MedalTable;

  /// No description provided for @s18LatestResults.
  ///
  /// In ru, this message translates to:
  /// **'Последние результаты'**
  String get s18LatestResults;

  /// No description provided for @s18Place1.
  ///
  /// In ru, this message translates to:
  /// **'1 место'**
  String get s18Place1;

  /// No description provided for @s18Place2.
  ///
  /// In ru, this message translates to:
  /// **'2 место'**
  String get s18Place2;

  /// No description provided for @s18Place3.
  ///
  /// In ru, this message translates to:
  /// **'3 место'**
  String get s18Place3;

  /// No description provided for @s18Participation.
  ///
  /// In ru, this message translates to:
  /// **'Участие'**
  String get s18Participation;

  /// No description provided for @s18MyMedals.
  ///
  /// In ru, this message translates to:
  /// **'Мои медали'**
  String get s18MyMedals;

  /// No description provided for @s18MedalsSummary.
  ///
  /// In ru, this message translates to:
  /// **'Золото {g} · серебро {s} · бронза {b}'**
  String s18MedalsSummary(String g, String s, String b);

  /// No description provided for @s18FamilyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Семья'**
  String get s18FamilyTitle;

  /// No description provided for @s18CheckedToday.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня на тренировке'**
  String get s18CheckedToday;

  /// No description provided for @s18LastVisit.
  ///
  /// In ru, this message translates to:
  /// **'Последнее посещение: {date}'**
  String s18LastVisit(String date);

  /// No description provided for @s18NoVisits.
  ///
  /// In ru, this message translates to:
  /// **'Посещений ещё не было'**
  String get s18NoVisits;

  /// No description provided for @s18VisitsMonth.
  ///
  /// In ru, this message translates to:
  /// **'В этом месяце: {n}'**
  String s18VisitsMonth(String n);

  /// No description provided for @s18BuyFor.
  ///
  /// In ru, this message translates to:
  /// **'Абонемент'**
  String get s18BuyFor;

  /// No description provided for @s18Visits.
  ///
  /// In ru, this message translates to:
  /// **'Посещения'**
  String get s18Visits;

  /// No description provided for @s18FamilyNoKids.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте ребёнка — у него будет свой QR, абонемент и уведомления о посещениях'**
  String get s18FamilyNoKids;

  /// No description provided for @errPromoNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Такого промокода нет'**
  String get errPromoNotFound;

  /// No description provided for @errPromoExpired.
  ///
  /// In ru, this message translates to:
  /// **'Срок действия промокода закончился'**
  String get errPromoExpired;

  /// No description provided for @errPromoNotStarted.
  ///
  /// In ru, this message translates to:
  /// **'Промокод ещё не начал действовать'**
  String get errPromoNotStarted;

  /// No description provided for @errPromoInactive.
  ///
  /// In ru, this message translates to:
  /// **'Промокод больше не действует'**
  String get errPromoInactive;

  /// No description provided for @errPromoNotApplicable.
  ///
  /// In ru, this message translates to:
  /// **'Промокод не действует на этот тариф'**
  String get errPromoNotApplicable;

  /// No description provided for @errPromoExhausted.
  ///
  /// In ru, this message translates to:
  /// **'Промокод уже использовали максимальное число раз'**
  String get errPromoExhausted;

  /// No description provided for @errPromoUsed.
  ///
  /// In ru, this message translates to:
  /// **'Вы уже использовали этот промокод'**
  String get errPromoUsed;

  /// No description provided for @errPromoNewOnly.
  ///
  /// In ru, this message translates to:
  /// **'Промокод только для новых клиентов'**
  String get errPromoNewOnly;

  /// No description provided for @errGiftNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Подарок с таким кодом не найден'**
  String get errGiftNotFound;

  /// No description provided for @errGiftRedeemed.
  ///
  /// In ru, this message translates to:
  /// **'Этот подарок уже активирован'**
  String get errGiftRedeemed;

  /// No description provided for @errGiftExpired.
  ///
  /// In ru, this message translates to:
  /// **'Срок активации подарка истёк — обратитесь в зал'**
  String get errGiftExpired;

  /// No description provided for @errApplyClosed.
  ///
  /// In ru, this message translates to:
  /// **'Заявки на этот турнир уже не принимаются'**
  String get errApplyClosed;

  /// No description provided for @errEntryConfirmed.
  ///
  /// In ru, this message translates to:
  /// **'Тренер уже подтвердил участие — отказаться можно через тренера'**
  String get errEntryConfirmed;

  /// No description provided for @errTournamentNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Турнир не найден или уже скрыт'**
  String get errTournamentNotFound;

  /// No description provided for @errGiftPlanMissing.
  ///
  /// In ru, this message translates to:
  /// **'Тариф подарка удалён — обратитесь в зал'**
  String get errGiftPlanMissing;

  /// No description provided for @errTooManyChildren.
  ///
  /// In ru, this message translates to:
  /// **'Можно добавить не больше 10 детей'**
  String get errTooManyChildren;

  /// No description provided for @s19PayMethod.
  ///
  /// In ru, this message translates to:
  /// **'Способ оплаты'**
  String get s19PayMethod;

  /// No description provided for @s19WeightHint.
  ///
  /// In ru, this message translates to:
  /// **'70 кг'**
  String get s19WeightHint;

  /// No description provided for @s19WelcomeBack.
  ///
  /// In ru, this message translates to:
  /// **'С возвращением'**
  String get s19WelcomeBack;
}

class _SDelegate extends LocalizationsDelegate<S> {
  const _SDelegate();

  @override
  Future<S> load(Locale locale) {
    return SynchronousFuture<S>(lookupS(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['kk', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_SDelegate old) => false;
}

S lookupS(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'kk':
      return SKk();
    case 'ru':
      return SRu();
  }

  throw FlutterError(
    'S.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
