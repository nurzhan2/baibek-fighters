import 'dart:async';
import 'dart:typed_data';

import '../core/format.dart';
import '../models/models.dart';
import 'api_client.dart';
import 'repositories.dart';

/// Состояние демо-режима: живёт в памяти, изменяется покупками, записями, «сканами».
/// Данные подобраны как в ТЗ: 7/12 посещений, стрик 9, пояс «жёлтый» (одно посещение до оранжевого).
class DemoStore {
  final Duration latency;
  DemoStore({this.latency = const Duration(milliseconds: 150)}) {
    _seed();
  }

  UserInfo user = const UserInfo(id: 1, phone: '+77011000001', lang: 'ru', onboarded: true, referralCode: 'BFK7M2Q');
  final profiles = <Profile>[];
  final memberships = <Membership>[];
  final payments = <Payment>[];
  final attendances = <int, List<Attendance>>{};
  final streaks = <int, Streak>{};
  final bookings = <Booking>[];
  final notifications = <AppNotification>[];
  final weights = <int, List<WeightEntry>>{};
  final targets = <int, TargetResult>{};
  final freezes = <Freeze>[];
  final earned = <int, Set<String>>{};
  final ratings = <int, int>{};
  int discount = 0;
  bool referralApplied = false;

  /// Первый вход с чужого номера показывает онбординг (как у нового клиента); номер +77011000001 — «витринный», сразу главная.
  bool pendingOnboarding = true;
  int _id = 100;
  int nextId() => ++_id;

  static const sections = <Section>[
    Section(id: 1, name: 'ММА', description: 'Смешанные единоборства: стойка, партер, спарринги.', color: '#E10600', icon: 'sports_mma', capacity: 15, requiresBooking: true, trainerIds: [2]),
    Section(id: 2, name: 'Бокс', description: 'Классический бокс: техника, работа на лапах, лёгкие спарринги.', color: '#F5B301', icon: 'sports_martial_arts', capacity: 20, trainerIds: [1]),
    Section(id: 3, name: 'Вольная борьба', description: 'Борцовская база: броски, захваты, контроль.', color: '#3B82F6', icon: 'sports_kabaddi', capacity: 18, trainerIds: [3]),
    Section(id: 4, name: 'Кикбоксинг', description: 'Удары руками и ногами, работа в клинче.', color: '#22C55E', icon: 'sports_handball', capacity: 20, trainerIds: [1, 2]),
    Section(id: 5, name: 'Грэпплинг', description: 'Борьба в партере без ударов, болевые и удушающие.', color: '#A855F7', icon: 'sports_gymnastics', capacity: 14, requiresBooking: true, trainerIds: [3]),
    Section(id: 6, name: 'Детские группы', description: 'Дети 6–14 лет: ОФП, основы борьбы и бокса в игровой форме.', color: '#06B6D4', icon: 'child_care', capacity: 16, isKids: true, trainerIds: [3, 1]),
  ];

  static const trainers = <Trainer>[
    Trainer(id: 1, name: 'Бауыржан Сериков', bio: 'Тренер по боксу и кикбоксингу, 12 лет тренерского стажа. Воспитал более 20 призёров городских турниров.', regalia: 'МС по боксу · Чемпион РК среди взрослых', sectionIds: [2, 4, 6]),
    Trainer(id: 2, name: 'Данияр Оспанов', bio: 'Бывший профессиональный боец ММА, ведёт взрослые группы и спарринги.', regalia: 'Профессиональный боец ММА · 14 побед', sectionIds: [1, 4]),
    Trainer(id: 3, name: 'Ерлан Нурпеисов', bio: 'Мастер спорта по вольной борьбе, работает с детьми и новичками.', regalia: 'МС по вольной борьбе · Судья республиканской категории', sectionIds: [3, 5, 6]),
  ];

  static const belts = <Belt>[
    Belt(code: 'white', name: 'Белый', nameKk: 'Ақ', visits: 0),
    Belt(code: 'yellow', name: 'Жёлтый', nameKk: 'Сары', visits: 10),
    Belt(code: 'orange', name: 'Оранжевый', nameKk: 'Қызғылт сары', visits: 30),
    Belt(code: 'green', name: 'Зелёный', nameKk: 'Жасыл', visits: 60),
    Belt(code: 'blue', name: 'Синий', nameKk: 'Көк', visits: 100),
    Belt(code: 'brown', name: 'Коричневый', nameKk: 'Қоңыр', visits: 160),
    Belt(code: 'black', name: 'Чёрный', nameKk: 'Қара', visits: 250),
  ];

