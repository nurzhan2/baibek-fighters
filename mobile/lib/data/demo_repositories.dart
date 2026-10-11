import 'dart:async';
import 'dart:math';
import 'dart:convert';
import 'dart:typed_data';


import '../core/format.dart';
import '../models/client_features.dart';
import '../models/models.dart';
import 'api_client.dart';
import 'demo_app_config.dart';
import 'repositories.dart';

/// Состояние демо-режима: живёт в памяти, изменяется покупками, записями, «сканами».
/// Личных данных тут нет: клиент создаёт их сам (вход, онбординг, покупка, «скан»).
/// Демо-контент ЗАЛА (секции, тренеры, расписание, тарифы, новости) — заглушка, его заменит админка.
class DemoStore {
  final Duration latency;
  DemoStore({this.latency = const Duration(milliseconds: 150)}) {
    _seed();
  }

  UserInfo user = const UserInfo(id: 1, phone: '', lang: 'ru', onboarded: true, referralCode: 'BFK7M2Q');
  final profiles = <Profile>[];
  final memberships = <Membership>[];
  /// подмена конфига зала (тесты); null — assets/demo/app_config.json
  Map<String, dynamic>? configJson;
  final payments = <Payment>[];
  final attendances = <int, List<Attendance>>{};
  final streaks = <int, Streak>{};
  final bookings = <Booking>[];
  final notifications = <AppNotification>[];
  final weights = <int, List<WeightEntry>>{};
  final targets = <int, TargetResult>{};
  final earned = <int, Set<String>>{};
  final ratings = <int, int>{};
  int discount = 0;
  bool referralApplied = false;

  // s18: промокоды/подарки/турниры/оценки — состояние демо в памяти
  final dismissedRatings = <int>{};
  final usedPromos = <String>{};
  final gifts = <Gift>[];
  final giftPlans = <String, int>{};
  final entries = <int, List<TournamentEntryRef>>{};

  /// Через сколько после «скана» спросить «Как прошла тренировка?». На сервере — час (настройка зала);
  /// в демо минута, чтобы тренер увидел карточку, не дожидаясь часа.
  Duration ratingDelay = const Duration(minutes: 1);

  /// Первый вход показывает онбординг, как у нового клиента.
  bool pendingOnboarding = true;
  int _id = 100;
  int nextId() => ++_id;

  static const sections = <Section>[
    Section(id: 1, name: 'ММА', description: 'Смешанные единоборства: стойка, партер, спарринги.', color: '#E10600', icon: 'sports_mma', capacity: 15, requiresBooking: true, trainerIds: [2]),
    Section(id: 2, name: 'Бокс', description: 'Классический бокс: техника, работа на лапах, лёгкие спарринги.', color: '#F5B301', icon: 'sports_martial_arts', capacity: 20, trainerIds: [1]),
    Section(id: 3, name: 'Вольная борьба', nameKk: 'Еркін күрес', description: 'Борцовская база: броски, захваты, контроль.', color: '#3B82F6', icon: 'sports_kabaddi', capacity: 18, trainerIds: [3]),
    Section(id: 4, name: 'Кикбоксинг', description: 'Удары руками и ногами, работа в клинче.', color: '#22C55E', icon: 'sports_handball', capacity: 20, trainerIds: [1, 2]),
    Section(id: 5, name: 'Грэпплинг', description: 'Борьба в партере без ударов, болевые и удушающие.', color: '#A855F7', icon: 'sports_gymnastics', capacity: 14, requiresBooking: true, trainerIds: [3]),
    Section(id: 6, name: 'Детские группы', nameKk: 'Балалар топтары', ageMin: 6, ageMax: 14, description: 'Дети 6–14 лет: ОФП, основы борьбы и бокса в игровой форме.', color: '#06B6D4', icon: 'child_care', capacity: 16, isKids: true, trainerIds: [3, 1]),
  ];

