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

  static DateTime _mondayOf(DateTime d) => d.subtract(Duration(days: d.weekday - 1));

  List<DateTime> get days => [for (var i = 0; i < 7; i++) weekStart.add(Duration(days: i))];

  List<ScheduleItem> get dayItems => items.where((i) => i.date == isoDate(selected)).toList();

  bool hasClasses(DateTime d) => items.any((i) => i.date == isoDate(d));

  @override
  Future<void> reload({bool silent = false}) async {
    await guard(() async {
      if (sections.isEmpty) sections = await repo.sections();
      if (trainers.isEmpty) trainers = await repo.trainers();
      items = await repo.schedule(
        from: isoDate(weekStart),
        to: isoDate(weekStart.add(const Duration(days: 6))),
        sectionId: sectionId,
        trainerId: trainerId,
        profileId: profileId,
      );
      myBookings = await repo.bookings(profileId);
      markLoaded();
    }, silent: silent && items.isNotEmpty);
  }

  void selectDay(DateTime d) {
    selected = d;
    notifyListeners();
  }

  Future<void> shiftWeek(int delta) async {
    weekStart = weekStart.add(Duration(days: 7 * delta));
    selected = delta == 0 ? almatyToday() : weekStart;
    await reload(silent: true);
  }

  Future<void> setFilters({int? section, int? trainer, bool clear = false}) async {
    sectionId = clear ? null : section ?? sectionId;
    trainerId = clear ? null : trainer ?? trainerId;
    await reload(silent: true);
  }

  Future<void> setSection(int? id) async {
    sectionId = id;
    await reload(silent: true);
  }

  Future<void> setTrainer(int? id) async {
    trainerId = id;
    await reload(silent: true);
  }

  /// Запись; сервер сам решает, `booked` или `waitlist`.
  Future<Booking> book(ScheduleItem item) async {
    final b = await repo.book(item.slotId, item.date, profileId);
    _replace(item, item.withBooking(BookingRef(b.id, b.status), bookedDelta: b.status == 'booked' ? 1 : 0));
    myBookings = await repo.bookings(profileId);
    notifyListeners();
    return b;
  }

  Future<void> cancel(ScheduleItem item) async {
    final id = item.myBooking?.id;
    if (id == null) return;
    await repo.cancelBooking(id);
    _replace(item, item.withBooking(null, bookedDelta: item.myBooking!.status == 'booked' ? -1 : 0));
    myBookings = myBookings.where((b) => b.id != id).toList();
    notifyListeners();
  }

  void _replace(ScheduleItem old, ScheduleItem fresh) {
    items = [for (final i in items) (i.slotId == old.slotId && i.date == old.date) ? fresh : i];
  }

  @override
  void onLoggedOut() {
    items = [];
    myBookings = [];
    notifyListeners();
  }
}