  /// Недельная сетка: weekday (0 = Пн), начало, конец, секция, тренер, зал.
  static const slots = <({int id, int wd, String from, String to, int section, int trainer, String room})>[
    (id: 1, wd: 0, from: '07:00', to: '08:30', section: 2, trainer: 1, room: 'Боксёрский зал'),
    (id: 2, wd: 0, from: '18:00', to: '19:00', section: 6, trainer: 3, room: 'Малый зал'),
    (id: 3, wd: 0, from: '19:30', to: '21:00', section: 1, trainer: 2, room: 'Большой зал'),
    (id: 4, wd: 1, from: '18:00', to: '19:30', section: 3, trainer: 3, room: 'Борцовский ковёр'),
    (id: 5, wd: 1, from: '19:30', to: '21:00', section: 4, trainer: 1, room: 'Боксёрский зал'),
    (id: 6, wd: 2, from: '07:00', to: '08:30', section: 2, trainer: 1, room: 'Боксёрский зал'),
    (id: 7, wd: 2, from: '18:00', to: '19:00', section: 6, trainer: 3, room: 'Малый зал'),
    (id: 8, wd: 2, from: '19:30', to: '21:00', section: 1, trainer: 2, room: 'Большой зал'),
    (id: 9, wd: 3, from: '18:00', to: '19:30', section: 5, trainer: 3, room: 'Борцовский ковёр'),
    (id: 10, wd: 3, from: '19:30', to: '21:00', section: 4, trainer: 2, room: 'Боксёрский зал'),
    (id: 11, wd: 4, from: '07:00', to: '08:30', section: 2, trainer: 1, room: 'Боксёрский зал'),
    (id: 12, wd: 4, from: '18:00', to: '19:00', section: 6, trainer: 1, room: 'Малый зал'),
    (id: 13, wd: 4, from: '19:30', to: '21:00', section: 1, trainer: 2, room: 'Большой зал'),
    (id: 14, wd: 5, from: '11:00', to: '12:30', section: 3, trainer: 3, room: 'Борцовский ковёр'),
    (id: 15, wd: 5, from: '12:30', to: '14:00', section: 5, trainer: 3, room: 'Борцовский ковёр'),
    (id: 16, wd: 6, from: '11:00', to: '12:30', section: 1, trainer: 2, room: 'Большой зал'),
  ];

  static final plans = <Plan>[
    for (final s in sections)
      Plan(
        id: 10 + s.id,
        name: '${s.name} · 12 занятий',
        description: 'Любое занятие секции «${s.name}», срок 30 дней.',
        sectionIds: [s.id],
        price: 20000,
        visits: 12,
        freezeLimit: 1,
        freezeMaxDays: 14,
      ),
    const Plan(id: 20, name: 'Бокс + ММА · 20 занятий', description: 'Комбо: ходите на бокс и ММА по одному абонементу.', sectionIds: [2, 1], price: 32000, visits: 20, freezeLimit: 1),
    const Plan(id: 21, name: 'Безлимит · все секции', description: 'Неограниченное число тренировок во всех взрослых секциях.', sectionIds: [1, 2, 3, 4, 5], price: 45000, visits: null, freezeLimit: 2, freezeMaxDays: 14),
  ];

  static final news = <NewsItem>[
    const NewsItem(id: 1, title: 'Открытый турнир Baibek Fighters', body: '25 октября — открытый турнир по ММА и грэпплингу. Регистрация у тренера до 20 октября. Призовой фонд и медали для всех участников.'),
    const NewsItem(id: 2, title: 'Сбор в горах: 3–5 ноября', body: 'Выездной сбор: кардио, борьба, спарринги и баня. Количество мест ограничено — запишитесь у администратора.'),
    const NewsItem(id: 3, title: 'Акция: приведи друга', body: 'Другу — скидка 10% на первый абонемент, тебе — +2 посещения после его покупки.'),
  ];

