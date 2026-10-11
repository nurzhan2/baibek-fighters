import '../core/format.dart';
import '../data/api_client.dart';
import '../data/demo_repositories.dart';
import '../models/client_features.dart';
import '../models/models.dart';
import 'models.dart';
import 'repository.dart';

/// Демо-режим Baibek Staff (`--dart-define=DEMO=true`): локальные данные в памяти, без бэкенда.
/// Личных данных нет — клиенты называются «Демо-клиент N», телефоны — заглушки +7 700 000 00 NN.
/// Секции, тарифы и расписание — те же демо-данные зала, что у клиентского приложения ([DemoStore]).
/// Вход: логин `trainer` — тренер (только свои группы, без денег), любой другой — администратор; пароль любой.
class DemoStaffRepository implements StaffRepository {
  final Duration latency;
  DemoStaffRepository({this.latency = const Duration(milliseconds: 250)}) {
    _seed();
  }

  /// карточка тренера демо-сотрудника «тренер» (секции Бокс, Кикбоксинг, Детские группы)
  static const demoTrainerId = 1;

  StaffUser? _me;
  int _id = 1000;
  int _nextId() => ++_id;

  final clients = <StaffClient>[];
  final parentOf = <int, int>{}; // ребёнок → взрослый
  final memberships = <int, List<Membership>>{};
  final attendances = <int, List<StaffAttendance>>{};
  final streaks = <int, Streak>{};
  final notes = <int, List<StaffNote>>{};
  final payments = <int, List<StaffPayment>>{};
  final todayCheckins = <TodayCheckin>[];
  final todaySales = <SaleRow>[];
  final _usedTokens = <String>{};
  final _replay = <String, Object>{};

