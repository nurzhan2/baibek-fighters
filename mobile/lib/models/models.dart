import '../core/format.dart';
import 'client_features.dart';

int _i(dynamic v, [int d = 0]) => (v as num?)?.toInt() ?? d;
double? _d(dynamic v) => (v as num?)?.toDouble();
String _s(dynamic v, [String d = '']) => v == null ? d : v.toString();
List<Map<String, dynamic>> _list(dynamic v) => ((v as List?) ?? const []).cast<Map<String, dynamic>>();
List<int> _ints(dynamic v) => ((v as List?) ?? const []).map((e) => (e as num).toInt()).toList();

class UserInfo {
  final int id;
  final String phone;
  final String lang;
  final bool onboarded;
  final bool pushEnabled;
  final bool hideFromLeaderboard;
  final String referralCode;

  /// false — версия юридических документов выросла, нужно подтвердить согласие заново
  final bool consentOk;

  const UserInfo({
    required this.id,
    required this.phone,
    this.lang = 'ru',
    this.onboarded = false,
    this.pushEnabled = true,
    this.hideFromLeaderboard = false,
    this.referralCode = '',
    this.consentOk = true,
  });

  factory UserInfo.fromJson(Map<String, dynamic> j) => UserInfo(
        id: _i(j['id']),
        phone: _s(j['phone']),
        lang: _s(j['lang'], 'ru'),
        onboarded: j['onboarded'] == true,
        pushEnabled: j['push_enabled'] != false,
        hideFromLeaderboard: j['hide_from_leaderboard'] == true,
        referralCode: _s(j['referral_code']),
        consentOk: j['consent_ok'] != false, // поля нет (старый сервер) — считаем, что согласие есть
      );

  UserInfo copyWith({String? phone, String? lang, bool? onboarded, bool? pushEnabled, bool? hideFromLeaderboard, bool? consentOk}) => UserInfo(
        id: id,
        phone: phone ?? this.phone,
        lang: lang ?? this.lang,
        onboarded: onboarded ?? this.onboarded,
        pushEnabled: pushEnabled ?? this.pushEnabled,
        hideFromLeaderboard: hideFromLeaderboard ?? this.hideFromLeaderboard,
        referralCode: referralCode,
        consentOk: consentOk ?? this.consentOk,
      );
}

class Profile {
  final int id;
  final bool isChild;
  final String name;
  final String? avatarUrl;
  final String? birthDate;
  final String? gender;
  final int? heightCm;
  final double? weightKg;
  final String? experience;
  final String? goal;
  final List<int> sectionIds;
  final double? targetWeightKg;
  final String? targetDate;
  final String? weightClass;

  const Profile({
    required this.id,
    this.isChild = false,
    this.name = '',
    this.avatarUrl,
    this.birthDate,
    this.gender,
    this.heightCm,
    this.weightKg,
    this.experience,
    this.goal,
    this.sectionIds = const [],
    this.targetWeightKg,
    this.targetDate,
    this.weightClass,
  });

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: _i(j['id']),
        isChild: j['is_child'] == true,
        name: _s(j['name']),
        avatarUrl: j['avatar_url'] as String?,
        birthDate: j['birth_date'] as String?,
        gender: j['gender'] as String?,
        heightCm: (j['height_cm'] as num?)?.toInt(),
        weightKg: _d(j['weight_kg']),
        experience: j['experience'] as String?,
        goal: j['goal'] as String?,
        sectionIds: _ints(j['section_ids']),
        targetWeightKg: _d(j['target_weight_kg']),
        targetDate: j['target_date'] as String?,
        weightClass: j['weight_class'] as String?,
      );

  String get firstName => name.trim().isEmpty ? '' : name.trim().split(' ').first;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'BF';
    return parts.take(2).map((e) => e[0].toUpperCase()).join();
  }

  Profile copyWith({
    String? name,
    String? avatarUrl,
    String? birthDate,
    String? gender,
    int? heightCm,
    double? weightKg,
    String? experience,
    String? goal,
    List<int>? sectionIds,
    double? targetWeightKg,
    String? targetDate,
    String? weightClass,
  }) =>
      Profile(
        id: id,
        isChild: isChild,
        name: name ?? this.name,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        birthDate: birthDate ?? this.birthDate,
        gender: gender ?? this.gender,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        experience: experience ?? this.experience,
        goal: goal ?? this.goal,
        sectionIds: sectionIds ?? this.sectionIds,
        targetWeightKg: targetWeightKg ?? this.targetWeightKg,
        targetDate: targetDate ?? this.targetDate,
        weightClass: weightClass ?? this.weightClass,
      );
}

class MeData {
  final UserInfo user;
  final List<Profile> profiles;
  final int discountPercent;