  void _seed() {
    final today = almatyToday();
    profiles.addAll(const [
      Profile(id: 1, name: 'Ерлан Ахметов', birthDate: '1999-09-15', gender: 'm', heightCm: 176, weightKg: 80.5, experience: '1_3', goal: 'compete', sectionIds: [1, 2], targetWeightKg: 77, targetDate: '2026-12-10', weightClass: 'до 77 кг'),
      Profile(id: 2, isChild: true, name: 'Алихан Ахметов', birthDate: '2016-03-01', gender: 'm', sectionIds: [6]),
    ]);

    memberships.addAll([
      Membership(
        id: 1, profileId: 1, planId: 20, name: 'Бокс + ММА · 12 занятий', sectionIds: const [2, 1], status: 'active',
        visitsTotal: 12, visitsLeft: 5, startsOn: isoDate(today.subtract(const Duration(days: 7))),
        endsOn: isoDate(today.add(const Duration(days: 23))), daysLeft: 23, freezeLimit: 1, freezeMaxDays: 14,
      ),
      Membership(
        id: 2, profileId: 1, planId: 12, name: 'Бокс · 12 занятий', sectionIds: const [2], status: 'expired',
        visitsTotal: 12, visitsLeft: 0, startsOn: isoDate(today.subtract(const Duration(days: 68))),
        endsOn: isoDate(today.subtract(const Duration(days: 38))), daysLeft: 0, freezeLimit: 1, freezesUsed: 1,
      ),
      Membership(
        id: 3, profileId: 2, planId: 16, name: 'Детские группы · 12 занятий', sectionIds: const [6], status: 'active',
        visitsTotal: 12, visitsLeft: 8, startsOn: isoDate(today.subtract(const Duration(days: 14))),
        endsOn: isoDate(today.add(const Duration(days: 16))), daysLeft: 16, freezeLimit: 1,
      ),
    ]);

    payments.addAll([
      Payment(id: 1, profileId: 1, planId: 20, planName: 'Бокс + ММА · 12 занятий', membershipId: 1, amount: 32000, method: 'kaspi', createdAt: DateTime.now().subtract(const Duration(days: 7)), paidAt: DateTime.now().subtract(const Duration(days: 7))),
      Payment(id: 2, profileId: 1, planId: 12, planName: 'Бокс · 12 занятий', membershipId: 2, amount: 20000, method: 'cash', createdAt: DateTime.now().subtract(const Duration(days: 68)), paidAt: DateTime.now().subtract(const Duration(days: 68))),
      Payment(id: 3, profileId: 2, planId: 16, planName: 'Детские группы · 12 занятий', membershipId: 3, amount: 20000, method: 'kaspi', createdAt: DateTime.now().subtract(const Duration(days: 14)), paidAt: DateTime.now().subtract(const Duration(days: 14))),
    ]);

    // 29 посещений: самое свежее — вчера, дальше примерно через день
    final list = <Attendance>[];
    var day = today.subtract(const Duration(days: 1));
    for (var i = 0; i < 29; i++) {
      final sec = i % 3 == 1 ? sections[0] : sections[1];
      final hour = sec.id == 1 ? 19 : 18;
      list.add(Attendance(
        id: 200 - i,
        date: isoDate(day),
        checkedAt: DateTime(day.year, day.month, day.day, hour, 5 + i % 20).subtract(const Duration(hours: 5)).toUtc(),
        section: SectionRef(id: sec.id, name: sec.name, color: sec.color, requiresBooking: sec.requiresBooking),
        rating: i % 4 == 0 ? null : 4 + i % 2,
      ));
      day = day.subtract(Duration(days: i % 3 == 2 ? 3 : 1 + i % 2));
    }
    attendances[1] = list;
    attendances[2] = [
      for (var i = 0; i < 4; i++)
        Attendance(
          id: 300 - i,
          date: isoDate(today.subtract(Duration(days: 2 + i * 3))),
          checkedAt: DateTime.now().toUtc().subtract(Duration(days: 2 + i * 3)),
          section: const SectionRef(id: 6, name: 'Детские группы', color: '#06B6D4'),
          rating: 5,
        ),
    ];
    streaks[1] = Streak(current: 9, best: 21, weekCurrent: 5, weekBest: 8, freezesLeft: 2, freezesPerMonth: 2, lastAttendance: list.first.date);
    streaks[2] = Streak(current: 3, best: 4, weekCurrent: 2, weekBest: 2, freezesLeft: 2, lastAttendance: attendances[2]!.first.date);
    earned[1] = {'first_visit', 'visits_10', 'visits_25', 'streak_5', 'weeks_4', 'early_bird'};
    earned[2] = {'first_visit'};

    final w = <WeightEntry>[];
    const vals = [84.0, 83.4, 82.9, 82.1, 81.8, 81.2, 80.9, 80.5];
    for (var i = 0; i < vals.length; i++) {
      w.add(WeightEntry(
        id: 400 + i,
        date: isoDate(today.subtract(Duration(days: (vals.length - 1 - i) * 7))),
        weightKg: vals[i],
        measurements: i % 3 == 0 ? {'chest': 100.0 - i * 0.4, 'waist': 88.0 - i * 0.8, 'hips': 99.0 - i * 0.3} : const {},
      ));
    }
    weights[1] = w;
    weights[2] = [];
    targets[1] = const TargetResult(targetWeightKg: 77, targetDate: '2026-12-10', weightClass: 'до 77 кг');

    final now = DateTime.now().toUtc();
    notifications.addAll([
      AppNotification(id: 1, kind: 'low_visits', title: 'Осталось мало посещений', body: 'По абонементу «Бокс + ММА · 12 занятий» осталось 5 посещ.', data: const {'membership_id': 1}, createdAt: now.subtract(const Duration(hours: 3))),
      AppNotification(id: 2, kind: 'achievement', title: 'Новая ачивка!', body: '«25 тренировок» — так держать, боец!', createdAt: now.subtract(const Duration(days: 1))),
      AppNotification(id: 3, kind: 'class', title: 'Тренировка через 2 часа', body: 'ММА, 19:30 · Большой зал. Не забудь форму!', read: true, createdAt: now.subtract(const Duration(days: 2))),
      AppNotification(id: 4, kind: 'schedule', title: 'Изменение расписания', body: 'Занятие по грэпплингу в четверг перенесено на 18:30.', read: true, createdAt: now.subtract(const Duration(days: 4))),
      AppNotification(id: 5, kind: 'broadcast', title: 'Открытый турнир 25 октября', body: 'Регистрация у тренера до 20 октября. Приходите болеть и драться!', read: true, createdAt: now.subtract(const Duration(days: 6))),
      AppNotification(id: 6, kind: 'expired', title: 'Абонемент закончился', body: '«Бокс · 12 занятий» истёк — продлите, чтобы не терять стрик.', data: const {'action': 'renew'}, read: true, createdAt: now.subtract(const Duration(days: 38))),
    ]);
  }

