import '../data/repositories.dart';
import '../models/models.dart';
import 'base.dart';

/// Тарифы, покупка, мои абонементы, заморозка, история оплат и посещений.
class MembershipController extends ProfileScoped {
  final GymRepository repo;
  MembershipController(super.session, this.repo);

  List<Plan> plans = [];
  List<Section> sections = [];
  List<Membership> memberships = [];
  List<Payment> payments = [];
  List<Attendance> attendances = [];
  int attendancesTotal = 0;
  int? sectionFilter;

  List<Plan> get visiblePlans => plans.where((p) => sectionFilter == null || p.sectionIds.contains(sectionFilter)).toList();

  @override
  Future<void> reload({bool silent = false}) async {
    await guard(() async {
      final res = await Future.wait([repo.plans(), repo.sections(), repo.memberships(profileId), repo.payments(profileId)]);
      plans = res[0] as List<Plan>;
      sections = res[1] as List<Section>;
      memberships = res[2] as List<Membership>;
      payments = res[3] as List<Payment>;
      markLoaded();
    }, silent: silent && plans.isNotEmpty);
  }

  Future<void> loadHistory() async {
    await guard(() async {
      final page = await repo.attendances(profileId, limit: 100);
      attendances = page.items;
      attendancesTotal = page.total;
      payments = await repo.payments(profileId);
    });
  }

  void setSectionFilter(int? id) {
    sectionFilter = id;
    notifyListeners();
  }

  /// Покупка/продление. В демо — имитация оплаты, на бою — `mock`-провайдер сервера.
  bool _buying = false;
  bool get buying => _buying;

  Future<PaymentResult> buy(Plan plan, {int? forProfile}) async {
    // двойное нажатие «Оплатить» не должно списать деньги дважды
    if (_buying) throw StateError('buy_in_progress');
    _buying = true;
    notifyListeners();
    try {
      final res = await repo.pay(plan.id, forProfile ?? profileId);
      // оплата уже прошла: сбой обновления списков не должен выглядеть как неудачная оплата
      try {
        await reload(silent: true);
        await session.refreshMe();
      } catch (_) {}
      return res;
    } finally {
      _buying = false;
      notifyListeners();
    }
  }

  Future<Membership> details(int id) => repo.membership(id);

  Future<Freeze> requestFreeze(Membership m, {required int days, String? startDate, String? reason}) async {
    final f = await repo.requestFreeze(m.id, days: days, startDate: startDate, reason: reason);
    await reload(silent: true);
    return f;
  }

  Future<void> cancelFreeze(Freeze f) async {
    await repo.cancelFreeze(f.id);
    await reload(silent: true);
  }

  Future<void> rate(Attendance a, int stars, String comment) async {
    await repo.rate(a.id, stars, comment);
    attendances = [for (final e in attendances) e.id == a.id ? e.withRating(stars) : e];
    notifyListeners();
  }

  Section? sectionById(int id) {
    for (final s in sections) {
      if (s.id == id) return s;
    }
    return null;
  }

  @override
  void onLoggedOut() {
    memberships = [];
    payments = [];
    attendances = [];
    notifyListeners();
  }
}