  /// актуальная версия документов (`legal_version`), если сервер её прислал
  final String legalVersion;
  const MeData(this.user, this.profiles, this.discountPercent, {this.legalVersion = ''});

  factory MeData.fromJson(Map<String, dynamic> j) {
    var user = UserInfo.fromJson(j['user'] as Map<String, dynamic>);
    // consent_ok может прийти и на верхнем уровне ответа /me
    if (j['consent_ok'] is bool) user = user.copyWith(consentOk: j['consent_ok'] as bool);
    final lv = _s(j['legal_version'], _s((j['user'] as Map)['legal_version']));
    return MeData(user, _list(j['profiles']).map(Profile.fromJson).toList(), _i(j['discount_percent']), legalVersion: lv);
  }
}

/// Конфиг приложения из админки (GET /app/config, s9 CMS): бренд, контакты, часы, реквизиты, тексты зала,
/// фото-слоты, переопределённые строки. Кэшируется на устройстве ([toJson] = исходный JSON сервера).
class AppConfig {
  final String version;
  final String gymName;
  final String? logoUrl;
  /// `brand.palette` как прислал сервер (градиент CTA и шапка считаются из акцента на сервере)
  final Map<String, dynamic>? palette;
  final String address;
  final String addressKk;
  final String mapUrl;
  final String lat;
  final String lng;
  final List<String> phones;
  final String whatsapp;
  final String instagram;
  final String telegram;
  /// Пн…Вс, «07:00–22:00»; пусто — выходной
  final List<String> hours;
  final String hoursNote;
  final Map<String, String> legal;
  final Map<String, String> texts;
  /// слот фото → URL (`login_hero`, `qr_bg`, `sec_mma`…); нет — встроенное фото
  final Map<String, String> slots;
  /// ключ строки l10n → {ru, kk}
  final Map<String, Map<String, String>> strings;
  final bool aiEnabled;
  final int aiPriceMonthly;
  final int aiPriceYearly;
  final int bookingCancelHours;
  final int weeklyStreakNorm;
  final int refreshMinutes;

  /// Принудительное обновление (блок `app` конфига): пусто — ограничений нет.
  final String minVersion;
  final String minStaffVersion;
  final String updateUrlAndroid;
  final String updateUrlIos;

  /// версия юридических документов; уходит на сервер вместе с согласием
  final String legalVersion;
  final Map<String, dynamic> raw;

  const AppConfig({
    this.version = '',
    this.gymName = 'BAIBEK FIGHTERS',
    this.logoUrl,
    this.palette,
    this.address = '',
    this.addressKk = '',
    this.mapUrl = '',
    this.lat = '',
    this.lng = '',
    this.phones = const [],
    this.whatsapp = '',
    this.instagram = '',
    this.telegram = '',
    this.hours = const [],
    this.hoursNote = '',
    this.legal = const {},
    this.texts = const {},
    this.slots = const {},
    this.strings = const {},
    this.aiEnabled = false,
    this.aiPriceMonthly = 0,
    this.aiPriceYearly = 0,
    this.bookingCancelHours = 2,
    this.weeklyStreakNorm = 2,
    this.refreshMinutes = 15,
    this.minVersion = '',
    this.minStaffVersion = '',
    this.updateUrlAndroid = '',
    this.updateUrlIos = '',
    this.legalVersion = '',
    this.raw = const {},
  });

  static Map<String, String> _strMap(dynamic v) =>
      v is Map ? {for (final e in v.entries) if (e.value != null) e.key.toString(): e.value.toString()} : {};

  factory AppConfig.fromJson(Map<String, dynamic> j) {
    final brand = (j['brand'] as Map?)?.cast<String, dynamic>() ?? const {};
    final c = (j['contacts'] as Map?)?.cast<String, dynamic>() ?? const {};
    final h = (j['hours'] as Map?)?.cast<String, dynamic>() ?? const {};
    final ai = (j['ai'] as Map?)?.cast<String, dynamic>() ?? const {};
    final app = (j['app'] as Map?)?.cast<String, dynamic>() ?? const {};
    final upd = app['update_url'];
    final logo = _s(brand['logo_url']);
    final days = ((h['days'] as List?) ?? const []).map((e) => _s(e)).toList();
    final strings = <String, Map<String, String>>{};
    (j['strings'] as Map?)?.forEach((k, v) => strings[k.toString()] = _strMap(v));
    return AppConfig(
      version: _s(j['version']),
      gymName: _s(brand['name'], 'BAIBEK FIGHTERS'),
      logoUrl: logo.isEmpty ? null : logo,
      palette: (brand['palette'] as Map?)?.cast<String, dynamic>(),
      address: _s(c['address']),
      addressKk: _s(c['address_kk']),
      mapUrl: _s(c['map_url']),
      lat: _s(c['lat']),
      lng: _s(c['lng']),
      phones: ((c['phones'] as List?) ?? const []).map((e) => _s(e)).where((e) => e.isNotEmpty).toList(),
      whatsapp: _s(c['whatsapp']),
      instagram: _s(c['instagram']),
      telegram: _s(c['telegram']),
      hours: days.length == 7 ? days : const [],
      hoursNote: _s(h['note']),
      legal: _strMap(j['legal']),
      texts: _strMap(j['texts']),
      slots: _strMap(j['slots']),
      strings: strings,
      aiEnabled: ai['enabled'] == true,
      aiPriceMonthly: _i(ai['price_monthly']),
      aiPriceYearly: _i(ai['price_yearly']),
      bookingCancelHours: _i(j['booking_cancel_hours'], 2),
      weeklyStreakNorm: _i(j['weekly_streak_norm'], 2),
      refreshMinutes: _i(j['refresh_minutes'], 15).clamp(1, 1440),
      minVersion: _s(app['min_version']),
      minStaffVersion: _s(app['min_staff_version']),
      updateUrlAndroid: upd is Map ? _s(upd['android']) : '',
      updateUrlIos: upd is Map ? _s(upd['ios']) : '',
      legalVersion: _s(app['legal_version']),
      raw: j,
    );
  }