  Future<T> run<T>(T Function() fn) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    return fn();
  }

  Profile profile(int id) => profiles.firstWhere((p) => p.id == id, orElse: () => throw const ApiException(404, 'profile_not_found', 'Профиль не найден'));

  List<Membership> membershipsOf(int profileId) => memberships.where((m) => m.profileId == profileId).toList().reversed.toList();

  Membership? mainMembership(int profileId) {
    final all = membershipsOf(profileId);
    for (final status in ['active', 'frozen', 'exhausted', 'expired']) {
      final m = all.where((e) => e.status == status);
      if (m.isNotEmpty) return m.first;
    }
    return null;
  }

  int totalVisits(int profileId) => (attendances[profileId] ?? const []).length;

  Level levelFor(int total) {
    var idx = 0;
    for (var i = 0; i < belts.length; i++) {
      if (total >= belts[i].visits) idx = i;
    }
    Level mk(int i, {int? t}) => Level(
          code: belts[i].code,
          name: belts[i].name,
          nameKk: belts[i].nameKk,
          visits: t ?? belts[i].visits,
          fromVisits: belts[i].visits,
          next: i + 1 < belts.length ? mk(i + 1, t: belts[i + 1].visits) : null,
        );
    final cur = mk(idx, t: total);
    return cur;
  }

  List<WeekDay> weekOf(int profileId) {
    final today = almatyToday();
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final dates = (attendances[profileId] ?? const []).map((a) => a.date).toSet();
    return [
      for (var i = 0; i < 7; i++)
        WeekDay(
          date: isoDate(monday.add(Duration(days: i))),
          weekday: i,
          trained: dates.contains(isoDate(monday.add(Duration(days: i)))),
          today: monday.add(Duration(days: i)) == today,
        ),
    ];
  }

  ScheduleItem makeItem(({int id, int wd, String from, String to, int section, int trainer, String room}) s, DateTime date, int profileId) {
    final sec = sections.firstWhere((e) => e.id == s.section);
    final tr = trainers.firstWhere((e) => e.id == s.trainer);
    final ds = isoDate(date);
    final base = (s.id * 3 + date.day) % (sec.capacity - 2).clamp(3, 99);
    final mine = bookings.where((b) => b.slotId == s.id && b.date == ds).toList();
    final my = mine.where((b) => b.status != 'cancelled').firstOrNull;
    final bookedByMe = mine.where((b) => b.status == 'booked').length;
    // в текущей неделе отменяем четверговый грэпплинг — для демонстрации зачёркнутых занятий
    final cancelled = s.id == 9 && date.difference(almatyToday()).inDays.abs() < 7 && date.isAfter(almatyToday());
    return ScheduleItem(
      slotId: s.id,
      date: ds,
      weekday: s.wd,
      startTime: s.from,
      endTime: s.to,
      startsAt: DateTime.parse('${ds}T${s.from}:00+05:00'),
      endsAt: DateTime.parse('${ds}T${s.to}:00+05:00'),
      section: SectionRef(id: sec.id, name: sec.name, color: sec.color, requiresBooking: sec.requiresBooking),
      trainerId: tr.id,
      trainerName: tr.name,
      room: s.room,
      capacity: sec.capacity,
      booked: sec.requiresBooking ? (base + bookedByMe).clamp(0, sec.capacity) : 0,
      cancelled: cancelled,
      myBooking: my == null ? null : BookingRef(my.id, my.status),
    );
  }

  List<ScheduleItem> scheduleRange(DateTime from, DateTime to, int profileId) {
    final out = <ScheduleItem>[];
    for (var d = from; !d.isAfter(to); d = d.add(const Duration(days: 1))) {
      for (final s in slots.where((e) => e.wd == d.weekday - 1)) {
        out.add(makeItem(s, d, profileId));
      }
    }
    out.sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return out;
  }
}

class DemoAuthRepository implements AuthRepository {
  final DemoStore store;
  bool _in = false;
  DemoAuthRepository(this.store);

  @override
  Future<bool> restoreSession() async => _in;

  @override
  Future<void> requestOtp(String phone) => store.run(() {});

  @override
  Future<AuthSession> verifyOtp(String phone, String code, {String? referralCode}) => store.run(() {
        if (code != '0000') throw const ApiException(400, 'otp_invalid', 'Неверный код');
        _in = true;
        final showcase = phone.replaceAll(RegExp(r'\D'), '') == '77011000001';
        var isNew = false;
        if (!showcase && store.pendingOnboarding) {
          store.pendingOnboarding = false;
          store.user = store.user.copyWith(onboarded: false);
          isNew = true;
        }
        return AuthSession(isNew, store.user);
      });

  @override
  Future<void> logout() async => _in = false;

  @override
  Future<void> deleteAccount() async => _in = false;
}

class DemoGymRepository extends GymRepository {
  final DemoStore s;
  DemoGymRepository(this.s);

  @override
  bool get isDemo => true;

  @override
  Future<AppConfig> config() => s.run(() => const AppConfig(
        gymName: 'BAIBEK FIGHTERS',
        aiEnabled: true,
        contactPhone: '+7 700 123 45 67',
        contactAddress: 'г. Алматы, ул. Бойцовская, 7',
        contactInstagram: '@baibek.fighters',
        aboutText: 'Бойцовский зал Baibek Fighters: ММА, бокс, борьба, кикбоксинг, грэпплинг и детские группы.',
        belts: DemoStore.belts,
      ));