  Future<T> _run<T>(T Function() fn) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    return fn();
  }

  String get _today => isoDate(almatyToday());
  String get _now => '${almatyNow().hour.toString().padLeft(2, '0')}:${almatyNow().minute.toString().padLeft(2, '0')}';

  void _seed() {
    final t = almatyToday();
    String d(int days) => isoDate(t.add(Duration(days: days)));
    Membership mem(int pid, int planId, {int? left, required int endsIn, String? status}) {
      final plan = DemoStore.plans.firstWhere((p) => p.id == planId);
      return Membership(
        id: _nextId(),
        profileId: pid,
        planId: planId,
        name: plan.name,
        sectionIds: plan.sectionIds,
        status: status ?? 'active',
        visitsTotal: plan.visits,
        visitsLeft: plan.visits == null ? null : left,
        startsOn: d(endsIn - 30),
        endsOn: d(endsIn),
        daysLeft: endsIn,
      );
    }

    for (var i = 1; i <= 8; i++) {
      clients.add(StaffClient(id: i, name: 'Демо-клиент $i', phone: '+7700000000$i'));
    }
    clients.add(const StaffClient(id: 9, name: 'Демо-ребёнок 1', isChild: true, phone: '+77000000003'));
    parentOf[9] = 3;
    memberships[1] = [mem(1, 12, left: 7, endsIn: 18)]; // Бокс
    memberships[2] = [mem(2, 11, left: 3, endsIn: 9)]; // ММА
    memberships[3] = [mem(3, 21, endsIn: 25)]; // безлимит
    memberships[4] = [mem(4, 14, left: 0, endsIn: 12, status: 'exhausted')]; // кикбоксинг, посещения кончились
    memberships[5] = [mem(5, 13, left: 4, endsIn: -3, status: 'expired')]; // борьба, истёк
    memberships[7] = [mem(7, 20, left: 15, endsIn: 21)]; // бокс + ММА
    memberships[8] = [mem(8, 15, left: 9, endsIn: 27)]; // грэпплинг
    memberships[9] = [mem(9, 16, left: 5, endsIn: 14)]; // детские группы
    const st = [0, 12, 4, 31, 0, 0, 0, 7, 2, 5];
    for (final c in clients) {
      streaks[c.id] = Streak(current: st[c.id], best: st[c.id] + 3, weekCurrent: st[c.id] ~/ 3);
      attendances[c.id] = [];
      notes[c.id] = [];
      payments[c.id] = [];
    }
    notes[3]!.add(StaffNote(id: _nextId(), text: 'Демо-заметка: просит напомнить о турнире', by: 'Демо-администратор', createdAt: DateTime.now().subtract(const Duration(days: 2))));
    // уже было утром: две отметки и одна продажа — чтобы «Сегодня» не было пустым
    _addCheckin(1, 2, '07:05', 'qr', 'Демо-администратор');
    _addCheckin(7, 2, '07:12', 'qr', 'Демо-администратор');
    final p = DemoStore.plans.firstWhere((p) => p.id == 15); // грэпплинг
    payments[8]!.add(StaffPayment(id: _nextId(), amount: 20000, method: SaleMethod.cash, plan: p.name, by: 'Демо-администратор', createdAt: DateTime.now()));
    todaySales.add(SaleRow(id: _nextId(), time: '09:40', amount: 20000, method: SaleMethod.cash, plan: p.name, client: 'Демо-клиент 8', by: 'Демо-администратор'));
  }

  void _addCheckin(int pid, int sectionId, String time, String method, String by) {
    final sec = DemoStore.sections.firstWhere((s) => s.id == sectionId);
    final brief = SectionBrief(id: sec.id, name: sec.name, color: sec.color);
    attendances[pid]!.insert(0, StaffAttendance(id: _nextId(), date: _today, time: time, section: brief, method: method, by: by));
    todayCheckins.insert(0, TodayCheckin(id: _nextId(), time: time, profile: _client(pid), section: brief, method: method, by: by));
  }

  StaffClient _client(int id) =>
      clients.firstWhere((c) => c.id == id, orElse: () => throw const ApiException(404, 'client_not_found', 'Клиент не найден'));

  Membership? _main(int pid) {
    final ms = memberships[pid] ?? const [];
    final live = ms.where((m) => m.isActive).toList();
    if (live.isNotEmpty) return live.first;
    return ms.isEmpty ? null : ms.first;
  }

  StaffClient _withMembership(StaffClient c) =>
      StaffClient(id: c.id, name: c.name, avatarUrl: c.avatarUrl, isChild: c.isChild, phone: c.phone, membership: _main(c.id));

  StaffUser get _user => _me ?? (throw const ApiException(401, 'unauthorized', 'Войдите заново'));

  Set<int>? get _allowed => _user.isTrainer
      ? DemoStore.sections.where((s) => s.trainerIds.contains(demoTrainerId)).map((s) => s.id).toSet()
      : null;

  void _need(String perm) {
    if (!_user.can(perm)) throw const ApiException(403, 'forbidden', 'Недостаточно прав');
  }

  bool _visible(int pid) {
    final allowed = _allowed;
    if (allowed == null) return true;
    final secs = {for (final m in memberships[pid] ?? const <Membership>[]) ...m.sectionIds, for (final a in attendances[pid] ?? const <StaffAttendance>[]) a.section.id};
    return secs.any(allowed.contains);
  }

  // ---------- вход ----------
  @override
  Future<StaffUser?> restore() async => _me;

  @override
  Future<StaffUser> login(String login, String password) => _run(() {
        if (login.trim().isEmpty || password.isEmpty) throw const ApiException(401, 'bad_credentials', 'Неверный телефон/логин или пароль');
        final trainer = login.trim().toLowerCase().contains('trainer') || login.trim().toLowerCase().contains('тренер');
        _me = trainer
            ? const StaffUser(id: 2, name: 'Демо-тренер', login: 'trainer', role: 'trainer', roleTitle: 'Тренер', permissions: {Perm.scan, Perm.checkin})
            : const StaffUser(id: 1, name: 'Демо-администратор', login: 'admin', role: 'admin', roleTitle: 'Администратор', permissions: {
                Perm.scan, Perm.checkin, Perm.sell, Perm.money, Perm.clientsCreate, 'clients_all', Perm.classesAll,
              });
        return _me!;
      });

  @override
  Future<void> logout() async => _me = null;

  // ---------- отметка ----------
  ScanResult _result(String code, {int? pid, SectionBrief? section, List<SectionBrief> options = const []}) {
    const messages = {
      'ok': 'Пропущен',
      'qr_invalid': 'QR недействителен',
      'qr_expired': 'QR просрочен — обновите QR в приложении',
      'qr_used': 'QR уже использован — обновите QR в приложении',
      'not_found': 'Клиент не найден',
      'no_membership': 'Нет абонемента на эту секцию',
      'expired': 'Абонемент истёк',
      'no_visits': 'Посещения закончились',
      'already_checked_in': 'Уже отмечен сегодня',
      'choose_section': 'Выберите секцию',
      'other_section': 'Клиент другой группы — отметит администратор',
    };
    return ScanResult(
      ok: code == 'ok',
      code: code,
      message: messages[code] ?? code,
      profile: pid == null ? null : _client(pid),
      section: section,
      membership: pid == null ? null : _main(pid),
      streak: pid == null ? null : streaks[pid],
      totalVisits: pid == null ? null : (attendances[pid]?.length ?? 0) + 40,
      options: options,
    );
  }

  ScanResult _checkin(int pid, int? sectionId, String method) {
    if (!clients.any((c) => c.id == pid)) return _result('not_found');
    final ms = memberships[pid] ?? const <Membership>[];
    final valid = ms.where((m) => m.isActive).toList();
    if (valid.isEmpty) {
      final code = ms.isEmpty ? 'no_membership' : ms.any((m) => m.status == 'exhausted') ? 'no_visits' : 'expired';
      return _result(code, pid: pid);
    }
    final allowed = _allowed;
    final candidates = <int>{for (final m in valid) ...m.sectionIds.where((s) => allowed == null || allowed.contains(s))};
    if (candidates.isEmpty) return _result('other_section', pid: pid);
    SectionBrief brief(int id) {
      final s = DemoStore.sections.firstWhere((e) => e.id == id);
      return SectionBrief(id: s.id, name: s.name, color: s.color);
    }

    if (sectionId == null) {
      if (candidates.length == 1) {
        sectionId = candidates.first;
      } else {
        final live = candidates.where(_runningNow).toList();
        if (live.length == 1) {
          sectionId = live.first;
        } else {
          final opts = candidates.map((id) => SectionBrief(id: id, name: brief(id).name, current: _runningNow(id))).toList()
            ..sort((a, b) => (a.current == b.current) ? a.name.compareTo(b.name) : (a.current ? -1 : 1));
          return _result('choose_section', pid: pid, options: opts);
        }
      }
    } else if (!candidates.contains(sectionId)) {
      return _result(allowed != null && !allowed.contains(sectionId) ? 'other_section' : 'no_membership', pid: pid);
    }
    final sec = brief(sectionId);
    if ((attendances[pid] ?? const []).any((a) => a.date == _today && a.section.id == sectionId)) {
      return _result('already_checked_in', pid: pid, section: sec);
    }
    final mi = ms.indexWhere((m) => m.isActive && m.sectionIds.contains(sectionId));
    final m = ms[mi];
    if (!m.unlimited) {
      final left = (m.visitsLeft ?? 0) - 1;
      ms[mi] = m.copyWith(visitsLeft: left, status: left <= 0 ? 'exhausted' : 'active');
    }
    final s = streaks[pid] ?? const Streak();
    streaks[pid] = Streak(current: s.current + 1, best: s.current + 1 > s.best ? s.current + 1 : s.best, weekCurrent: s.weekCurrent, weekBest: s.weekBest);
    _addCheckin(pid, sectionId, _now, method, _user.name);
    final res = _result('ok', pid: pid, section: sec);
    // «ачивка» в демо — на круглом стрике, чтобы было видно, как это выглядит на зелёном экране
    final cur = streaks[pid]!.current;
    return cur % 5 == 0 ? ScanResult(ok: true, code: 'ok', message: res.message, profile: res.profile, section: sec, membership: res.membership, streak: res.streak, totalVisits: res.totalVisits, newAchievements: ['Стрик $cur']) : res;
  }

  bool _runningNow(int sectionId) {
    final now = almatyNow();
    final mins = now.hour * 60 + now.minute;
    int m(String hhmm) => int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3, 5));
    return DemoStore.slots.any((s) => s.section == sectionId && s.wd == now.weekday - 1 && m(s.from) - 30 <= mins && mins <= m(s.to));
  }

  @override
  Future<ScanResult> scan(String token, {int? sectionId, required String requestId}) => _run(() {
        _need(Perm.scan);
        final cached = _replay[requestId];
        if (cached is ScanResult) return cached;
        final parts = token.trim().split('.');
        ScanResult res;
        if (parts.length != 4 || parts[0] != 'bf1' || int.tryParse(parts[1]) == null || int.tryParse(parts[2]) == null) {
          res = _result('qr_invalid');
        } else if (int.parse(parts[2]) < DateTime.now().millisecondsSinceEpoch ~/ 1000) {
          res = _result('qr_expired');
        } else if (_usedTokens.contains(token.trim())) {
          // QR клиентского демо (профиль 1) → «Демо-клиент 1»
          res = _result('qr_used', pid: clients.any((c) => c.id == int.parse(parts[1])) ? int.parse(parts[1]) : 1);
        } else {
          final pid = clients.any((c) => c.id == int.parse(parts[1])) ? int.parse(parts[1]) : 1;
          res = _checkin(pid, sectionId, 'qr');
          if (res.ok) _usedTokens.add(token.trim());
        }
        if (!res.needsSection) _replay[requestId] = res;
        return res;
      });

  @override
  Future<ScanResult> checkin(int profileId, {int? sectionId, required String requestId}) => _run(() {
        _need(Perm.checkin);
        if (!_visible(profileId)) throw const ApiException(403, 'forbidden', 'Это клиент другой группы');
        final cached = _replay[requestId];
        if (cached is ScanResult) return cached;
        final res = _checkin(profileId, sectionId, 'manual');
        if (!res.needsSection) _replay[requestId] = res;
        return res;
      });

  /// QR, который «покажет» демо-клиент: для кнопок симуляции скана (в эмуляторе камеры нет).
  String demoToken(int profileId) => 'bf1.$profileId.${DateTime.now().millisecondsSinceEpoch ~/ 1000 + 60}.DEMO${_nextId()}';

  /// Клиент для «успешного» демо-скана: действующий абонемент на одну доступную секцию (без выбора секции)
  /// и ещё не отмеченный сегодня; таких не осталось — первый подходящий (покажет «уже отмечен»).
  int demoOkClient() {
    final allowed = _allowed;
    int? fallback;
    for (final c in clients) {
      final secs = {
        for (final m in memberships[c.id] ?? const <Membership>[])
          if (m.isActive) ...m.sectionIds.where((id) => allowed == null || allowed.contains(id)),
      };
      if (secs.length != 1) continue;
      fallback ??= c.id;
      if (!(attendances[c.id] ?? const []).any((a) => a.date == _today)) return c.id;
    }
    return fallback ?? 1;
  }

  // ---------- клиенты ----------
  @override
  Future<List<StaffClient>> searchClients(String q) => _run(() {
        final query = q.trim().toLowerCase();
        if (query.length < 2) return const <StaffClient>[];
        final digits = query.replaceAll(RegExp(r'\D'), '');
        return clients
            .where((c) => _visible(c.id) && (c.name.toLowerCase().contains(query) || (digits.length >= 3 && (c.phone ?? '').contains(digits))))
            .map(_withMembership)
            .toList();
      });

  @override
  Future<StaffClient> createClient({required String phone, required String name}) => _run(() {
        _need(Perm.clientsCreate);
        final digits = phone.replaceAll(RegExp(r'\D'), '');
        if (digits.length < 10) throw const ApiException(422, 'phone_invalid', 'Введите номер в формате +7XXXXXXXXXX');
        final norm = '+7${digits.substring(digits.length - 10)}';
        final same = clients.where((c) => c.phone == norm && !c.isChild);
        if (same.isNotEmpty) return same.first;
        final c = StaffClient(id: _nextId(), name: name.trim(), phone: norm);
        clients.add(c);
        for (final m in [attendances, notes, payments]) {
          m[c.id] = [];
        }
        streaks[c.id] = const Streak();
        return c;
      });

  @override
  Future<StaffClient> addChild(int parentId, {required String name}) => _run(() {
        _need(Perm.clientsCreate);
        final parent = _client(parentId);
        final c = StaffClient(id: _nextId(), name: name.trim(), isChild: true, phone: parent.phone);
        clients.add(c);
        parentOf[c.id] = parentId;
        for (final m in [attendances, notes, payments]) {
          m[c.id] = [];
        }
        streaks[c.id] = const Streak();
        return c;
      });

  @override
  Future<ClientCard> client(int id) => _run(() {
        final c = _client(id);
        if (!_visible(id)) throw const ApiException(403, 'forbidden', 'Это клиент другой группы');
        final parentId = parentOf[id];
        return ClientCard(
          profile: c,
          parent: parentId == null ? null : _client(parentId),
          children: [for (final e in parentOf.entries) if (e.value == id) _withMembership(_client(e.key))],
          memberships: List<Membership>.of(memberships[id] ?? const <Membership>[]),
          streak: streaks[id] ?? const Streak(),
          totalVisits: (attendances[id]?.length ?? 0) + (c.id <= 9 ? 40 - c.id * 3 : 0),
          achievements: c.id <= 9 ? 9 - c.id : 0,
          attendances: List.of(attendances[id] ?? const []),
          notes: List.of(notes[id] ?? const []),
          payments: _user.can(Perm.money) ? List.of(payments[id] ?? const []) : null,
        );
      });

  @override
  Future<StaffNote> addNote(int profileId, String text) => _run(() {
        final n = StaffNote(id: _nextId(), text: text.trim(), by: _user.name, createdAt: DateTime.now());
        notes.putIfAbsent(profileId, () => []).insert(0, n);
        return n;
      });

  // ---------- продажа ----------
  /// Демо-промокод зала — тот же, что в клиентском демо (настоящие создаёт владелец в админке).
  PromoQuote _promo(int price, String raw) {
    final code = raw.trim().toUpperCase();
    final pct = DemoStore.promoCodes[code];
    if (pct == null) throw const ApiException(404, 'promo_not_found', 'Такого промокода нет');
    final d = price * pct ~/ 100;
    return PromoQuote(code: code, price: price, amount: price - d, discount: d, applied: 'promo');
  }

  @override
  Future<PromoQuote> checkPromo({required int planId, required String code, int? profileId}) => _run(() {
        _need(Perm.sell);
        final plan = DemoStore.plans.firstWhere((p) => p.id == planId, orElse: () => throw const ApiException(404, 'plan_not_found', 'Тариф не найден'));
        return _promo(plan.price, code);
      });

  @override
  Future<List<SalePlan>> plans() => _run(() {
        _need(Perm.sell);
        String secName(int id) => DemoStore.sections.firstWhere((s) => s.id == id).name;
        return DemoStore.plans
            .map((p) => SalePlan(id: p.id, name: p.name, price: p.price, visits: p.visits, durationDays: p.durationDays, sections: p.sectionIds.map(secName).toList()))
            .toList();
      });

  @override
  Future<Receipt> sell({required int profileId, required int planId, required String method, int? amount, String comment = '', required String requestId, String? promoCode}) => _run(() {
        _need(Perm.sell);
        final cached = _replay[requestId];
        if (cached is Receipt) return cached;
        if (!SaleMethod.all.contains(method)) throw const ApiException(422, 'bad_method', 'Способ оплаты: наличные, Kaspi перевод или Kaspi QR');
        final plan = DemoStore.plans.firstWhere((p) => p.id == planId, orElse: () => throw const ApiException(404, 'plan_not_found', 'Тариф не найден'));
        final c = _client(profileId);
        final t = almatyToday();
        final m = Membership(
          id: _nextId(),
          profileId: profileId,
          planId: plan.id,
          name: plan.name,
          sectionIds: plan.sectionIds,
          status: 'active',
          visitsTotal: plan.visits,
          visitsLeft: plan.visits,
          startsOn: isoDate(t),
          endsOn: isoDate(t.add(Duration(days: plan.durationDays))),
          durationDays: plan.durationDays,
          daysLeft: plan.durationDays,
        );
        memberships.putIfAbsent(profileId, () => []).insert(0, m);
        final promo = promoCode == null || promoCode.trim().isEmpty ? null : _promo(plan.price, promoCode);
        final sum = promo?.amount ?? amount ?? plan.price;
        final pay = StaffPayment(id: _nextId(), amount: sum, method: method, plan: plan.name, comment: comment, by: _user.name, createdAt: DateTime.now());
        payments.putIfAbsent(profileId, () => []).insert(0, pay);
        todaySales.insert(0, SaleRow(id: pay.id, time: _now, amount: sum, method: method, plan: plan.name, client: c.name, by: _user.name));
        final r = Receipt(paymentId: pay.id, number: 'BF-${pay.id.toString().padLeft(6, '0')}', createdAt: DateTime.now(), client: c, plan: plan.name, amount: sum, method: method, comment: comment, staff: _user.name, membership: m, discount: plan.price - sum, promo: promo != null);
        _replay[requestId] = r;
        return r;
      });

  // ---------- сегодня и группы ----------
  @override
  Future<TodayData> today() => _run(() {
        final allowed = _allowed;
        final checkins = todayCheckins.where((c) => allowed == null || allowed.contains(c.section.id)).toList();
        if (!_user.can(Perm.money)) return TodayData(date: _today, checkins: checkins);
        final by = {'cash': 0, 'kaspi_transfer': 0, 'kaspi_qr': 0, 'online': 0};
        for (final s in todaySales) {
          by[s.method] = (by[s.method] ?? 0) + s.amount;
        }
        return TodayData(
          date: _today,
          checkins: checkins,
          cash: CashSummary(total: by.values.fold(0, (a, b) => a + b), count: todaySales.length, byMethod: by),
          sales: List.of(todaySales),
        );
      });

  StaffClass _classOf(({int id, int wd, String from, String to, int section, int trainer, String room}) s) {
    final sec = DemoStore.sections.firstWhere((e) => e.id == s.section);
    final now = almatyNow();
    final mins = now.hour * 60 + now.minute;
    int m(String hhmm) => int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3, 5));
    final state = mins < m(s.from) ? 'upcoming' : mins <= m(s.to) ? 'live' : 'past';
    return StaffClass(
      slotId: s.id,
      date: _today,
      start: s.from,
      end: s.to,
      section: SectionBrief(id: sec.id, name: sec.name, color: sec.color),
      isKids: sec.isKids,
      trainer: DemoStore.trainers.firstWhere((t) => t.id == s.trainer).name,
      room: s.room,
      state: state,
    );
  }

  @override
  Future<ClassesDay> classes() => _run(() {
        final wd = almatyNow().weekday - 1;
        final items = DemoStore.slots
            .where((s) => s.wd == wd && (!_user.isTrainer || s.trainer == demoTrainerId))
            .map(_classOf)
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
        final live = items.where((c) => c.live);
        final up = items.where((c) => c.state == 'upcoming');
        final past = items.where((c) => c.state == 'past');
        return ClassesDay(
          date: _today,
          items: items,
          focusSlotId: live.isNotEmpty ? live.first.slotId : up.isNotEmpty ? up.first.slotId : past.isNotEmpty ? past.last.slotId : null,
        );
      });

  @override
  Future<Roster> roster(int slotId) => _run(() {
        final slot = DemoStore.slots.firstWhere((s) => s.id == slotId, orElse: () => throw const ApiException(404, 'class_not_found', 'Занятие не найдено'));
        if (_user.isTrainer && slot.trainer != demoTrainerId) throw const ApiException(403, 'forbidden', 'Это группа другого тренера');
        final rows = <RosterRow>[];
        for (final c in clients) {
          final ms = (memberships[c.id] ?? const <Membership>[]).where((m) => m.sectionIds.contains(slot.section)).toList();
          final came = (attendances[c.id] ?? const <StaffAttendance>[]).where((a) => a.date == _today && a.section.id == slot.section);
          if (ms.isEmpty && came.isEmpty) continue;
          final m = ms.isEmpty ? null : ms.firstWhere((e) => e.isActive, orElse: () => ms.first);
          if (m != null && !m.isActive && came.isEmpty) continue; // истёкшие не ждём
          rows.add(RosterRow(
            profile: c,
            booked: DemoStore.sections.firstWhere((s) => s.id == slot.section).requiresBooking && c.id.isOdd,
            came: came.isNotEmpty,
            checkedAt: came.isEmpty ? null : came.first.time,
            membershipName: m?.name,
            membershipStatus: m?.status,
            visitsLeft: m?.visitsLeft,
            endsOn: m?.endsOn,
          ));
        }
        rows.sort((a, b) => a.came == b.came ? a.profile.name.compareTo(b.profile.name) : (a.came ? 1 : -1));
        return Roster(info: _classOf(slot), items: rows);
      });

  @override
  Future<List<MarkResult>> markClass(int slotId, List<int> profileIds, {required String requestId}) => _run(() {
        _need(Perm.checkin);
        final slot = DemoStore.slots.firstWhere((s) => s.id == slotId);
        return [
          for (final pid in profileIds.toSet())
            () {
              final r = _checkin(pid, slot.section, 'manual');
              return MarkResult(profileId: pid, ok: r.ok, code: r.code, message: r.message);
            }(),
        ];
      });
}