  Map<String, dynamic> toJson() => raw;

  /// Переопределённая в админке строка (kk → если пусто, ru → иначе null = строка из сборки).
  String? text(String key, String lang) {
    final v = strings[key];
    if (v == null) return null;
    final t = (lang == 'kk' ? v['kk'] : null) ?? v['ru'];
    return (t == null || t.isEmpty) ? null : t;
  }

  /// Текст зала (`about_text`, `rules_text`, `offer_text`, `privacy_text`) на языке клиента.
  String doc(String key, String lang) {
    final kk = texts['${key}_kk'] ?? '';
    return lang == 'kk' && kk.trim().isNotEmpty ? kk : (texts[key] ?? '');
  }

  String addressFor(String lang) => lang == 'kk' && addressKk.isNotEmpty ? addressKk : address;

  // совместимость со старыми экранами
  String get aboutText => texts['about_text'] ?? '';
  String get contactPhone => phones.isEmpty ? '' : phones.first;
  String get contactAddress => address;
  String get contactInstagram => instagram;

  bool get hasContacts => address.isNotEmpty || phones.isNotEmpty || whatsapp.isNotEmpty || instagram.isNotEmpty || telegram.isNotEmpty;
  bool get hasHours => hours.any((h) => h.isNotEmpty);
  bool get hasLegal => (legal['legal_name'] ?? '').isNotEmpty || (legal['bin'] ?? '').isNotEmpty;
}

class Membership {
  final int id;
  final int profileId;
  final int? planId;
  final String name;
  final List<int> sectionIds;
  final String status; // active|expired|exhausted|closed
  final int? visitsTotal;
  final int? visitsLeft;
  final String? startsOn;
  final String? endsOn;
  final int durationDays;
  final int? daysLeft;

  const Membership({
    required this.id,
    required this.profileId,
    this.planId,
    required this.name,
    this.sectionIds = const [],
    required this.status,
    this.visitsTotal,
    this.visitsLeft,
    this.startsOn,
    this.endsOn,
    this.durationDays = 30,
    this.daysLeft,
  });

  factory Membership.fromJson(Map<String, dynamic> j) => Membership(
        id: _i(j['id']),
        profileId: _i(j['profile_id']),
        planId: (j['plan_id'] as num?)?.toInt(),
        name: _s(j['name']),
        sectionIds: _ints(j['section_ids']),
        status: _s(j['status'], 'active'),
        visitsTotal: (j['visits_total'] as num?)?.toInt(),
        visitsLeft: (j['visits_left'] as num?)?.toInt(),
        startsOn: j['starts_on'] as String?,
        endsOn: j['ends_on'] as String?,
        durationDays: _i(j['duration_days'], 30),
        daysLeft: (j['days_left'] as num?)?.toInt(),
      );

  bool get unlimited => visitsTotal == null;
  int get visitsUsed => unlimited ? 0 : (visitsTotal! - (visitsLeft ?? 0)).clamp(0, visitsTotal!);
  bool get isActive => status == 'active';

  /// Доля заполнения кольца (7/12 → 0.58). У безлимита кольцо полное.
  double get progress => unlimited ? 1 : (visitsTotal == 0 ? 0 : visitsUsed / visitsTotal!);

  Membership copyWith({int? visitsLeft, String? status}) =>
      Membership(
        id: id,
        profileId: profileId,
        planId: planId,
        name: name,
        sectionIds: sectionIds,
        status: status ?? this.status,
        visitsTotal: visitsTotal,
        visitsLeft: visitsLeft ?? this.visitsLeft,
        startsOn: startsOn,
        endsOn: endsOn,
        durationDays: durationDays,
        daysLeft: daysLeft,
      );
}

