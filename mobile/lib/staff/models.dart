import '../models/models.dart';

// Модели приложения Baibek Staff (s10) — по ответам /api/v1/staff/* (docs/API.md §11).
// Абонемент и стрик — общие с клиентским приложением (Membership, Streak).

int _i(dynamic v, [int d = 0]) => (v as num?)?.toInt() ?? d;
String _s(dynamic v, [String d = '']) => v == null ? d : v.toString();
List<Map<String, dynamic>> _list(dynamic v) => ((v as List?) ?? const []).cast<Map<String, dynamic>>();
Map<String, dynamic>? _map(dynamic v) => v is Map<String, dynamic> ? v : null;

/// Права роли — приходят с сервера (он же их и проверяет; приложение только прячет недоступное).
abstract class Perm {
  static const scan = 'scan';
  static const checkin = 'checkin';
  static const sell = 'sell';
  static const money = 'money';
  static const clientsCreate = 'clients_create';
  static const classesAll = 'classes_all';
}

class StaffUser {
  final int id;
  final String name;
  final String login;
  final String? phone;
  final String role; // owner / admin / trainer
  final String roleTitle;
  final Set<String> permissions;

  const StaffUser({required this.id, required this.name, this.login = '', this.phone, required this.role, this.roleTitle = '', this.permissions = const {}});

  factory StaffUser.fromJson(Map<String, dynamic> j) => StaffUser(
        id: _i(j['id']),
        name: _s(j['name']),
        login: _s(j['login']),
        phone: j['phone'] as String?,
        role: _s(j['role'], 'trainer'),
        roleTitle: _s(j['role_title']),
        permissions: ((j['permissions'] as List?) ?? const []).map((e) => e.toString()).toSet(),
      );

  bool can(String perm) => permissions.contains(perm);
  bool get isTrainer => role == 'trainer';
  String get firstName => name.trim().split(RegExp(r'\s+')).first;
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return (parts.first[0] + (parts.length > 1 ? parts[1][0] : '')).toUpperCase();
}

/// Клиент (профиль): взрослый или ребёнок; телефон — аккаунта (у ребёнка — родителя).
class StaffClient {
  final int id;
  final String name;
  final String? avatarUrl;
  final bool isChild;
  final String? phone;
  final String? birthDate;
  final Membership? membership;

  const StaffClient({required this.id, required this.name, this.avatarUrl, this.isChild = false, this.phone, this.birthDate, this.membership});

  factory StaffClient.fromJson(Map<String, dynamic> j) => StaffClient(
        id: _i(j['id']),
        name: _s(j['name']),
        avatarUrl: j['avatar_url'] as String?,
        isChild: j['is_child'] == true,
        phone: j['phone'] as String?,
        birthDate: j['birth_date'] as String?,
        membership: _map(j['membership']) == null ? null : Membership.fromJson(_map(j['membership'])!),
      );

  String get initials => initialsOf(name);
}

class SectionBrief {
  final int id;
  final String name;
  final String color;
  final bool current;
  const SectionBrief({required this.id, required this.name, this.color = '', this.current = false});

  factory SectionBrief.fromJson(Map<String, dynamic> j) =>
      SectionBrief(id: _i(j['id'] ?? j['section_id']), name: _s(j['name']), color: _s(j['color']), current: j['current'] == true);
}

/// Результат скана / ручной отметки — то, что показывает полноэкранный зелёный или красный экран.
class ScanResult {
  final bool ok;
  final String code;
  final String message;
  final StaffClient? profile;
  final SectionBrief? section;
  final Membership? membership;
  final Streak? streak;
  final int? totalVisits;
  final List<String> newAchievements;
  final List<SectionBrief> options;
  final bool replayed;

  const ScanResult({
    required this.ok,
    required this.code,
    this.message = '',
    this.profile,
    this.section,
    this.membership,
    this.streak,
    this.totalVisits,
    this.newAchievements = const [],
    this.options = const [],
    this.replayed = false,
  });

