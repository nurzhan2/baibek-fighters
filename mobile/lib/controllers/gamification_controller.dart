import '../core/format.dart';
import '../data/repositories.dart';
import '../models/models.dart';
import 'base.dart';

/// Ачивки, пояс и лидерборд.
class GamificationController extends ProfileScoped {
  final GymRepository repo;
  GamificationController(super.session, this.repo);

  List<Achievement> achievements = [];
  Level? level;
  Streak? streak;
  Leaderboard? leaderboard;
  List<Section> sections = [];
  int? boardSection;
  DateTime month = DateTime(almatyToday().year, almatyToday().month);

  int get earnedCount => achievements.where((a) => a.earned).length;

  @override
  Future<void> reload({bool silent = false}) async {
    month = DateTime(almatyToday().year, almatyToday().month); // приложение могло пережить смену месяца
    await guard(() async {
      final res = await Future.wait([repo.achievements(profileId), repo.level(profileId), repo.home(profileId)]);
      achievements = res[0] as List<Achievement>;
      level = res[1] as Level;
      streak = (res[2] as HomeData).streak;
      if (sections.isEmpty) sections = await repo.sections();
      await _loadBoard();
      markLoaded();
    }, silent: silent && achievements.isNotEmpty);
  }

  Future<void> _loadBoard() async {
    leaderboard = await repo.leaderboard(
      sectionId: boardSection,
      month: '${month.year}-${month.month.toString().padLeft(2, '0')}',
      profileId: profileId,
    );
  }

  Future<void> setBoardSection(int? id) async {
    boardSection = id;
    await guard(_loadBoard, silent: true);
  }

  Future<void> setHidden(bool hidden) async {
    await session.setHideFromLeaderboard(hidden);
    await guard(_loadBoard, silent: true);
  }

  @override
  void onLoggedOut() {
    achievements = [];
    leaderboard = null;
    level = null;
    streak = null;
    boardSection = null;
    notifyListeners();
  }
}