class Streak {
  final int current;
  final int best;
  final int weekCurrent;
  final int weekBest;
  final String? lastAttendance;
  final int weeklyNorm;

  const Streak({
    this.current = 0,
    this.best = 0,
    this.weekCurrent = 0,
    this.weekBest = 0,
    this.lastAttendance,
    this.weeklyNorm = 2,
  });

  factory Streak.fromJson(Map<String, dynamic> j) => Streak(
        current: _i(j['current']),
        best: _i(j['best']),
        weekCurrent: _i(j['week_current']),
        weekBest: _i(j['week_best']),
        lastAttendance: j['last_attendance'] as String?,
        weeklyNorm: _i(j['weekly_norm'], 2),
      );
}

class WeekDay {
  final String date;
  final int weekday;
  final bool trained;
  final bool today;
  const WeekDay({required this.date, required this.weekday, required this.trained, required this.today});

  factory WeekDay.fromJson(Map<String, dynamic> j) =>
      WeekDay(date: _s(j['date']), weekday: _i(j['weekday']), trained: j['trained'] == true, today: j['today'] == true);
}

class SectionRef {
  final int id;
  final String name;
  final String color;
  final bool requiresBooking;
  const SectionRef({required this.id, required this.name, this.color = '#E10600', this.requiresBooking = false});

  factory SectionRef.fromJson(Map<String, dynamic> j) =>
      SectionRef(id: _i(j['id']), name: _s(j['name']), color: _s(j['color'], '#E10600'), requiresBooking: j['requires_booking'] == true);
}

class BookingRef {
  final int id;
  final String status; // booked|waitlist
  const BookingRef(this.id, this.status);
}

class ScheduleItem {
  final int slotId;
  final String date;
  final int weekday;
  final String startTime;
  final String endTime;
  final DateTime startsAt;
  final DateTime endsAt;
  final SectionRef section;
  final int? trainerId;
  final String? trainerName;
  final String? trainerPhoto;
  final String room;
  final int capacity;
  final int booked;
  final bool cancelled;
  /// изменено на эту дату (время/тренер/зал уже подставлены), [note] — комментарий зала
  final bool changed;
  final String note;
  final BookingRef? myBooking;
  final int? minutesUntil;

  const ScheduleItem({
    required this.slotId,
    required this.date,
    required this.weekday,
    required this.startTime,
    required this.endTime,
    required this.startsAt,
    required this.endsAt,
    required this.section,
    this.trainerId,
    this.trainerName,
    this.trainerPhoto,
    this.room = '',
    this.capacity = 0,
    this.booked = 0,
    this.cancelled = false,
    this.changed = false,
    this.note = '',
    this.myBooking,
    this.minutesUntil,
  });

  factory ScheduleItem.fromJson(Map<String, dynamic> j) {
    final tr = j['trainer'] as Map<String, dynamic>?;
    final mb = j['my_booking'] as Map<String, dynamic>?;
    return ScheduleItem(
      slotId: _i(j['slot_id']),
      date: _s(j['date']),
      weekday: _i(j['weekday']),
      startTime: _s(j['start_time']),
      endTime: _s(j['end_time']),
      startsAt: DateTime.parse(_s(j['starts_at'])),
      endsAt: DateTime.parse(_s(j['ends_at'])),
      section: SectionRef.fromJson(j['section'] as Map<String, dynamic>),
      trainerId: (tr?['id'] as num?)?.toInt(),
      trainerName: tr?['name'] as String?,
      trainerPhoto: tr?['photo_url'] as String?,
      room: _s(j['room']),
      changed: j['changed'] == true,
      note: _s(j['note']),
      capacity: _i(j['capacity']),
      booked: _i(j['booked']),
      cancelled: j['cancelled'] == true,
      myBooking: mb == null ? null : BookingRef(_i(mb['id']), _s(mb['status'], 'booked')),
      minutesUntil: (j['minutes_until'] as num?)?.toInt(),
    );
  }

  int get freeSpots => (capacity - booked).clamp(0, 9999);
  bool get isFull => capacity > 0 && booked >= capacity;
  bool get started => DateTime.now().isAfter(startsAt);

  ScheduleItem withBooking(BookingRef? b, {int bookedDelta = 0}) => ScheduleItem(
        slotId: slotId,
        date: date,
        weekday: weekday,
        startTime: startTime,
        endTime: endTime,
        startsAt: startsAt,
        endsAt: endsAt,
        section: section,
        trainerId: trainerId,
        trainerName: trainerName,
        trainerPhoto: trainerPhoto,
        room: room,
        capacity: capacity,
        booked: booked + bookedDelta,
        cancelled: cancelled,
        myBooking: b,
        minutesUntil: minutesUntil,
      );
}