  factory ScanResult.fromJson(Map<String, dynamic> j) => ScanResult(
        ok: j['ok'] == true,
        code: _s(j['code'], 'error'),
        message: _s(j['message']),
        profile: _map(j['profile']) == null ? null : StaffClient.fromJson(_map(j['profile'])!),
        section: _map(j['section']) == null ? null : SectionBrief.fromJson(_map(j['section'])!),
        membership: _map(j['membership']) == null ? null : Membership.fromJson(_map(j['membership'])!),
        streak: _map(j['streak']) == null ? null : Streak.fromJson(_map(j['streak'])!),
        totalVisits: (j['total_visits'] as num?)?.toInt(),
        newAchievements: _list(j['new_achievements']).map((a) => _s(a['title'])).toList(),
        options: _list(j['options']).map(SectionBrief.fromJson).toList(),
        replayed: j['replayed'] == true,
      );

  bool get needsSection => code == 'choose_section';
}

class StaffAttendance {
  final int id;
  final String date;
  final String time;
  final SectionBrief section;
  final String method;
  final String? by;
  const StaffAttendance({required this.id, required this.date, required this.time, required this.section, this.method = 'qr', this.by});

  factory StaffAttendance.fromJson(Map<String, dynamic> j) => StaffAttendance(
        id: _i(j['id']),
        date: _s(j['date']),
        time: _s(j['time']),
        section: SectionBrief.fromJson(_map(j['section']) ?? const {}),
        method: _s(j['method'], 'qr'),
        by: j['by'] as String?,
      );
}

class StaffNote {
  final int id;
  final String text;
  final String? by;
  final DateTime? createdAt;
  const StaffNote({required this.id, required this.text, this.by, this.createdAt});

  factory StaffNote.fromJson(Map<String, dynamic> j) =>
      StaffNote(id: _i(j['id']), text: _s(j['text']), by: j['by'] as String?, createdAt: DateTime.tryParse(_s(j['created_at'])));
}

class StaffPayment {
  final int id;
  final int amount;
  final String method;
  final String status;
  final String? plan;
  final String comment;
  final String? by;
  final DateTime? createdAt;
  const StaffPayment({required this.id, required this.amount, required this.method, this.status = 'paid', this.plan, this.comment = '', this.by, this.createdAt});

  factory StaffPayment.fromJson(Map<String, dynamic> j) => StaffPayment(
        id: _i(j['id']),
        amount: _i(j['amount']),
        method: _s(j['method']),
        status: _s(j['status'], 'paid'),
        plan: j['plan'] as String?,
        comment: _s(j['comment']),
        by: j['by'] as String?,
        createdAt: DateTime.tryParse(_s(j['created_at'])),
      );
}

class ClientCard {
  final StaffClient profile;
  final StaffClient? parent;
  final List<StaffClient> children;
  final List<Membership> memberships;
  final Streak streak;
  final int totalVisits;
  final int achievements;
  final List<StaffAttendance> attendances;
  final List<StaffNote> notes;

  /// null — сотруднику деньги не показываются (тренер)
  final List<StaffPayment>? payments;

  const ClientCard({
    required this.profile,
    this.parent,
    this.children = const [],
    this.memberships = const [],
    this.streak = const Streak(),
    this.totalVisits = 0,
    this.achievements = 0,
    this.attendances = const [],
    this.notes = const [],
    this.payments,
  });

  factory ClientCard.fromJson(Map<String, dynamic> j) => ClientCard(
        profile: StaffClient.fromJson(j['profile'] as Map<String, dynamic>),
        parent: _map(j['parent']) == null ? null : StaffClient.fromJson(_map(j['parent'])!),
        children: _list(j['children']).map(StaffClient.fromJson).toList(),
        memberships: _list(j['memberships']).map(Membership.fromJson).toList(),
        streak: Streak.fromJson(_map(j['streak']) ?? const {}),
        totalVisits: _i(j['total_visits']),
        achievements: _i(j['achievements']),
        attendances: _list(j['attendances']).map(StaffAttendance.fromJson).toList(),
        notes: _list(j['notes']).map(StaffNote.fromJson).toList(),
        payments: j['payments'] == null ? null : _list(j['payments']).map(StaffPayment.fromJson).toList(),
      );

  /// Действующий абонемент с ближайшим окончанием.
  Membership? get activeMembership {
    final live = memberships.where((m) => m.isActive).toList()..sort((a, b) => (a.endsOn ?? '9999').compareTo(b.endsOn ?? '9999'));
    return live.isEmpty ? null : live.first;
  }
}