  @override
  Future<MeData> me() => s.run(() => MeData(s.user, List.of(s.profiles), s.discount));

  @override
  Future<UserInfo> patchMe({String? lang, bool? pushEnabled, bool? hideFromLeaderboard}) => s.run(() {
        s.user = s.user.copyWith(lang: lang, pushEnabled: pushEnabled, hideFromLeaderboard: hideFromLeaderboard);
        return s.user;
      });

  @override
  Future<Profile> onboarding(Map<String, dynamic> data) => s.run(() {
        s.user = s.user.copyWith(onboarded: true);
        return _patch(1, data);
      });

  Profile _patch(int id, Map<String, dynamic> d) {
    final i = s.profiles.indexWhere((p) => p.id == id);
    final p = s.profiles[i];
    s.profiles[i] = p.copyWith(
      name: d['name'] as String?,
      birthDate: d['birth_date'] as String?,
      gender: d['gender'] as String?,
      heightCm: (d['height_cm'] as num?)?.toInt(),
      weightKg: (d['weight_kg'] as num?)?.toDouble(),
      experience: d['experience'] as String?,
      goal: d['goal'] as String?,
      sectionIds: (d['section_ids'] as List?)?.cast<int>(),
    );
    return s.profiles[i];
  }

  @override
  Future<Profile> updateProfile(Profile profile, Map<String, dynamic> data) => s.run(() => _patch(profile.id, data));

  @override
  Future<Profile> uploadAvatar(int profileId, Uint8List bytes, String filename) => s.run(() => s.profile(profileId));

  @override
  Future<Profile> addChild(Map<String, dynamic> data) => s.run(() {
        final p = Profile(
          id: s.nextId(),
          isChild: true,
          name: data['name'] as String? ?? '',
          birthDate: data['birth_date'] as String?,
          gender: data['gender'] as String?,
          sectionIds: (data['section_ids'] as List?)?.cast<int>() ?? const [],
        );
        s.profiles.add(p);
        s.streaks[p.id] = const Streak();
        s.attendances[p.id] = [];
        s.weights[p.id] = [];
        s.earned[p.id] = {};
        return p;
      });

  @override
  Future<void> deleteChild(int id) => s.run(() => s.profiles.removeWhere((p) => p.id == id && p.isChild));

  @override
  Future<HomeData> home(int profileId) => s.run(() {
        final p = s.profile(profileId);
        final main = s.mainMembership(profileId);
        final secIds = main?.sectionIds ?? p.sectionIds;
        final now = DateTime.now();
        final upcoming = s
            .scheduleRange(almatyToday(), almatyToday().add(const Duration(days: 7)), profileId)
            .where((i) => !i.cancelled && secIds.contains(i.section.id) && i.endsAt.isAfter(now))
            .toList();
        ScheduleItem? next;
        if (upcoming.isNotEmpty) {
          final u = upcoming.first;
          next = ScheduleItem(
            slotId: u.slotId, date: u.date, weekday: u.weekday, startTime: u.startTime, endTime: u.endTime, startsAt: u.startsAt,
            endsAt: u.endsAt, section: u.section, trainerId: u.trainerId, trainerName: u.trainerName, room: u.room, capacity: u.capacity,
            booked: u.booked, myBooking: u.myBooking, minutesUntil: u.startsAt.difference(now).inMinutes.clamp(0, 99999),
          );
        }
        return HomeData(
          profile: p,
          membership: main,
          membershipsCount: s.membershipsOf(profileId).length,
          streak: s.streaks[profileId] ?? const Streak(),
          week: s.weekOf(profileId),
          nextClass: next,
          news: DemoStore.news,
          unreadNotifications: s.notifications.where((n) => !n.read).length,
          level: s.levelFor(s.totalVisits(profileId)),
          totalVisits: s.totalVisits(profileId),
        );
      });

  @override
  Future<QrToken> qr(int profileId) => s.run(() {
        final exp = DateTime.now().toUtc().add(const Duration(seconds: 60));
        // в демо токен не подписан сервером — это просто красивый QR
        return QrToken('bf1.$profileId.${exp.millisecondsSinceEpoch ~/ 1000}.DEMO${exp.millisecondsSinceEpoch % 99991}', exp, 30);
      });

  @override
  Future<List<Section>> sections() => s.run(() => DemoStore.sections);

  @override
  Future<List<Trainer>> trainers() => s.run(() => DemoStore.trainers);

  @override
  Future<List<ScheduleItem>> schedule({required String from, required String to, int? sectionId, int? trainerId, int? profileId}) => s.run(() {
        var items = s.scheduleRange(parseDate(from), parseDate(to), profileId ?? 1);
        if (sectionId != null) items = items.where((i) => i.section.id == sectionId).toList();
        if (trainerId != null) items = items.where((i) => i.trainerId == trainerId).toList();
        return items;
      });

  @override
  Future<List<Plan>> plans({int? sectionId}) =>
      s.run(() => DemoStore.plans.where((p) => sectionId == null || p.sectionIds.contains(sectionId)).toList());

  @override
  Future<List<Membership>> memberships(int profileId) => s.run(() => s.membershipsOf(profileId));