class Booking {
  final int id;
  final int slotId;
  final String date;
  final String status;
  final int? waitlistPosition;
  final String startTime;
  final String endTime;
  final String sectionName;
  final String trainer;
  final String room;

  const Booking({
    required this.id,
    required this.slotId,
    required this.date,
    required this.status,
    this.waitlistPosition,
    required this.startTime,
    required this.endTime,
    required this.sectionName,
    this.trainer = '',
    this.room = '',
  });

  factory Booking.fromJson(Map<String, dynamic> j) => Booking(
        id: _i(j['id']),
        slotId: _i(j['slot_id']),
        date: _s(j['date']),
        status: _s(j['status'], 'booked'),
        waitlistPosition: (j['waitlist_position'] as num?)?.toInt(),
        startTime: _s(j['start_time']),
        endTime: _s(j['end_time']),
        sectionName: _s((j['section'] as Map?)?['name']),
        trainer: _s(j['trainer']),
        room: _s(j['room']),
      );

  DateTime get startsAt {
    final d = parseDate(date);
    final t = startTime.split(':');
    return DateTime(d.year, d.month, d.day, int.parse(t[0]), int.parse(t[1]));
  }
}

class NewsItem {
  final int id;
  final String kind; // news | banner
  final String title;
  final String titleKk;
  final String body;
  final String bodyKk;
  final String? imageUrl;
  final String? linkUrl;
  final String buttonLabel;
  final String buttonLabelKk;
  final String? createdAt;
  const NewsItem({required this.id, required this.title, this.kind = 'news', this.titleKk = '', this.body = '', this.bodyKk = '', this.imageUrl, this.linkUrl, this.buttonLabel = '', this.buttonLabelKk = '', this.createdAt});

  factory NewsItem.fromJson(Map<String, dynamic> j) => NewsItem(
        id: _i(j['id']),
        kind: _s(j['kind'], 'news'),
        title: _s(j['title']),
        titleKk: _s(j['title_kk']),
        body: _s(j['body']),
        bodyKk: _s(j['body_kk']),
        imageUrl: j['image_url'] as String?,
        linkUrl: j['link_url'] as String?,
        buttonLabel: _s(j['button_label']),
        buttonLabelKk: _s(j['button_label_kk']),
        createdAt: j['created_at'] as String?,
      );

  bool get isBanner => kind == 'banner';
  String titleFor(String lang) => lang == 'kk' && titleKk.isNotEmpty ? titleKk : title;
  String bodyFor(String lang) => lang == 'kk' && bodyKk.isNotEmpty ? bodyKk : body;
  String buttonFor(String lang) => lang == 'kk' && buttonLabelKk.isNotEmpty ? buttonLabelKk : buttonLabel;
}

class HomeData {
  final Profile profile;
  final Membership? membership;
  final int membershipsCount;
  final Streak streak;
  final List<WeekDay> week;
  final ScheduleItem? nextClass;
  final List<NewsItem> news;
  final int unreadNotifications;
  final int totalVisits;
  /// s18: праздничная карточка, «Как прошла тренировка?», подарки на номер клиента, ещё не активированные
  final BirthdayCard? birthday;
  final RatePrompt? ratePrompt;
  final int giftsReceived;

  const HomeData({
    required this.profile,
    this.membership,
    this.membershipsCount = 0,
    required this.streak,
    required this.week,
    this.nextClass,
    this.news = const [],
    this.unreadNotifications = 0,
    this.totalVisits = 0,
    this.birthday,
    this.ratePrompt,
    this.giftsReceived = 0,
  });

  factory HomeData.fromJson(Map<String, dynamic> j) => HomeData(
        profile: Profile.fromJson(j['profile'] as Map<String, dynamic>),
        membership: j['membership'] == null ? null : Membership.fromJson(j['membership'] as Map<String, dynamic>),
        membershipsCount: _i(j['memberships_count']),
        streak: Streak.fromJson((j['streak'] as Map<String, dynamic>?) ?? const {}),
        week: _list(j['week']).map(WeekDay.fromJson).toList(),
        nextClass: j['next_class'] == null ? null : ScheduleItem.fromJson(j['next_class'] as Map<String, dynamic>),
        news: _list(j['news']).map(NewsItem.fromJson).toList(),
        unreadNotifications: _i(j['unread_notifications']),
        totalVisits: _i(j['total_visits']),
        birthday: j['birthday'] == null ? null : BirthdayCard.fromJson(j['birthday'] as Map<String, dynamic>),
        ratePrompt: j['rate_prompt'] == null ? null : RatePrompt.fromJson(j['rate_prompt'] as Map<String, dynamic>),
        giftsReceived: _i(j['gifts_received']),
      );