class SalePlan {
  final int id;
  final String name;
  final int price;
  final int? visits;
  final int durationDays;
  final List<String> sections;
  final int? oldPrice;
  final String promoLabel;
  final String audience;

  const SalePlan({required this.id, required this.name, required this.price, this.visits, this.durationDays = 30, this.sections = const [], this.oldPrice, this.promoLabel = '', this.audience = 'all'});

  factory SalePlan.fromJson(Map<String, dynamic> j) => SalePlan(
        id: _i(j['id']),
        name: _s(j['name']),
        price: _i(j['price']),
        visits: (j['visits'] as num?)?.toInt(),
        durationDays: _i(j['duration_days'], 30),
        sections: ((j['sections'] as List?) ?? const []).map((e) => e.toString()).toList(),
        oldPrice: (j['old_price'] as num?)?.toInt(),
        promoLabel: _s(j['promo_label']),
        audience: _s(j['audience'], 'all'),
      );
}

/// Способы оплаты на ресепшене — коды сервера.
abstract class SaleMethod {
  static const cash = 'cash';
  static const kaspiTransfer = 'kaspi_transfer';
  static const kaspiQr = 'kaspi_qr';
  static const all = [cash, kaspiTransfer, kaspiQr];
}

class Receipt {
  final int paymentId;
  final String number;
  final DateTime? createdAt;
  final StaffClient client;
  final String? plan;
  final int amount;
  final String method;
  final String comment;
  final String? staff;
  final Membership? membership;
  final bool replayed;
  /// s18: скидка в тенге и была ли она по промокоду
  final int discount;
  final bool promo;

  const Receipt({required this.paymentId, required this.number, this.createdAt, required this.client, this.plan, required this.amount, required this.method, this.comment = '', this.staff, this.membership, this.replayed = false, this.discount = 0, this.promo = false});

  factory Receipt.fromJson(Map<String, dynamic> j) => Receipt(
        paymentId: _i(j['payment_id']),
        number: _s(j['number']),
        createdAt: DateTime.tryParse(_s(j['created_at'])),
        client: StaffClient.fromJson(j['client'] as Map<String, dynamic>),
        plan: j['plan'] as String?,
        amount: _i(j['amount']),
        method: _s(j['method']),
        comment: _s(j['comment']),
        staff: j['staff'] as String?,
        membership: _map(j['membership']) == null ? null : Membership.fromJson(_map(j['membership'])!),
        replayed: j['replayed'] == true,
        discount: _i(j['discount']),
        promo: j['promo'] == true,
      );
}

class TodayCheckin {
  final int id;
  final String time;
  final StaffClient profile;
  final SectionBrief section;
  final String method;
  final String? by;
  const TodayCheckin({required this.id, required this.time, required this.profile, required this.section, this.method = 'qr', this.by});

  factory TodayCheckin.fromJson(Map<String, dynamic> j) => TodayCheckin(
        id: _i(j['id']),
        time: _s(j['time']),
        profile: StaffClient.fromJson(j['profile'] as Map<String, dynamic>),
        section: SectionBrief.fromJson(_map(j['section']) ?? const {}),
        method: _s(j['method'], 'qr'),
        by: j['by'] as String?,
      );
}

class CashSummary {
  final int total;
  final int count;
  final Map<String, int> byMethod; // cash / kaspi_transfer / kaspi_qr / online
  const CashSummary({this.total = 0, this.count = 0, this.byMethod = const {}});

  factory CashSummary.fromJson(Map<String, dynamic> j) => CashSummary(
        total: _i(j['total']),
        count: _i(j['count']),
        byMethod: ((_map(j['by_method']) ?? const {})).map((k, v) => MapEntry(k, _i(v))),
      );
}

class SaleRow {
  final int id;
  final String time;
  final int amount;
  final String method;
  final String? plan;
  final String? client;
  final String? by;
  const SaleRow({required this.id, required this.time, required this.amount, required this.method, this.plan, this.client, this.by});

  factory SaleRow.fromJson(Map<String, dynamic> j) => SaleRow(
        id: _i(j['id']),
        time: _s(j['time']),
        amount: _i(j['amount']),
        method: _s(j['method']),
        plan: j['plan'] as String?,
        client: j['client'] as String?,
        by: j['by'] as String?,
      );
}

