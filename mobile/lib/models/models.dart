import '../core/format.dart';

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

  const UserInfo({
    required this.id,
    required this.phone,
    this.lang = 'ru',
    this.onboarded = false,
    this.pushEnabled = true,
    this.hideFromLeaderboard = false,
    this.referralCode = '',
  });

  factory UserInfo.fromJson(Map<String, dynamic> j) => UserInfo(
        id: _i(j['id']),
        phone: _s(j['phone']),
        lang: _s(j['lang'], 'ru'),
        onboarded: j['onboarded'] == true,
        pushEnabled: j['push_enabled'] != false,
        hideFromLeaderboard: j['hide_from_leaderboard'] == true,
        referralCode: _s(j['referral_code']),
      );

  UserInfo copyWith({String? phone, String? lang, bool? onboarded, bool? pushEnabled, bool? hideFromLeaderboard}) => UserInfo(
        id: id,
        phone: phone ?? this.phone,
        lang: lang ?? this.lang,
        onboarded: onboarded ?? this.onboarded,
        pushEnabled: pushEnabled ?? this.pushEnabled,
        hideFromLeaderboard: hideFromLeaderboard ?? this.hideFromLeaderboard,
        referralCode: referralCode,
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
  const MeData(this.user, this.profiles, this.discountPercent);

  factory MeData.fromJson(Map<String, dynamic> j) => MeData(
        UserInfo.fromJson(j['user'] as Map<String, dynamic>),
        _list(j['profiles']).map(Profile.fromJson).toList(),
        _i(j['discount_percent']),
      );
}

class Belt {
  final String code;
  final String name;
  final String nameKk;
  final int visits;
  const Belt({required this.code, required this.name, required this.nameKk, required this.visits});

  factory Belt.fromJson(Map<String, dynamic> j) =>
      Belt(code: _s(j['code']), name: _s(j['name']), nameKk: _s(j['name_kk'], _s(j['name'])), visits: _i(j['visits']));

  String title(String lang) => lang == 'kk' && nameKk.isNotEmpty ? nameKk : name;
}

class AppConfig {
  final String gymName;
  final String? logoUrl;
  /// Фирменные цвета из админки (#RRGGBB); пусто — цвета по ТЗ.
  final String colorPrimary;
  final String colorAccent;
  final String contactPhone;
  final String contactAddress;
  final String contactInstagram;
  final String aboutText;
  final int bookingCancelHours;
  final bool aiEnabled;
  final int weeklyStreakNorm;
  final int streakFreezesPerMonth;
  final List<Belt> belts;

  const AppConfig({
    this.gymName = 'BAIBEK FIGHTERS',
    this.logoUrl,
    this.colorPrimary = '',
    this.colorAccent = '',
    this.contactPhone = '',
    this.contactAddress = '',
    this.contactInstagram = '',
    this.aboutText = '',
    this.bookingCancelHours = 2,
    this.aiEnabled = false,
    this.weeklyStreakNorm = 2,
    this.streakFreezesPerMonth = 2,
    this.belts = const [],
  });

  factory AppConfig.fromJson(Map<String, dynamic> j) {
    final logo = _s(j['logo_url']);
    return AppConfig(
      gymName: _s(j['gym_name'], 'BAIBEK FIGHTERS'),
      logoUrl: logo.isEmpty ? null : logo,
      colorPrimary: _s(j['color_primary']),
      colorAccent: _s(j['color_accent']),
      contactPhone: _s(j['contact_phone']),
      contactAddress: _s(j['contact_address']),
      contactInstagram: _s(j['contact_instagram']),
      aboutText: _s(j['about_text']),
      bookingCancelHours: _i(j['booking_cancel_hours'], 2),
      aiEnabled: j['ai_enabled'] == true,
      weeklyStreakNorm: _i(j['weekly_streak_norm'], 2),
      streakFreezesPerMonth: _i(j['streak_freezes_per_month'], 2),
      belts: _list(j['belts']).map(Belt.fromJson).toList(),
    );
  }
}