  /// [clearRatePrompt] — карточку оценки закрыли (оценили или «не сейчас»).
  HomeData copyWith({Membership? membership, Streak? streak, List<WeekDay>? week, int? totalVisits, int? unreadNotifications, Profile? profile, bool clearRatePrompt = false, int? giftsReceived}) =>
      HomeData(
        birthday: birthday,
        ratePrompt: clearRatePrompt ? null : ratePrompt,
        giftsReceived: giftsReceived ?? this.giftsReceived,
        profile: profile ?? this.profile,
        membership: membership ?? this.membership,
        membershipsCount: membershipsCount,
        streak: streak ?? this.streak,
        week: week ?? this.week,
        nextClass: nextClass,
        news: news,
        unreadNotifications: unreadNotifications ?? this.unreadNotifications,
        totalVisits: totalVisits ?? this.totalVisits,
      );
}

class Section {
  final int id;
  final String name;
  final String nameKk;
  final String description;
  final String descriptionKk;
  final String? photoUrl;
  final int? ageMin;
  final int? ageMax;
  final String color;
  final String icon;
  final int capacity;
  final bool requiresBooking;
  final bool isKids;
  final List<int> trainerIds;

  const Section({
    required this.id,
    required this.name,
    this.nameKk = '',
    this.description = '',
    this.descriptionKk = '',
    this.photoUrl,
    this.ageMin,
    this.ageMax,
    this.color = '#E10600',
    this.icon = 'sports_mma',
    this.capacity = 0,
    this.requiresBooking = false,
    this.isKids = false,
    this.trainerIds = const [],
  });

  factory Section.fromJson(Map<String, dynamic> j) => Section(
        id: _i(j['id']),
        name: _s(j['name']),
        nameKk: _s(j['name_kk']),
        description: _s(j['description']),
        descriptionKk: _s(j['description_kk']),
        photoUrl: j['photo_url'] as String?,
        ageMin: (j['age_min'] as num?)?.toInt(),
        ageMax: (j['age_max'] as num?)?.toInt(),
        color: _s(j['color'], '#E10600'),
        icon: _s(j['icon'], 'sports_mma'),
        capacity: _i(j['capacity']),
        requiresBooking: j['requires_booking'] == true,
        isKids: j['is_kids'] == true,
        trainerIds: _ints(j['trainer_ids']),
      );

  String nameFor(String lang) => lang == 'kk' && nameKk.isNotEmpty ? nameKk : name;
  String descriptionFor(String lang) => lang == 'kk' && descriptionKk.isNotEmpty ? descriptionKk : description;
}

class Trainer {
  final int id;
  final String name;
  final String bio;
  final String regalia;
  final String? photoUrl;
  final List<int> sectionIds;
  const Trainer({required this.id, required this.name, this.bio = '', this.regalia = '', this.photoUrl, this.sectionIds = const []});

  factory Trainer.fromJson(Map<String, dynamic> j) => Trainer(
        id: _i(j['id']),
        name: _s(j['name']),
        bio: _s(j['bio']),
        regalia: _s(j['regalia']),
        photoUrl: j['photo_url'] as String?,
        sectionIds: _ints(j['section_ids']),
      );
}

class Plan {
  final int id;
  final String name;
  final String nameKk;
  final String description;
  final String descriptionKk;
  final List<int> sectionIds;
  final String audience; // all | adults | kids
  final int price;
  final int? visits;
  final int durationDays;
  final bool startOnFirstVisit;
  /// акция: старая цена (зачёркнута) и ярлык; сервер присылает их только пока акция действует
  final int? oldPrice;
  final String promoLabel;
  final String promoLabelKk;

  const Plan({
    required this.id,
    required this.name,
    this.nameKk = '',
    this.description = '',
    this.descriptionKk = '',
    this.sectionIds = const [],
    this.audience = 'all',
    required this.price,
    this.visits,
    this.durationDays = 30,
    this.startOnFirstVisit = false,
    this.oldPrice,
    this.promoLabel = '',
    this.promoLabelKk = '',
  });

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
        id: _i(j['id']),
        name: _s(j['name']),
        nameKk: _s(j['name_kk']),
        description: _s(j['description']),
        descriptionKk: _s(j['description_kk']),
        sectionIds: _ints(j['section_ids']),
        audience: _s(j['audience'], 'all'),
        price: _i(j['price']),
        visits: (j['visits'] as num?)?.toInt(),
        durationDays: _i(j['duration_days'], 30),
        startOnFirstVisit: j['start_on_first_visit'] == true,
        oldPrice: (j['old_price'] as num?)?.toInt(),
        promoLabel: _s(j['promo_label']),
        promoLabelKk: _s(j['promo_label_kk']),
      );

  bool get unlimited => visits == null;
  bool get onPromo => oldPrice != null && oldPrice! > price;
  String nameFor(String lang) => lang == 'kk' && nameKk.isNotEmpty ? nameKk : name;
  String descriptionFor(String lang) => lang == 'kk' && descriptionKk.isNotEmpty ? descriptionKk : description;
  String promoFor(String lang) => lang == 'kk' && promoLabelKk.isNotEmpty ? promoLabelKk : promoLabel;
}