  @override
  Future<Membership> membership(int id) => s.run(() {
        final m = s.memberships.firstWhere((e) => e.id == id, orElse: () => throw const ApiException(404, 'membership_not_found', 'Абонемент не найден'));
        return m.copyWith(freezes: s.freezes.where((f) => f.membershipId == id).toList());
      });

  @override
  Future<Freeze> requestFreeze(int membershipId, {required int days, String? startDate, String? reason}) => s.run(() {
        final i = s.memberships.indexWhere((m) => m.id == membershipId);
        final m = s.memberships[i];
        if (m.pendingFreeze) throw const ApiException(409, 'freeze_pending', 'Запрос на заморозку уже отправлен');
        if (m.freezesUsed >= m.freezeLimit) throw const ApiException(409, 'freeze_limit', 'Лимит заморозок исчерпан');
        if (days < 1 || days > m.freezeMaxDays) throw const ApiException(400, 'freeze_days_invalid', 'Недопустимое число дней');
        final start = startDate == null ? almatyToday() : parseDate(startDate);
        final f = Freeze(
          id: s.nextId(), membershipId: membershipId, reason: reason ?? '', days: days,
          startDate: isoDate(start), endDate: isoDate(start.add(Duration(days: days - 1))), status: 'pending',
        );
        s.freezes.add(f);
        s.memberships[i] = m.copyWith(pendingFreeze: true);
        return f;
      });

  @override
  Future<void> cancelFreeze(int freezeId) => s.run(() {
        final f = s.freezes.firstWhere((e) => e.id == freezeId);
        s.freezes.remove(f);
        final i = s.memberships.indexWhere((m) => m.id == f.membershipId);
        s.memberships[i] = s.memberships[i].copyWith(pendingFreeze: false);
      });

  @override
  Future<PaymentResult> pay(int planId, int profileId) => s.run(() {
        final plan = DemoStore.plans.firstWhere((p) => p.id == planId);
        final today = almatyToday();
        final amount = (plan.price * (100 - s.discount) / 100).round();
        final m = Membership(
          id: s.nextId(), profileId: profileId, planId: plan.id, name: plan.name, sectionIds: plan.sectionIds, status: 'active',
          visitsTotal: plan.visits, visitsLeft: plan.visits, startsOn: isoDate(today),
          endsOn: isoDate(today.add(Duration(days: plan.durationDays - 1))), durationDays: plan.durationDays,
          daysLeft: plan.durationDays, freezeLimit: plan.freezeLimit, freezeMaxDays: plan.freezeMaxDays,
        );
        s.memberships.add(m);
        final pay = Payment(id: s.nextId(), profileId: profileId, planId: plan.id, planName: plan.name, membershipId: m.id, amount: amount, method: 'mock', createdAt: DateTime.now(), paidAt: DateTime.now());
        s.payments.add(pay);
        s.discount = 0;
        return PaymentResult(pay, null, m);
      });

  @override
  Future<List<Payment>> payments(int profileId) =>
      s.run(() => s.payments.where((p) => p.profileId == profileId).toList().reversed.toList());

  @override
  Future<AttendancePage> attendances(int profileId, {int limit = 50, int offset = 0}) => s.run(() {
        final all = s.attendances[profileId] ?? const <Attendance>[];
        final page = all.skip(offset).take(limit).map((a) => s.ratings.containsKey(a.id) ? a.withRating(s.ratings[a.id]!) : a).toList();
        return AttendancePage(all.length, page);
      });

  @override
  Future<void> rate(int attendanceId, int stars, String comment) => s.run(() {
        if (s.ratings.containsKey(attendanceId)) throw const ApiException(409, 'already_rated', 'Вы уже оценили эту тренировку');
        s.ratings[attendanceId] = stars;
      });

  static const _achMeta = <(String, String, String, String, String, String)>[
    ('first_visit', 'Первая тренировка', 'Бірінші жаттығу', 'Пришёл на первую тренировку', 'Алғашқы жаттығуға келдің', 'flag'),
    ('visits_10', '10 тренировок', '10 жаттығу', 'Десять посещений', 'Он келу', 'looks_one'),
    ('visits_25', '25 тренировок', '25 жаттығу', 'Двадцать пять посещений', 'Жиырма бес келу', 'fitness_center'),
    ('visits_50', '50 тренировок', '50 жаттығу', 'Полсотни посещений', 'Елу келу', 'military_tech'),
    ('visits_100', '100 тренировок', '100 жаттығу', 'Сто посещений — настоящий боец', 'Жүз келу — нағыз жауынгер', 'workspace_premium'),
    ('visits_250', '250 тренировок', '250 жаттығу', 'Легенда зала', 'Зал аңызы', 'emoji_events'),
    ('streak_5', 'Стрик 5', 'Стрик 5', 'Пять тренировок подряд', 'Қатарынан бес жаттығу', 'local_fire_department'),
    ('streak_10', 'Стрик 10', 'Стрик 10', 'Десять тренировок подряд', 'Қатарынан он жаттығу', 'local_fire_department'),
    ('streak_25', 'Стрик 25', 'Стрик 25', 'Двадцать пять подряд', 'Қатарынан жиырма бес', 'whatshot'),
    ('streak_50', 'Стрик 50', 'Стрик 50', 'Пятьдесят подряд', 'Қатарынан елу', 'whatshot'),
    ('weeks_4', '4 недели подряд', '4 апта қатарынан', 'Месяц без пропусков нормы', 'Бір ай нормадан қалмай', 'calendar_month'),
    ('weeks_12', '12 недель подряд', '12 апта қатарынан', 'Три месяца дисциплины', 'Үш ай тәртіп', 'date_range'),
    ('weeks_26', '26 недель подряд', '26 апта қатарынан', 'Полгода без срывов', 'Жарты жыл үзіліссіз', 'event_available'),
    ('early_bird', 'Ранняя пташка', 'Ерте тұрған құс', 'Тренировка до 9:00', 'Таңғы 9:00-ге дейінгі жаттығу', 'wb_sunny'),
    ('brought_friend', 'Привёл друга', 'Дос әкелдің', 'Друг купил абонемент по твоему коду', 'Досың сенің кодың бойынша абонемент алды', 'group_add'),
  ];

