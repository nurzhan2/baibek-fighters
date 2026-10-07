import '../data/repositories.dart';
import '../models/models.dart';
import 'base.dart';

/// Главная: абонемент, стрик, неделя, ближайшая тренировка, новости.
class HomeController extends ProfileScoped {
  final GymRepository repo;
  HomeController(super.session, this.repo);

  HomeData? data;

  /// Свежая отметка без оценки — предлагаем поставить звёзды (ТЗ 4.9).
  Attendance? pendingRating;
  final _dismissed = <int>{};

  @override
  Future<void> reload({bool silent = false}) async {
    final ok = await guard(() async {
      data = await repo.home(profileId);
      markLoaded();
    }, silent: silent && data != null);
    if (ok) await _checkRating();
  }

  Future<void> _checkRating() async {
    try {
      final page = await repo.attendances(profileId, limit: 1);
      final a = page.items.firstOrNull;
      if (a != null && a.rating == null && a.date == todayIso() && !_dismissed.contains(a.id)) {
        pendingRating = a;
      } else {
        pendingRating = null;
      }
      notifyListeners();
    } catch (_) {
      // оценка — не критична
    }
  }

  void dismissRating() {
    final a = pendingRating;
    if (a != null) _dismissed.add(a.id);
    pendingRating = null;
    notifyListeners();
  }

  Future<void> rate(int stars, String comment) async {
    final a = pendingRating;
    if (a == null) return;
    await repo.rate(a.id, stars, comment);
    _dismissed.add(a.id);
    pendingRating = null;
    notifyListeners();
  }

  @override
  void onLoggedOut() {
    data = null;
    pendingRating = null;
    notifyListeners();
  }

  /// Часть «до тренировки» для карточки: «2 ч 15 мин» собирается в UI по этим числам.
  ({int hours, int minutes})? get untilNext {
    final m = data?.nextClass?.minutesUntil;
    if (m == null) return null;
    return (hours: m ~/ 60, minutes: m % 60);
  }
}