class Payment {
  final int id;
  final int profileId;
  final int? planId;
  final String planName;
  final int? membershipId;
  final int amount;
  final String method;
  final String status;
  final DateTime? createdAt;
  final DateTime? paidAt;
  /// s18: скидка в тенге (промокод/реферальная) и платёж за подарок
  final int discount;
  final bool gift;

  const Payment({
    this.discount = 0,
    this.gift = false,
    required this.id,
    required this.profileId,
    this.planId,
    this.planName = '',
    this.membershipId,
    required this.amount,
    this.method = 'mock',
    this.status = 'paid',
    this.createdAt,
    this.paidAt,
  });

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
        id: _i(j['id']),
        profileId: _i(j['profile_id']),
        planId: (j['plan_id'] as num?)?.toInt(),
        planName: _s(j['plan_name']),
        membershipId: (j['membership_id'] as num?)?.toInt(),
        amount: _i(j['amount']),
        method: _s(j['method'], 'mock'),
        status: _s(j['status'], 'paid'),
        createdAt: j['created_at'] == null ? null : DateTime.tryParse(_s(j['created_at'])),
        paidAt: j['paid_at'] == null ? null : DateTime.tryParse(_s(j['paid_at'])),
        discount: _i(j['discount']),
        gift: j['gift'] == true,
      );
}

class PaymentResult {
  final Payment payment;
  final String? redirectUrl;
  final Membership? membership;
  const PaymentResult(this.payment, this.redirectUrl, this.membership);
}

class Attendance {
  final int id;
  final String date;
  final DateTime checkedAt;
  final SectionRef? section;
  final String method;
  final int? rating;

  const Attendance({required this.id, required this.date, required this.checkedAt, this.section, this.method = 'qr', this.rating});

  factory Attendance.fromJson(Map<String, dynamic> j) => Attendance(
        id: _i(j['id']),
        date: _s(j['date']),
        checkedAt: DateTime.parse(_s(j['checked_at'])),
        section: j['section'] == null ? null : SectionRef.fromJson(j['section'] as Map<String, dynamic>),
        method: _s(j['method'], 'qr'),
        rating: (j['rating'] as num?)?.toInt(),
      );

  Attendance withRating(int stars) =>
      Attendance(id: id, date: date, checkedAt: checkedAt, section: section, method: method, rating: stars);
}

class AttendancePage {
  final int total;
  final List<Attendance> items;
  const AttendancePage(this.total, this.items);
}

class Achievement {
  final String code;
  final String title;
  final String titleKk;
  final String description;
  final String descriptionKk;
  final String icon;
  final bool earned;
  final DateTime? earnedAt;

  const Achievement({
    required this.code,
    required this.title,
    this.titleKk = '',
    this.description = '',
    this.descriptionKk = '',
    this.icon = 'emoji_events',
    this.earned = false,
    this.earnedAt,
  });

  factory Achievement.fromJson(Map<String, dynamic> j) => Achievement(
        code: _s(j['code']),
        title: _s(j['title']),
        titleKk: _s(j['title_kk']),
        description: _s(j['description']),
        descriptionKk: _s(j['description_kk']),
        icon: _s(j['icon'], 'emoji_events'),
        earned: j['earned'] == true,
        earnedAt: j['earned_at'] == null ? null : DateTime.tryParse(_s(j['earned_at'])),
      );

  String titleFor(String lang) => lang == 'kk' && titleKk.isNotEmpty ? titleKk : title;
  String descriptionFor(String lang) => lang == 'kk' && descriptionKk.isNotEmpty ? descriptionKk : description;
}

class LeaderboardEntry {
  final int rank;
  final int profileId;
  final String name;
  final String? avatarUrl;
  final int visits;
  final bool me;
  const LeaderboardEntry({required this.rank, required this.profileId, required this.name, this.avatarUrl, required this.visits, this.me = false});

  factory LeaderboardEntry.fromJson(Map<String, dynamic> j) => LeaderboardEntry(
        rank: _i(j['rank']),
        profileId: _i(j['profile_id']),
        name: _s(j['name']),
        avatarUrl: j['avatar_url'] as String?,
        visits: _i(j['visits']),
        me: j['me'] == true,
      );
}