class Membership {
  final int id;
  final int profileId;
  final int? planId;
  final String name;
  final List<int> sectionIds;
  final String status; // active|frozen|expired|exhausted|closed
  final int? visitsTotal;
  final int? visitsLeft;
  final String? startsOn;
  final String? endsOn;
  final int durationDays;
  final int? daysLeft;
  final int freezeLimit;
  final int freezesUsed;
  final int freezeMaxDays;
  final String? frozenUntil;
  final bool pendingFreeze;
  final List<Freeze> freezes;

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
    this.freezeLimit = 0,
    this.freezesUsed = 0,
    this.freezeMaxDays = 14,
    this.frozenUntil,
    this.pendingFreeze = false,
    this.freezes = const [],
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
        freezeLimit: _i(j['freeze_limit']),
        freezesUsed: _i(j['freezes_used']),
        freezeMaxDays: _i(j['freeze_max_days'], 14),
        frozenUntil: j['frozen_until'] as String?,
        pendingFreeze: j['pending_freeze'] == true,
        freezes: _list(j['freezes']).map(Freeze.fromJson).toList(),
      );

  bool get unlimited => visitsTotal == null;
  int get visitsUsed => unlimited ? 0 : (visitsTotal! - (visitsLeft ?? 0)).clamp(0, visitsTotal!);
  bool get isActive => status == 'active';

  /// Доля заполнения кольца (7/12 → 0.58). У безлимита кольцо полное.
  double get progress => unlimited ? 1 : (visitsTotal == 0 ? 0 : visitsUsed / visitsTotal!);

  bool get canFreeze => isActive && !pendingFreeze && freezesUsed < freezeLimit;

  Membership copyWith({int? visitsLeft, String? status, bool? pendingFreeze, String? frozenUntil, int? freezesUsed, List<Freeze>? freezes}) =>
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
        freezeLimit: freezeLimit,
        freezesUsed: freezesUsed ?? this.freezesUsed,
        freezeMaxDays: freezeMaxDays,
        frozenUntil: frozenUntil ?? this.frozenUntil,
        pendingFreeze: pendingFreeze ?? this.pendingFreeze,
        freezes: freezes ?? this.freezes,
      );
}

class Freeze {
  final int id;
  final int membershipId;
  final String reason;
  final int days;
  final String startDate;
  final String endDate;
  final String status; // pending|approved|rejected|ended

  const Freeze({
    required this.id,
    required this.membershipId,
    this.reason = '',
    required this.days,
    required this.startDate,
    required this.endDate,
    required this.status,
  });

  factory Freeze.fromJson(Map<String, dynamic> j) => Freeze(
        id: _i(j['id']),
        membershipId: _i(j['membership_id']),
        reason: _s(j['reason']),
        days: _i(j['days']),
        startDate: _s(j['start_date']),
        endDate: _s(j['end_date']),
        status: _s(j['status'], 'pending'),
      );
}

class Streak {
  final int current;
  final int best;
  final int weekCurrent;
  final int weekBest;
  final int freezesLeft;
  final int freezesPerMonth;
  final String? lastAttendance;
  final int weeklyNorm;

  const Streak({
    this.current = 0,
    this.best = 0,
    this.weekCurrent = 0,
    this.weekBest = 0,
    this.freezesLeft = 0,
    this.freezesPerMonth = 2,
    this.lastAttendance,
    this.weeklyNorm = 2,
  });