class TodayData {
  final String date;
  final List<TodayCheckin> checkins;

  /// null — сотруднику касса не показывается
  final CashSummary? cash;
  final List<SaleRow>? sales;
  const TodayData({required this.date, this.checkins = const [], this.cash, this.sales});

  factory TodayData.fromJson(Map<String, dynamic> j) => TodayData(
        date: _s(j['date']),
        checkins: _list(j['checkins']).map(TodayCheckin.fromJson).toList(),
        cash: _map(j['cash']) == null ? null : CashSummary.fromJson(_map(j['cash'])!),
        sales: j['sales'] == null ? null : _list(j['sales']).map(SaleRow.fromJson).toList(),
      );
}

class StaffClass {
  final int slotId;
  final String date;
  final String start;
  final String end;
  final SectionBrief section;
  final bool isKids;
  final String? trainer;
  final String room;
  final bool cancelled;
  final String state; // live / upcoming / past / cancelled

  const StaffClass({required this.slotId, required this.date, required this.start, required this.end, required this.section, this.isKids = false, this.trainer, this.room = '', this.cancelled = false, this.state = 'upcoming'});

  factory StaffClass.fromJson(Map<String, dynamic> j) {
    final sec = _map(j['section']) ?? const {};
    return StaffClass(
      slotId: _i(j['slot_id']),
      date: _s(j['date']),
      start: _s(j['start_time']),
      end: _s(j['end_time']),
      section: SectionBrief.fromJson(sec),
      isKids: sec['is_kids'] == true,
      trainer: j['trainer'] as String?,
      room: _s(j['room']),
      cancelled: j['cancelled'] == true,
      state: _s(j['state'], 'upcoming'),
    );
  }

  bool get live => state == 'live';
}

class ClassesDay {
  final String date;
  final List<StaffClass> items;
  final int? focusSlotId;
  const ClassesDay({required this.date, this.items = const [], this.focusSlotId});

  factory ClassesDay.fromJson(Map<String, dynamic> j) => ClassesDay(
        date: _s(j['date']),
        items: _list(j['items']).map(StaffClass.fromJson).toList(),
        focusSlotId: (j['focus_slot_id'] as num?)?.toInt(),
      );
}

class RosterRow {
  final StaffClient profile;
  final bool booked;
  final bool waitlist;
  final bool came;
  final String? checkedAt;
  final String? membershipName;
  final String? membershipStatus;
  final int? visitsLeft;
  final String? endsOn;

  const RosterRow({required this.profile, this.booked = false, this.waitlist = false, this.came = false, this.checkedAt, this.membershipName, this.membershipStatus, this.visitsLeft, this.endsOn});

  factory RosterRow.fromJson(Map<String, dynamic> j) {
    final m = _map(j['membership']);
    return RosterRow(
      profile: StaffClient.fromJson(j['profile'] as Map<String, dynamic>),
      booked: j['booked'] == true,
      waitlist: j['waitlist'] == true,
      came: j['came'] == true,
      checkedAt: j['checked_at'] as String?,
      membershipName: m?['name'] as String?,
      membershipStatus: m?['status'] as String?,
      visitsLeft: (m?['visits_left'] as num?)?.toInt(),
      endsOn: m?['ends_on'] as String?,
    );
  }

  bool get canCome => membershipStatus == 'active';
}

class Roster {
  final StaffClass info;
  final List<RosterRow> items;
  const Roster({required this.info, this.items = const []});

  factory Roster.fromJson(Map<String, dynamic> j) => Roster(info: StaffClass.fromJson(j), items: _list(j['items']).map(RosterRow.fromJson).toList());

  int get came => items.where((r) => r.came).length;
}

class MarkResult {
  final int profileId;
  final bool ok;
  final String code;
  final String message;
  const MarkResult({required this.profileId, required this.ok, required this.code, this.message = ''});

  factory MarkResult.fromJson(Map<String, dynamic> j) =>
      MarkResult(profileId: _i(j['profile_id']), ok: j['ok'] == true, code: _s(j['code']), message: _s(j['message']));
}