class Leaderboard {
  final String month;
  final List<LeaderboardEntry> items;
  final int? myRank;
  final int myVisits;
  final bool hidden;
  const Leaderboard({required this.month, required this.items, this.myRank, this.myVisits = 0, this.hidden = false});

  factory Leaderboard.fromJson(Map<String, dynamic> j) {
    final me = j['me'] as Map<String, dynamic>?;
    return Leaderboard(
      month: _s(j['month']),
      items: _list(j['items']).map(LeaderboardEntry.fromJson).toList(),
      myRank: (me?['rank'] as num?)?.toInt(),
      myVisits: _i(me?['visits']),
      hidden: me?['hidden'] == true,
    );
  }
}

class AppNotification {
  final int id;
  final String kind;
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final bool read;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    this.body = '',
    this.data = const {},
    this.read = false,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: _i(j['id']),
        kind: _s(j['kind']),
        title: _s(j['title']),
        body: _s(j['body']),
        data: ((j['data'] as Map?) ?? const {}).cast<String, dynamic>(),
        read: j['read'] == true,
        createdAt: DateTime.tryParse(_s(j['created_at'])) ?? DateTime.now(),
      );

  AppNotification asRead() => AppNotification(id: id, kind: kind, title: title, body: body, data: data, read: true, createdAt: createdAt);
}

class WeightEntry {
  final int id;
  final String date;
  final double weightKg;
  final Map<String, double> measurements;
  final String note;
  const WeightEntry({required this.id, required this.date, required this.weightKg, this.measurements = const {}, this.note = ''});

  factory WeightEntry.fromJson(Map<String, dynamic> j) => WeightEntry(
        id: _i(j['id']),
        date: _s(j['date']),
        weightKg: _d(j['weight_kg']) ?? 0,
        measurements: ((j['measurements'] as Map?) ?? const {}).map((k, v) => MapEntry(k.toString(), (v as num).toDouble())),
        note: _s(j['note']),
      );
}

class WeightData {
  final List<WeightEntry> items;
  final double? targetWeightKg;
  final String? targetDate;
  final String? weightClass;
  const WeightData({this.items = const [], this.targetWeightKg, this.targetDate, this.weightClass});

  factory WeightData.fromJson(Map<String, dynamic> j) => WeightData(
        items: _list(j['items']).map(WeightEntry.fromJson).toList(),
        targetWeightKg: _d(j['target_weight_kg']),
        targetDate: j['target_date'] as String?,
        weightClass: j['weight_class'] as String?,
      );
}

class TargetResult {
  final double? targetWeightKg;
  final String? targetDate;
  final String? weightClass;
  final String? warning;
  const TargetResult({this.targetWeightKg, this.targetDate, this.weightClass, this.warning});

  factory TargetResult.fromJson(Map<String, dynamic> j) => TargetResult(
        targetWeightKg: _d(j['target_weight_kg']),
        targetDate: j['target_date'] as String?,
        weightClass: j['weight_class'] as String?,
        warning: j['warning'] as String?,
      );
}

class ReferralInfo {
  final String code;
  final int invited;
  final int rewarded;
  final int bonusVisitsEarned;
  final int friendDiscountPercent;
  final int referrerBonusVisits;
  final bool appliedCode;
  final int pendingBonusVisits;

  const ReferralInfo({
    required this.code,
    this.invited = 0,
    this.rewarded = 0,
    this.bonusVisitsEarned = 0,
    this.friendDiscountPercent = 10,
    this.referrerBonusVisits = 2,
    this.appliedCode = false,
    this.pendingBonusVisits = 0,
  });

  factory ReferralInfo.fromJson(Map<String, dynamic> j) => ReferralInfo(
        code: _s(j['code']),
        invited: _i(j['invited']),
        rewarded: _i(j['rewarded']),
        bonusVisitsEarned: _i(j['bonus_visits_earned']),
        friendDiscountPercent: _i(j['friend_discount_percent'], 10),
        referrerBonusVisits: _i(j['referrer_bonus_visits'], 2),
        appliedCode: j['applied_code'] == true,
        pendingBonusVisits: _i(j['pending_bonus_visits']),
      );
}

class QrToken {
  final String token;
  final DateTime expiresAt;
  final int refreshInSeconds;
  const QrToken(this.token, this.expiresAt, this.refreshInSeconds);

  factory QrToken.fromJson(Map<String, dynamic> j) => QrToken(
        _s(j['token']),
        DateTime.tryParse(_s(j['expires_at'])) ?? DateTime.now().add(const Duration(seconds: 60)),
        _i(j['refresh_in_seconds'], 30),
      );
}

class AuthSession {
  final bool isNew;
  final UserInfo user;
  const AuthSession(this.isNew, this.user);
}

/// Сегодняшняя дата зала строкой (используется в демо-данных и тестах).
String todayIso() => isoDate(almatyToday());