  @override
  Future<List<Achievement>> achievements(int profileId) => s.run(() {
        final got = s.earned[profileId] ?? <String>{};
        return [
          for (final a in _achMeta)
            Achievement(
              code: a.$1, title: a.$2, titleKk: a.$3, description: a.$4, descriptionKk: a.$5, icon: a.$6,
              earned: got.contains(a.$1), earnedAt: got.contains(a.$1) ? DateTime.now().subtract(const Duration(days: 12)) : null,
            ),
        ];
      });

  @override
  Future<Level> level(int profileId) => s.run(() => s.levelFor(s.totalVisits(profileId)));

  @override
  Future<Leaderboard> leaderboard({int? sectionId, String? month, int? profileId}) => s.run(() {
        const names = ['Нурсултан А.', 'Айдос К.', 'Мадина С.', 'Тимур Б.', 'Ерлан А.', 'Динара Ж.', 'Арман Т.', 'Асель М.', 'Бекзат О.', 'Алия Р.'];
        final myMonth = (s.attendances[profileId ?? 1] ?? const []).where((a) => a.date.startsWith(isoDate(almatyToday()).substring(0, 7))).length;
        final counts = [14, 13, 12, 11, myMonth.clamp(0, 10), 9, 8, 7, 6, 5];
        final rows = <LeaderboardEntry>[];
        for (var i = 0; i < names.length; i++) {
          rows.add(LeaderboardEntry(rank: 0, profileId: 500 + i, name: names[i], visits: counts[i], me: names[i] == 'Ерлан А.'));
        }
        rows.sort((a, b) => b.visits.compareTo(a.visits));
        final ranked = [
          for (var i = 0; i < rows.length; i++)
            LeaderboardEntry(rank: i + 1, profileId: rows[i].profileId, name: rows[i].name, visits: rows[i].visits, me: rows[i].me),
        ];
        final mine = ranked.firstWhere((e) => e.me);
        return Leaderboard(month: month ?? isoDate(almatyToday()).substring(0, 7), items: ranked, myRank: mine.rank, myVisits: mine.visits, hidden: s.user.hideFromLeaderboard);
      });

  @override
  Future<Booking> book(int slotId, String date, int profileId) => s.run(() {
        final slot = DemoStore.slots.firstWhere((e) => e.id == slotId);
        final sec = DemoStore.sections.firstWhere((e) => e.id == slot.section);
        final m = s.membershipsOf(profileId).where((e) => e.isActive && e.sectionIds.contains(sec.id));
        if (m.isEmpty) throw const ApiException(403, 'no_membership', 'Нужен действующий абонемент на эту секцию');
        if (s.bookings.any((b) => b.slotId == slotId && b.date == date && b.status != 'cancelled')) {
          throw const ApiException(409, 'already_booked', 'Вы уже записаны');
        }
        final item = s.makeItem(slot, parseDate(date), profileId);
        final full = item.isFull;
        final b = Booking(
          id: s.nextId(), slotId: slotId, date: date, status: full ? 'waitlist' : 'booked', waitlistPosition: full ? 1 : null,
          startTime: slot.from, endTime: slot.to, sectionName: sec.name,
          trainer: DemoStore.trainers.firstWhere((t) => t.id == slot.trainer).name, room: slot.room,
        );
        s.bookings.add(b);
        return b;
      });

  @override
  Future<List<Booking>> bookings(int profileId) => s.run(() => s.bookings.where((b) => b.status != 'cancelled').toList());

  @override
  Future<void> cancelBooking(int id) => s.run(() {
        final i = s.bookings.indexWhere((b) => b.id == id);
        if (i < 0) throw const ApiException(404, 'booking_not_found', 'Запись не найдена');
        final b = s.bookings[i];
        if (b.status == 'booked' && b.startsAt.difference(almatyNow()).inHours < 2) {
          throw const ApiException(409, 'too_late_to_cancel', 'Отменить можно не позднее чем за 2 ч до начала');
        }
        s.bookings.removeAt(i);
      });

  @override
  Future<List<NewsItem>> news() => s.run(() => DemoStore.news);

  @override
  Future<({int unread, List<AppNotification> items})> notifications({int limit = 50, int offset = 0}) =>
      s.run(() => (unread: s.notifications.where((n) => !n.read).length, items: List.of(s.notifications)));