  static const trainers = <Trainer>[
    Trainer(id: 1, name: 'Бауыржан Сериков', bio: 'Тренер по боксу и кикбоксингу, 12 лет тренерского стажа. Воспитал более 20 призёров городских турниров.', regalia: 'МС по боксу · Чемпион РК среди взрослых', sectionIds: [2, 4, 6]),
    Trainer(id: 2, name: 'Данияр Оспанов', bio: 'Бывший профессиональный боец ММА, ведёт взрослые группы и спарринги.', regalia: 'Профессиональный боец ММА · 14 побед', sectionIds: [1, 4]),
    Trainer(id: 3, name: 'Ерлан Нурпеисов', bio: 'Мастер спорта по вольной борьбе, работает с детьми и новичками.', regalia: 'МС по вольной борьбе · Судья республиканской категории', sectionIds: [3, 5, 6]),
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
      ),
    const Plan(id: 20, name: 'Бокс + ММА · 20 занятий', description: 'Комбо: ходите на бокс и ММА по одному абонементу.', sectionIds: [2, 1], price: 32000, visits: 20),
    const Plan(id: 21, name: 'Безлимит · все секции', description: 'Неограниченное число тренировок во всех взрослых секциях.', sectionIds: [1, 2, 3, 4, 5], price: 45000, visits: null),
  ];

  /// Демо-промокод зала (настоящие создаёт владелец в админке «Промокоды»).
  static const promoCodes = <String, int>{'BAIBEK10': 10};

  /// Демо-календарь соревнований — контент зала, как новости; людей и результатов не выдумываем.
  static List<Tournament> demoTournaments() {
    final today = almatyToday();
    return [
      Tournament(
        id: 1, name: 'Открытый турнир Baibek Fighters', nameKk: 'Baibek Fighters ашық турнирі', date: isoDate(today.add(const Duration(days: 14))),
        city: 'Алматы', discipline: 'ММА, грэпплинг', sectionId: 1, canApply: true,
        applyUntil: isoDate(today.add(const Duration(days: 9))),
        description: 'Взвешивание накануне, категории по весу и возрасту. Нужны капа, бинты и справка от врача.',
        descriptionKk: 'Салмақ өлшеу бір күн бұрын, санаттар салмақ пен жас бойынша. Капа, бинт және дәрігер анықтамасы керек.',
      ),
      Tournament(
        id: 2, name: 'Кубок города по боксу', nameKk: 'Бокстан қала кубогы', date: isoDate(today.add(const Duration(days: 33))),
        dateEnd: isoDate(today.add(const Duration(days: 35))), city: 'Алматы', discipline: 'Бокс', sectionId: 2, canApply: true,
        description: 'Юниоры и взрослые. Заявку подтверждает тренер.', descriptionKk: 'Жасөспірімдер мен ересектер. Өтінімді жаттықтырушы растайды.',
      ),
    ];
  }

  static final news = <NewsItem>[
    const NewsItem(id: 1, title: 'Открытый турнир Baibek Fighters', body: '25 октября — открытый турнир по ММА и грэпплингу. Регистрация у тренера до 20 октября. Призовой фонд и медали для всех участников.'),
    const NewsItem(id: 2, title: 'Сбор в горах: 3–5 ноября', body: 'Выездной сбор: кардио, борьба, спарринги и баня. Количество мест ограничено — запишитесь у администратора.'),
    const NewsItem(id: 3, title: 'Акция: приведи друга', body: 'Другу — скидка 10% на первый абонемент, тебе — +2 посещения после его покупки.'),
  ];

  /// Профиль — пустой: имя, дата рождения, рост и вес появятся только из того, что человек введёт сам.
  /// Ни абонементов, ни посещений, ни платежей, ни уведомлений заранее нет.
  void _seed() {
    profiles.add(const Profile(id: 1));
    attendances[1] = [];
    streaks[1] = const Streak();
    weights[1] = [];
    earned[1] = {};
  }

  Future<T> run<T>(T Function() fn) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    return fn();
  }

  Profile profile(int id) => profiles.firstWhere((p) => p.id == id, orElse: () => throw const ApiException(404, 'profile_not_found', 'Профиль не найден'));

  List<Membership> membershipsOf(int profileId) => memberships.where((m) => m.profileId == profileId).toList().reversed.toList();

  Membership? mainMembership(int profileId) {
    final all = membershipsOf(profileId);
    for (final status in ['active', 'exhausted', 'expired']) {
      final m = all.where((e) => e.status == status);
      if (m.isNotEmpty) return m.first;
    }
    return null;
  }

  int totalVisits(int profileId) => (attendances[profileId] ?? const []).length;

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
  Future<void> onSessionExpired() async {}

  @override
  Future<bool> restoreSession() async => _in;

  @override
  Future<void> requestOtp(String phone) => store.run(() {});

  @override
  Future<AuthSession> verifyOtp(String phone, String code, {String? referralCode, bool consent = false, String? consentVersion}) => store.run(() {
        if (code != '0000') throw const ApiException(400, 'otp_invalid', 'Неверный код');
        _in = true;
        store.user = store.user.copyWith(phone: phone);
        var isNew = false;
        if (store.pendingOnboarding) {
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

  /// Демо: тот же формат, что GET /app/config, из локального assets/demo/app_config.json
  /// (встроен в код tool/gen_demo_config.py; заглушка зала до заполнения админки).
  /// Тесты подменяют [DemoStore.configJson], чтобы проверить смену бренда без сети.
  @override
  Future<ConfigFetch> appConfig({String? etag}) async {
    if (s.latency > Duration.zero) await Future<void>.delayed(s.latency);
    final json = s.configJson ?? jsonDecode(kDemoAppConfig) as Map<String, dynamic>;
    final version = '"${json['version']}"';
    return etag == version ? ConfigFetch(etag: etag) : ConfigFetch(json: json, etag: version);
  }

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
          totalVisits: s.totalVisits(profileId),
          birthday: _birthday(p),
          ratePrompt: _ratePrompt(profileId),
        );
      });

  /// Как на сервере: свежая отметка без оценки, не закрытая, старше задержки и моложе суток.
  RatePrompt? _ratePrompt(int profileId) {
    final now = DateTime.now();
    for (final a in s.attendances[profileId] ?? const <Attendance>[]) {
      final age = now.difference(a.checkedAt);
      if (age > const Duration(hours: 24)) break;
      if (age < s.ratingDelay || s.ratings.containsKey(a.id) || s.dismissedRatings.contains(a.id) || a.section == null) continue;
      final sec = DemoStore.sections.firstWhere((x) => x.id == a.section!.id);
      final tr = DemoStore.trainers.where((t) => sec.trainerIds.contains(t.id)).firstOrNull;
      return RatePrompt(attendanceId: a.id, date: a.date, section: a.section!, sectionNameKk: sec.nameKk, trainerName: tr?.name);
    }
    return null;
  }

  /// Праздничная карточка — по дате рождения, которую клиент ввёл сам; тексты — как шаблоны сервера по умолчанию.
  BirthdayCard? _birthday(Profile selected) {
    final today = almatyToday();
    bool isToday(String? iso) {
      if (iso == null || iso.isEmpty) return false;
      final d = parseDate(iso);
      return d.month == today.month && d.day == today.day;
    }
    final candidates = [selected, if (!selected.isChild) ...s.profiles.where((p) => p.isChild)];
    final p = candidates.where((c) => isToday(c.birthDate) && c.firstName.isNotEmpty).firstOrNull;
    if (p == null) return null;
    final kk = s.user.lang == 'kk';
    final n = p.firstName;
    final title = p.isChild ? (kk ? 'Бүгін $n туған күні! 🎉' : 'Сегодня день рождения у $n! 🎉') : (kk ? 'Туған күніңмен, $n! 🎉' : 'С днём рождения, $n! 🎉');
    final body = p.isChild
        ? (kk ? 'BAIBEK FIGHTERS командасы $n құттықтап, денсаулық, батылдық және жаңа жеңістер тілейді. Жаттығуда күтеміз!' : 'Команда BAIBEK FIGHTERS поздравляет $n и желает здоровья, смелости и новых побед. Ждём на тренировке!')
        : (kk ? 'BAIBEK FIGHTERS командасы құттықтайды! Денсаулық, күш және рингте де, өмірде де жаңа жеңістер.' : 'Команда BAIBEK FIGHTERS поздравляет тебя! Здоровья, сил и новых побед — на ринге и в жизни.');
    return BirthdayCard(profileId: p.id, name: n, isChild: p.isChild, title: title, body: body);
  }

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
        return s.memberships.firstWhere((e) => e.id == id, orElse: () => throw const ApiException(404, 'membership_not_found', 'Абонемент не найден'));
      });

  @override
  Future<PaymentResult> pay(int planId, int profileId, {String? promoCode}) => s.run(() {
        final plan = DemoStore.plans.firstWhere((p) => p.id == planId);
        final today = almatyToday();
        var amount = (plan.price * (100 - s.discount) / 100).round();
        final quote = promoCode == null || promoCode.trim().isEmpty ? null : _quote(plan, promoCode);
        if (quote != null && quote.amount <= amount) {
          amount = quote.amount;
          s.usedPromos.add(quote.code);
        }
        final m = Membership(
          id: s.nextId(), profileId: profileId, planId: plan.id, name: plan.name, sectionIds: plan.sectionIds, status: 'active',
          visitsTotal: plan.visits, visitsLeft: plan.visits, startsOn: isoDate(today),
          endsOn: isoDate(today.add(Duration(days: plan.durationDays - 1))), durationDays: plan.durationDays,
          daysLeft: plan.durationDays,
        );
        s.memberships.add(m);
        final pay = Payment(id: s.nextId(), profileId: profileId, planId: plan.id, planName: plan.name, membershipId: m.id, amount: amount, discount: plan.price - amount, method: 'mock', createdAt: DateTime.now(), paidAt: DateTime.now());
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

  @override
  Future<void> dismissRating(int attendanceId) => s.run(() => s.dismissedRatings.add(attendanceId));

  /// Та же логика, что на сервере: неизвестный/использованный код — ошибка с кодом promo_*.
  PromoQuote _quote(Plan plan, String raw) {
    final code = raw.trim().toUpperCase().replaceAll(' ', '');
    final pct = DemoStore.promoCodes[code];
    if (pct == null) throw const ApiException(404, 'promo_not_found', 'Такого промокода нет');
    if (s.usedPromos.contains(code)) throw const ApiException(409, 'promo_used', 'Вы уже использовали этот промокод');
    final d = plan.price * pct ~/ 100;
    return PromoQuote(code: code, price: plan.price, amount: plan.price - d, discount: d, applied: 'promo');
  }

  @override
  Future<PromoQuote> promoCheck(int planId, String code) => s.run(() {
        final plan = DemoStore.plans.firstWhere((p) => p.id == planId);
        final q = _quote(plan, code);
        final ref = (plan.price * (100 - s.discount) / 100).round();
        if (ref < q.amount) return PromoQuote(code: q.code, price: plan.price, amount: ref, discount: plan.price - ref, applied: 'referral');
        return q;
      });

  @override
  Future<Gift> buyGift({required int planId, required String recipientName, required String recipientPhone, String message = '', String? promoCode}) => s.run(() {
        final plan = DemoStore.plans.firstWhere((p) => p.id == planId);
        var amount = plan.price;
        if (promoCode != null && promoCode.trim().isNotEmpty) {
          final q = _quote(plan, promoCode);
          amount = q.amount;
          s.usedPromos.add(q.code);
        }
        const abc = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
        final rnd = Random();
        final raw = List.generate(8, (_) => abc[rnd.nextInt(abc.length)]).join();
        final code = '${raw.substring(0, 4)}-${raw.substring(4)}';
        final g = Gift(
          code: code, planName: plan.name, planId: plan.id, recipientName: recipientName.trim(), recipientPhone: recipientPhone,
          message: message.trim(), status: 'active', expiresOn: isoDate(almatyToday().add(const Duration(days: 90))),
          createdAt: DateTime.now(), amount: amount, link: 'https://baibekfighters.kz/gift/$code', visits: plan.visits, durationDays: plan.durationDays,
        );
        s.gifts.insert(0, g);
        s.giftPlans[code] = plan.id;
        s.payments.add(Payment(id: s.nextId(), profileId: s.profiles.first.id, planId: plan.id, planName: plan.name, amount: amount,
            discount: plan.price - amount, gift: true, createdAt: DateTime.now(), paidAt: DateTime.now()));
        return g;
      });

  @override
  Future<GiftsData> gifts() => s.run(() => GiftsData(sent: List.of(s.gifts)));

  Gift _gift(String raw) {
    final norm = raw.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    final code = norm.length == 8 ? '${norm.substring(0, 4)}-${norm.substring(4)}' : norm;
    return s.gifts.firstWhere((g) => g.code == code, orElse: () => throw const ApiException(404, 'gift_not_found', 'Подарок с таким кодом не найден'));
  }

  @override
  Future<Gift> giftPreview(String code) => s.run(() => _gift(code));

  /// В демо получатель и покупатель — один телефон: подарок можно активировать самому себе или ребёнку.
  @override
  Future<Membership> redeemGift(String code, int profileId) => s.run(() {
        final g = _gift(code);
        if (g.status == 'redeemed') throw const ApiException(409, 'gift_redeemed', 'Этот подарок уже активирован');
        final plan = DemoStore.plans.firstWhere((p) => p.id == s.giftPlans[g.code]);
        final today = almatyToday();
        final m = Membership(
          id: s.nextId(), profileId: profileId, planId: plan.id, name: plan.name, sectionIds: plan.sectionIds, status: 'active',
          visitsTotal: plan.visits, visitsLeft: plan.visits, startsOn: isoDate(today),
          endsOn: isoDate(today.add(Duration(days: plan.durationDays - 1))), durationDays: plan.durationDays, daysLeft: plan.durationDays,
        );
        s.memberships.add(m);
        s.gifts[s.gifts.indexOf(g)] = g.copyWith(status: 'redeemed');
        return m;
      });

  Tournament _withEntries(Tournament t) => t.copyWith(myEntries: List.of(s.entries[t.id] ?? const []));

  @override
  Future<TournamentList> tournaments() => s.run(() => TournamentList(upcoming: DemoStore.demoTournaments().map(_withEntries).toList()));

  @override
  Future<Tournament> tournament(int id) => s.run(() => _withEntries(DemoStore.demoTournaments()
      .firstWhere((t) => t.id == id, orElse: () => throw const ApiException(404, 'tournament_not_found', 'Турнир не найден'))));

  @override
  Future<void> applyTournament(int id, int profileId, {String weightClass = '', String note = ''}) => s.run(() {
        final list = s.entries.putIfAbsent(id, () => []);
        list.removeWhere((e) => e.profileId == profileId);
        list.add(TournamentEntryRef(profileId: profileId, status: 'applied', weightClass: weightClass.trim()));
      });

  @override
  Future<void> withdrawTournament(int id, int profileId) => s.run(() => s.entries[id]?.removeWhere((e) => e.profileId == profileId));

  /// Результаты — только реальные из админки: в демо их нет (без выдуманных бойцов).
  @override
  Future<ResultsBoard> results() => s.run(() => const ResultsBoard());

  @override
  Future<Medals> medals(int profileId) => s.run(() => const Medals());

  FamilyMember _member(Profile p) {
    final today = isoDate(almatyToday());
    final att = s.attendances[p.id] ?? const <Attendance>[];
    final last = att.firstOrNull;
    return FamilyMember(
      profile: p,
      membership: s.mainMembership(p.id),
      membershipsCount: s.membershipsOf(p.id).length,
      streak: s.streaks[p.id] ?? const Streak(),
      visitsMonth: att.where((a) => a.date.startsWith(today.substring(0, 7))).length,
      lastVisitDate: last?.date,
      lastVisitAt: last?.checkedAt,
      lastVisitSection: last?.section?.name,
      checkedInToday: last?.date == today,
    );
  }

  @override
  Future<List<FamilyMember>> family() =>
      s.run(() => [for (final p in s.profiles.where((p) => !p.isChild)) _member(p), for (final p in s.profiles.where((p) => p.isChild)) _member(p)]);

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
    ('first_tournament', 'Первый турнир', 'Алғашқы турнир', 'Выступил на турнире за зал', 'Зал атынан турнирге шықтың', 'sports'),
    ('medal_gold', 'Золото турнира', 'Турнир алтыны', '1 место на турнире', 'Турнирде 1-орын', 'emoji_events'),
    ('medal_silver', 'Серебро турнира', 'Турнир күмісі', '2 место на турнире', 'Турнирде 2-орын', 'military_tech'),
    ('medal_bronze', 'Бронза турнира', 'Турнир қоласы', '3 место на турнире', 'Турнирде 3-орын', 'workspace_premium'),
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
  Future<Leaderboard> leaderboard({int? sectionId, String? month, int? profileId}) => s.run(() {
        // выдуманных людей нет: в рейтинге только сам клиент и только если у него есть посещения за месяц
        final pid = profileId ?? 1;
        final mo = month ?? isoDate(almatyToday()).substring(0, 7);
        final mine = (s.attendances[pid] ?? const []).where((a) => a.date.startsWith(mo) && (sectionId == null || a.section?.id == sectionId)).length;
        final hidden = s.user.hideFromLeaderboard;
        final p = s.profile(pid);
        final items = <LeaderboardEntry>[if (mine > 0 && !hidden) LeaderboardEntry(rank: 1, profileId: pid, name: p.name.isEmpty ? '—' : p.name, visits: mine, me: true)];
        return Leaderboard(month: mo, items: items, myRank: items.isEmpty ? null : 1, myVisits: mine, hidden: hidden);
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
  Future<ReferralInfo> referral() => s.run(() => ReferralInfo(code: s.user.referralCode, invited: 0, rewarded: 0, bonusVisitsEarned: 0, appliedCode: s.referralApplied));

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

  /// «Скан» администратором: −1 посещение, +1 к стрику, запись в историю, новая ачивка при пороге.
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
          weekBest: st.weekBest, lastAttendance: today,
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