  factory Streak.fromJson(Map<String, dynamic> j) => Streak(
        current: _i(j['current']),
        best: _i(j['best']),
        weekCurrent: _i(j['week_current']),
        weekBest: _i(j['week_best']),
        freezesLeft: _i(j['freezes_left']),
        freezesPerMonth: _i(j['freezes_per_month'], 2),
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

class Level {
  final String code;
  final String name;
  final String nameKk;
  final int visits;
  final int fromVisits;
  final Level? next;

  const Level({required this.code, required this.name, required this.nameKk, this.visits = 0, this.fromVisits = 0, this.next});

  factory Level.fromJson(Map<String, dynamic> j) => Level(
        code: _s(j['code'], 'white'),
        name: _s(j['name']),
        nameKk: _s(j['name_kk'], _s(j['name'])),
        visits: _i(j['visits']),
        fromVisits: _i(j['from_visits']),
        next: j['next'] == null ? null : Level.fromJson(j['next'] as Map<String, dynamic>),
      );

  String title(String lang) => lang == 'kk' && nameKk.isNotEmpty ? nameKk : name;

  /// Прогресс до следующего пояса (0..1).
  double get progress {
    if (next == null) return 1;
    final span = next!.visits - fromVisits;
    return span <= 0 ? 1 : ((visits - fromVisits) / span).clamp(0, 1).toDouble();
  }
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
  final String title;
  final String body;
  final String? imageUrl;
  final String? linkUrl;
  final String? createdAt;
  const NewsItem({required this.id, required this.title, this.body = '', this.imageUrl, this.linkUrl, this.createdAt});

  factory NewsItem.fromJson(Map<String, dynamic> j) => NewsItem(
        id: _i(j['id']),
        title: _s(j['title']),
        body: _s(j['body']),
        imageUrl: j['image_url'] as String?,
        linkUrl: j['link_url'] as String?,
        createdAt: j['created_at'] as String?,
      );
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
  final Level level;
  final int totalVisits;

  const HomeData({
    required this.profile,
    this.membership,
    this.membershipsCount = 0,
    required this.streak,
    required this.week,
    this.nextClass,
    this.news = const [],
    this.unreadNotifications = 0,
    required this.level,
    this.totalVisits = 0,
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
        level: Level.fromJson((j['level'] as Map<String, dynamic>?) ?? const {'code': 'white', 'name': 'Белый'}),
        totalVisits: _i(j['total_visits']),
      );

  HomeData copyWith({Membership? membership, Streak? streak, List<WeekDay>? week, Level? level, int? totalVisits, int? unreadNotifications, Profile? profile}) =>
      HomeData(
        profile: profile ?? this.profile,
        membership: membership ?? this.membership,
        membershipsCount: membershipsCount,
        streak: streak ?? this.streak,
        week: week ?? this.week,
        nextClass: nextClass,
        news: news,
        unreadNotifications: unreadNotifications ?? this.unreadNotifications,
        level: level ?? this.level,
        totalVisits: totalVisits ?? this.totalVisits,
      );
}

class Section {
  final int id;
  final String name;
  final String description;
  final String color;
  final String icon;
  final int capacity;
  final bool requiresBooking;
  final bool isKids;
  final List<int> trainerIds;

  const Section({
    required this.id,
    required this.name,
    this.description = '',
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
        description: _s(j['description']),
        color: _s(j['color'], '#E10600'),
        icon: _s(j['icon'], 'sports_mma'),
        capacity: _i(j['capacity']),
        requiresBooking: j['requires_booking'] == true,
        isKids: j['is_kids'] == true,
        trainerIds: _ints(j['trainer_ids']),
      );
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
  final String description;
  final List<int> sectionIds;
  final int price;
  final int? visits;
  final int durationDays;
  final int freezeLimit;
  final int freezeMaxDays;
  final bool startOnFirstVisit;

  const Plan({
    required this.id,
    required this.name,
    this.description = '',
    this.sectionIds = const [],
    required this.price,
    this.visits,
    this.durationDays = 30,
    this.freezeLimit = 1,
    this.freezeMaxDays = 14,
    this.startOnFirstVisit = false,
  });

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
        id: _i(j['id']),
        name: _s(j['name']),
        description: _s(j['description']),
        sectionIds: _ints(j['section_ids']),
        price: _i(j['price']),
        visits: (j['visits'] as num?)?.toInt(),
        durationDays: _i(j['duration_days'], 30),
        freezeLimit: _i(j['freeze_limit']),
        freezeMaxDays: _i(j['freeze_max_days'], 14),
        startOnFirstVisit: j['start_on_first_visit'] == true,
      );

  bool get unlimited => visits == null;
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

  const Payment({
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
