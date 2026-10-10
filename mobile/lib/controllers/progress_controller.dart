import '../data/local_photos.dart';
import '../data/repositories.dart';
import '../models/models.dart';
import 'base.dart';

/// Журнал веса и замеров, цель к турниру, фото «до/после» (только на устройстве).
class ProgressController extends ProfileScoped {
  final GymRepository repo;
  final LocalPhotoStore photoStore;
  ProgressController(super.session, this.repo, {LocalPhotoStore? photos}) : photoStore = photos ?? LocalPhotoStore();

  WeightData weight = const WeightData();
  List<ProgressPhoto> photos = [];
  String? warning;
  bool _saving = false;

  @override
  Future<void> reload({bool silent = false}) async {
    await guard(() async {
      weight = await repo.weight(profileId);
      photos = await photoStore.load(profileId);
      markLoaded();
    }, silent: silent && weight.items.isNotEmpty);
  }

  double? get currentWeight => weight.items.isNotEmpty ? weight.items.last.weightKg : session.profile.weightKg;
  double? get startWeight => weight.items.isNotEmpty ? weight.items.first.weightKg : null;
  double? get change => (currentWeight != null && startWeight != null) ? currentWeight! - startWeight! : null;

  /// Замеры из последней записи, где они есть.
  Map<String, double> get latestMeasurements {
    for (final e in weight.items.reversed) {
      if (e.measurements.isNotEmpty) return e.measurements;
    }
    return const {};
  }

  Future<void> addWeight(double kg, {Map<String, double>? measurements, String? note, String? date}) async {
    if (_saving) return;
    _saving = true;
    try {
      await repo.addWeight(profileId, weightKg: kg, measurements: measurements, note: note, date: date);
      // запись уже сохранена: сбой обновления не должен выглядеть как неудача (иначе повтор даст дубль)
      try {
        weight = await repo.weight(profileId);
        await session.refreshMe();
      } catch (_) {}
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<void> deleteWeight(WeightEntry e) async {
    await repo.deleteWeight(e.id);
    weight = await repo.weight(profileId);
    notifyListeners();
  }

  Future<void> setTarget({double? kg, String? date, String? weightClass}) async {
    final r = await repo.setTarget(profileId, targetWeightKg: kg, targetDate: date, weightClass: weightClass);
    warning = r.warning;
    weight = WeightData(items: weight.items, targetWeightKg: r.targetWeightKg, targetDate: r.targetDate, weightClass: r.weightClass);
    notifyListeners();
  }

  Future<void> addPhoto(ProgressPhoto p) async {
    photos = await photoStore.add(profileId, p);
    notifyListeners();
  }

  Future<void> removePhoto(ProgressPhoto p) async {
    photos = await photoStore.remove(profileId, p.id);
    notifyListeners();
  }

  @override
  void onLoggedOut() {
    weight = const WeightData();
    photos = [];
    notifyListeners();
  }
}