  @override
  Future<void> markRead(int id) => s.run(() {
        final i = s.notifications.indexWhere((n) => n.id == id);
        if (i >= 0) s.notifications[i] = s.notifications[i].asRead();
      });

  @override
  Future<void> readAll() => s.run(() {
        for (var i = 0; i < s.notifications.length; i++) {
          s.notifications[i] = s.notifications[i].asRead();
        }
      });

  @override
  Future<void> registerDevice(String token, String platform) async {}

  @override
  Future<void> unregisterDevice(String token) async {}

  @override
  Future<ReferralInfo> referral() => s.run(() => ReferralInfo(code: s.user.referralCode, invited: 2, rewarded: 1, bonusVisitsEarned: 2, appliedCode: s.referralApplied));

  @override
  Future<int> applyReferral(String code) => s.run(() {
        if (code.trim().toUpperCase() == s.user.referralCode || s.referralApplied || code.trim().length < 4) {
          throw const ApiException(400, 'referral_invalid', 'Код не подходит');
        }
        s.referralApplied = true;
        s.discount = 10;
        return 10;
      });

  @override
  Future<void> trialRequest({required String name, String? phone, int? sectionId, String? comment}) => s.run(() {});

  @override
  Future<WeightData> weight(int profileId) => s.run(() {
        final t = s.targets[profileId];
        return WeightData(items: List.of(s.weights[profileId] ?? const []), targetWeightKg: t?.targetWeightKg, targetDate: t?.targetDate, weightClass: t?.weightClass);
      });

  @override
  Future<void> addWeight(int profileId, {required double weightKg, String? date, Map<String, double>? measurements, String? note}) => s.run(() {
        final list = s.weights.putIfAbsent(profileId, () => []);
        list.add(WeightEntry(id: s.nextId(), date: date ?? todayIso(), weightKg: weightKg, measurements: measurements ?? const {}, note: note ?? ''));
        list.sort((a, b) => a.date.compareTo(b.date));
        final i = s.profiles.indexWhere((p) => p.id == profileId);
        s.profiles[i] = s.profiles[i].copyWith(weightKg: weightKg);
      });

  @override
  Future<void> deleteWeight(int id) => s.run(() {
        for (final l in s.weights.values) {
          l.removeWhere((e) => e.id == id);
        }
      });

  @override
  Future<TargetResult> setTarget(int profileId, {double? targetWeightKg, String? targetDate, String? weightClass}) => s.run(() {
        String? warning;
        final cur = s.profile(profileId).weightKg;
        if (cur != null && targetWeightKg != null && targetDate != null) {
          final weeks = parseDate(targetDate).difference(almatyToday()).inDays / 7;
          if (weeks > 0 && (cur - targetWeightKg) / weeks > 1) {
            warning = 'Темп снижения больше 1 кг в неделю — обсудите план с тренером.';
          }
        }
        final r = TargetResult(targetWeightKg: targetWeightKg, targetDate: targetDate, weightClass: weightClass, warning: warning);
        s.targets[profileId] = r;
        return r;
      });

  /// «Скан» администратором: −1 посещение, +1 к стрику, запись в историю, новая ачивка/пояс при пороге.
  @override
  Future<void> simulateScan(int profileId) => s.run(() {
        final list = s.attendances.putIfAbsent(profileId, () => []);
        final today = isoDate(almatyToday());
        if (list.isNotEmpty && list.first.date == today) {
          throw const ApiException(409, 'already_checked_in', 'Сегодня уже отмечены');
        }
        final mi = s.memberships.indexWhere((m) => m.profileId == profileId && m.isActive);
        if (mi < 0) throw const ApiException(403, 'no_membership', 'Нет действующего абонемента');
        final m = s.memberships[mi];
        if (!m.unlimited) {
          final left = (m.visitsLeft ?? 0) - 1;
          s.memberships[mi] = m.copyWith(visitsLeft: left < 0 ? 0 : left, status: left <= 0 ? 'exhausted' : null);
        }
        final secId = m.sectionIds.first;
        final sec = DemoStore.sections.firstWhere((e) => e.id == secId);
        list.insert(0, Attendance(id: s.nextId(), date: today, checkedAt: DateTime.now().toUtc(), section: SectionRef(id: sec.id, name: sec.name, color: sec.color)));
        final st = s.streaks[profileId] ?? const Streak();
        s.streaks[profileId] = Streak(
          current: st.current + 1, best: st.current + 1 > st.best ? st.current + 1 : st.best, weekCurrent: st.weekCurrent,
          weekBest: st.weekBest, freezesLeft: st.freezesLeft, freezesPerMonth: st.freezesPerMonth, lastAttendance: today,
        );
        final total = list.length;
        final got = s.earned.putIfAbsent(profileId, () => {});
        if (total >= 30) got.add('visits_25');
        if (st.current + 1 >= 10) got.add('streak_10');
        if (s.notifications.every((n) => n.kind != 'membership' || n.read == false)) {
          s.notifications.insert(0, AppNotification(id: s.nextId(), kind: 'membership', title: 'Посещение засчитано', body: '${sec.name} — так держать!', createdAt: DateTime.now().toUtc()));
        }
      });
}
