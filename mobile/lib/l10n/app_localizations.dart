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

  /// No description provided for @errFreezeLimit.
  ///
  /// In ru, this message translates to:
  /// **'Лимит заморозок по этому абонементу исчерпан'**
  String get errFreezeLimit;

  /// No description provided for @errFreezePending.
  ///
  /// In ru, this message translates to:
  /// **'Запрос на заморозку уже отправлен'**
  String get errFreezePending;

  /// No description provided for @errFreezeDays.
  ///
  /// In ru, this message translates to:
  /// **'Недопустимое число дней заморозки'**
  String get errFreezeDays;

  /// No description provided for @errFreezePast.
  ///
  /// In ru, this message translates to:
  /// **'Дата начала не может быть в прошлом'**
  String get errFreezePast;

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

  /// No description provided for @statusFrozen.
  ///
  /// In ru, this message translates to:
  /// **'Заморожен'**
  String get statusFrozen;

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

  /// No description provided for @streakFreezes.
  ///
  /// In ru, this message translates to:
  /// **'Заморозок стрика: {n}'**
  String streakFreezes(String n);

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

  /// No description provided for @beltLabel.
  ///
  /// In ru, this message translates to:
  /// **'Пояс'**
  String get beltLabel;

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

  /// No description provided for @newBelt.
  ///
  /// In ru, this message translates to:
  /// **'Новый пояс: {name}!'**
  String newBelt(String name);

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

  /// No description provided for @freezeUpTo.
  ///
  /// In ru, this message translates to:
  /// **'Заморозка: {n} раз до {days} дн.'**
  String freezeUpTo(String n, String days);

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

  /// No description provided for @freezeAction.
  ///
  /// In ru, this message translates to:
  /// **'Заморозить'**
  String get freezeAction;

  /// No description provided for @freezeTitle.
  ///
  /// In ru, this message translates to:
  /// **'Заморозка абонемента'**
  String get freezeTitle;

  /// No description provided for @freezeSub.
  ///
  /// In ru, this message translates to:
  /// **'Срок абонемента сдвинется на время заморозки. Администратор подтвердит запрос.'**
  String get freezeSub;

  /// No description provided for @freezeDaysLabel.
  ///
  /// In ru, this message translates to:
  /// **'На сколько дней (до {max})'**
  String freezeDaysLabel(String max);

  /// No description provided for @freezeFrom.
  ///
  /// In ru, this message translates to:
  /// **'С какого дня'**
  String get freezeFrom;

  /// No description provided for @freezeReason.
  ///
  /// In ru, this message translates to:
  /// **'Причина (необязательно)'**
  String get freezeReason;

  /// No description provided for @freezeSendBtn.
  ///
  /// In ru, this message translates to:
  /// **'Отправить запрос'**
  String get freezeSendBtn;

  /// No description provided for @freezeSent.
  ///
  /// In ru, this message translates to:
  /// **'Запрос отправлен — ждите подтверждения'**
  String get freezeSent;

  /// No description provided for @freezePendingNote.
  ///
  /// In ru, this message translates to:
  /// **'Запрос на заморозку на рассмотрении'**
  String get freezePendingNote;

  /// No description provided for @freezeRevoke.
  ///
  /// In ru, this message translates to:
  /// **'Отозвать запрос'**
  String get freezeRevoke;

  /// No description provided for @freezeRevoked.
  ///
  /// In ru, this message translates to:
  /// **'Запрос отозван'**
  String get freezeRevoked;

  /// No description provided for @freezesUsedOf.
  ///
  /// In ru, this message translates to:
  /// **'Заморозок использовано: {used} из {limit}'**
  String freezesUsedOf(String used, String limit);

  /// No description provided for @frozenUntilDate.
  ///
  /// In ru, this message translates to:
  /// **'Заморожен до {date}'**
  String frozenUntilDate(String date);

  /// No description provided for @freezeStatusPending.
  ///
  /// In ru, this message translates to:
  /// **'На рассмотрении'**
  String get freezeStatusPending;

  /// No description provided for @freezeStatusApproved.
  ///
  /// In ru, this message translates to:
  /// **'Подтверждена'**
  String get freezeStatusApproved;

  /// No description provided for @freezeStatusRejected.
  ///
  /// In ru, this message translates to:
  /// **'Отклонена'**
  String get freezeStatusRejected;

  /// No description provided for @freezeStatusEnded.
  ///
  /// In ru, this message translates to:
  /// **'Завершена'**
  String get freezeStatusEnded;

  /// No description provided for @freezeHistory.
  ///
  /// In ru, this message translates to:
  /// **'Заморозки'**
  String get freezeHistory;

  /// No description provided for @freezeNotAvailable.
  ///
  /// In ru, this message translates to:
  /// **'Заморозка недоступна для этого абонемента'**
  String get freezeNotAvailable;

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

  /// No description provided for @tabBelts.
  ///
  /// In ru, this message translates to:
  /// **'Пояса'**
  String get tabBelts;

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

  /// No description provided for @currentBelt.
  ///
  /// In ru, this message translates to:
  /// **'Ваш пояс'**
  String get currentBelt;

  /// No description provided for @beltToNext.
  ///
  /// In ru, this message translates to:
  /// **'До пояса «{name}»: ещё {n}'**
  String beltToNext(String name, String n);

  /// No description provided for @beltTop.
  ///
  /// In ru, this message translates to:
  /// **'Высший пояс — вы легенда!'**
  String get beltTop;

  /// No description provided for @beltVisitsFrom.
  ///
  /// In ru, this message translates to:
  /// **'от {n} тренировок'**
  String beltVisitsFrom(String n);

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
  /// **'ИИ составит неделю с учётом вашего расписания в зале: занятия секций останутся на своих местах, в свободные дни добавим ОФП и отдых.'**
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
  /// **'Дома'**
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
