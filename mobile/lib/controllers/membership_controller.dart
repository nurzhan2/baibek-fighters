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

  /// История посещений уже загружалась (s14: платежи приходят и из reload, поэтому по ним судить нельзя —
  /// иначе «Нет посещений» мелькало до ответа сервера).
  bool _historyLoaded = false;
  int? _historyFor;

  /// История относится к конкретному профилю: после переключения семьи чужие посещения не показываем (s19).
  bool get historyLoaded => _historyLoaded && _historyFor == profileId;

  Future<void> loadHistory({bool silent = false}) async {
    final pid = profileId;
    if (_historyFor != pid) {
      attendances = [];
      attendancesTotal = 0;
      _historyLoaded = false;
    }
    await guard(() async {
      final page = await repo.attendances(pid, limit: 100);
      final pays = await repo.payments(pid);
      if (pid != profileId) return; // профиль сменили в полёте — ответ уже не наш
      attendances = page.items;
      attendancesTotal = page.total;
      payments = pays;
      _historyLoaded = true;
      _historyFor = pid;
    }, silent: silent && historyLoaded);
  }

  void setSectionFilter(int? id) {
    sectionFilter = id;
    notifyListeners();
  }

  /// Покупка/продление. В демо — имитация оплаты, на бою — `mock`-провайдер сервера.
  bool _buying = false;
  bool get buying => _buying;

  Future<PaymentResult> buy(Plan plan, {int? forProfile, String? promoCode}) async {
    // двойное нажатие «Оплатить» не должно списать деньги дважды
    if (_buying) throw StateError('buy_in_progress');
    _buying = true;
    notifyListeners();
    try {
      final res = await repo.pay(plan.id, forProfile ?? profileId, promoCode: promoCode);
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
    _historyLoaded = false;
    _historyFor = null;
    memberships = [];
    payments = [];
    attendances = [];
    notifyListeners();
  }
}
