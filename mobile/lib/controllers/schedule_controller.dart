import '../core/format.dart';
import '../data/repositories.dart';
import '../models/models.dart';
import 'base.dart';

/// Расписание на неделю с фильтрами и записью.
class ScheduleController extends ProfileScoped {
  final GymRepository repo;
  ScheduleController(super.session, this.repo) {
    weekStart = _mondayOf(almatyToday());
    selected = almatyToday();
  }

  late DateTime weekStart;
  late DateTime selected;
  int? sectionId;
  int? trainerId;
  List<ScheduleItem> items = [];
  List<Section> sections = [];
  List<Trainer> trainers = [];
  List<Booking> myBookings = [];

  // арифметика по полям даты, а не Duration: переход на летнее время не сдвигает сутки
  static DateTime _mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

  List<DateTime> get days => [for (var i = 0; i < 7; i++) DateTime(weekStart.year, weekStart.month, weekStart.day + i)];

  List<ScheduleItem> get dayItems => items.where((i) => i.date == isoDate(selected)).toList();

  bool hasClasses(DateTime d) => items.any((i) => i.date == isoDate(d));

  /// Номер последнего запроса: ответ, обогнанный более новым (быстро сменили фильтр/неделю), отбрасываем.
  int _req = 0;

  /// Для какой недели и фильтров загружены [items]. Если ключ не совпадает с текущим — на экране не «нет занятий»,
  /// а загрузка (запрос в полёте) или ошибка с «Повторить» (s14: раньше сбой при смене недели выглядел как пустой день).
  String? _itemsKey;
  String get _key => '${isoDate(weekStart)}|$sectionId|$trainerId';
  bool get itemsValid => _itemsKey == _key;

  @override
  Future<void> reload({bool silent = false}) async {
    final my = ++_req;
    await guard(() async {
      if (sections.isEmpty) sections = await repo.sections();
      if (trainers.isEmpty) trainers = await repo.trainers();
      final fresh = await repo.schedule(
        from: isoDate(weekStart),
        to: isoDate(DateTime(weekStart.year, weekStart.month, weekStart.day + 6)),
        sectionId: sectionId,
        trainerId: trainerId,
        profileId: profileId,
      );
      final bookings = await repo.bookings(profileId);
      if (my != _req) return;
      items = fresh;
      myBookings = bookings;
      _itemsKey = _key;
      markLoaded();
    }, silent: silent && items.isNotEmpty);
  }

  void selectDay(DateTime d) {
    selected = d;
    notifyListeners();
  }

  Future<void> shiftWeek(int delta) async {
    weekStart = DateTime(weekStart.year, weekStart.month, weekStart.day + 7 * delta);
    selected = delta == 0 ? almatyToday() : weekStart;
    error = null; // ошибка прошлой недели не относится к новой
    notifyListeners();
    await reload(silent: true);
  }

  Future<void> setFilters({int? section, int? trainer, bool clear = false}) async {
    sectionId = clear ? null : section ?? sectionId;
    trainerId = clear ? null : trainer ?? trainerId;
    error = null;
    notifyListeners();
    await reload(silent: true);
  }

  Future<void> setSection(int? id) async {
    sectionId = id;
    error = null;
    notifyListeners();
    await reload(silent: true);
  }

  Future<void> setTrainer(int? id) async {
    trainerId = id;
    error = null;
    notifyListeners();
    await reload(silent: true);
  }

  /// Запись; сервер сам решает, `booked` или `waitlist`.
  /// Занятия, по которым запрос записи/отмены уже в полёте (защита от двойного нажатия).
  final Set<String> _busy = {};
  bool isBusy(ScheduleItem i) => _busy.contains('${i.slotId}|${i.date}');

  Future<Booking> book(ScheduleItem item) async {
    final key = '${item.slotId}|${item.date}';
    if (!_busy.add(key)) throw StateError('busy');
    notifyListeners();
    try {
      final b = await repo.book(item.slotId, item.date, profileId);
      _replace(item, item.withBooking(BookingRef(b.id, b.status), bookedDelta: b.status == 'booked' ? 1 : 0));
      try {
        myBookings = await repo.bookings(profileId);
      } catch (_) {} // запись уже создана — сбой обновления списка не делает её неудачной
      return b;
    } finally {
      _busy.remove(key);
      notifyListeners();
    }
  }

  Future<void> cancel(ScheduleItem item) async {
    final key = '${item.slotId}|${item.date}';
    // карточку берём заново: переданная при нажатии могла устареть после перезагрузки
    final cur = items.where((i) => i.slotId == item.slotId && i.date == item.date).firstOrNull ?? item;
    final ref = cur.myBooking;
    if (ref == null || !_busy.add(key)) return;
    notifyListeners();
    try {
      await repo.cancelBooking(ref.id);
      _replace(cur, cur.withBooking(null, bookedDelta: ref.status == 'booked' ? -1 : 0));
      myBookings = myBookings.where((b) => b.id != ref.id).toList();
    } finally {
      _busy.remove(key);
      notifyListeners();
    }
  }

  void _replace(ScheduleItem old, ScheduleItem fresh) {
    items = [for (final i in items) (i.slotId == old.slotId && i.date == old.date) ? fresh : i];
  }

  @override
  void onLoggedOut() {
    items = [];
    myBookings = [];
    _itemsKey = null;
    notifyListeners();
  }
}
