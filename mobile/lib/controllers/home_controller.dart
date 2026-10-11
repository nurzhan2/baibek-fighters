import '../data/repositories.dart';
import '../models/client_features.dart';
import '../models/models.dart';
import 'base.dart';

/// Главная: абонемент, стрик, неделя, ближайшая тренировка, новости; s18 — праздничная карточка, оценка тренировки.
class HomeController extends ProfileScoped {
  final GymRepository repo;
  HomeController(super.session, this.repo);

  HomeData? data;

  @override
  Future<void> reload({bool silent = false}) async {
    await guard(() async {
      data = await repo.home(profileId);
      markLoaded();
    }, silent: silent && data != null);
  }

  /// «Как прошла тренировка?» (s18): сервер присылает карточку через ~1 ч после отметки и один раз за занятие.
  RatePrompt? get ratePrompt => data?.ratePrompt;

  void _clearPrompt() {
    final d = data;
    if (d != null) data = d.copyWith(clearRatePrompt: true);
    notifyListeners();
  }

  Future<void> rate(int stars, String comment) async {
    final p = ratePrompt;
    if (p == null) return;
    await repo.rate(p.attendanceId, stars, comment);
    _clearPrompt();
  }

  /// «Не сейчас»: карточка исчезает сразу, отказ запоминает сервер (на других устройствах тоже не спросим).
  Future<void> dismissRating() async {
    final p = ratePrompt;
    if (p == null) return;
    _clearPrompt();
    try {
      await repo.dismissRating(p.attendanceId);
    } catch (_) {
      // не критично: в худшем случае карточка вернётся при следующем обновлении
    }
  }

  @override
  void onLoggedOut() {
    data = null;
    notifyListeners();
  }

  /// Часть «до тренировки» для карточки: «2 ч 15 мин» собирается в UI по этим числам.
  ({int hours, int minutes})? get untilNext {
    final m = data?.nextClass?.minutesUntil;
    if (m == null) return null;
    return (hours: m ~/ 60, minutes: m % 60);
  }
}
