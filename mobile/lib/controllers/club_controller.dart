import '../data/repositories.dart';
import '../models/client_features.dart';
import '../models/models.dart';
import 'base.dart';

/// Соревнования (s18): календарь турниров, «я участвую», доска результатов и медали выбранного профиля.
class CompetitionsController extends ProfileScoped {
  final GymRepository repo;
  CompetitionsController(super.session, this.repo);

  TournamentList list = const TournamentList();
  ResultsBoard board = const ResultsBoard();
  Medals medals = const Medals();
  bool loaded = false;

  @override
  Future<void> reload({bool silent = false}) async {
    await guard(() async {
      final res = await Future.wait([repo.tournaments(), repo.results(), repo.medals(profileId)]);
      list = res[0] as TournamentList;
      board = res[1] as ResultsBoard;
      medals = res[2] as Medals;
      loaded = true;
      markLoaded();
    }, silent: silent && loaded);
  }

  Tournament? byId(int id) => [...list.upcoming, ...list.past].where((t) => t.id == id).firstOrNull;

  Future<Tournament> details(int id) => repo.tournament(id);

  Future<void> apply(int tournamentId, int profileId, {String weightClass = ''}) async {
    await repo.applyTournament(tournamentId, profileId, weightClass: weightClass);
    await reload(silent: true);
  }

  Future<void> withdraw(int tournamentId, int profileId) async {
    await repo.withdrawTournament(tournamentId, profileId);
    await reload(silent: true);
  }

  @override
  void onLoggedOut() {
    list = const TournamentList();
    board = const ResultsBoard();
    medals = const Medals();
    loaded = false;
    notifyListeners();
  }
}

/// Семейный аккаунт (s18): все профили аккаунта одним запросом.
class FamilyController extends ProfileScoped {
  final GymRepository repo;
  FamilyController(super.session, this.repo);

  List<FamilyMember> members = [];
  bool loaded = false;

  @override
  Future<void> reload({bool silent = false}) async {
    await guard(() async {
      members = await repo.family();
      loaded = true;
      markLoaded();
    }, silent: silent && loaded);
  }

  @override
  void onLoggedOut() {
    members = [];
    loaded = false;
    notifyListeners();
  }
}

/// Подарочные абонементы (s18): мои подарки, проверка кода, активация.
class GiftsController extends ProfileScoped {
  final GymRepository repo;
  GiftsController(super.session, this.repo);

  GiftsData data = const GiftsData();
  bool loaded = false;

  @override
  Future<void> reload({bool silent = false}) async {
    await guard(() async {
      data = await repo.gifts();
      loaded = true;
      markLoaded();
    }, silent: silent && loaded);
  }

  Future<Gift> buy({required int planId, required String name, required String phone, String message = '', String? promoCode}) async {
    final g = await repo.buyGift(planId: planId, recipientName: name, recipientPhone: phone, message: message, promoCode: promoCode);
    data = GiftsData(sent: [g, ...data.sent.where((e) => e.code != g.code)], received: data.received);
    notifyListeners();
    return g;
  }

  Future<Gift> preview(String code) => repo.giftPreview(code);

  Future<Membership> redeem(String code, int profileId) async {
    final m = await repo.redeemGift(code, profileId);
    try {
      await reload(silent: true);
      await session.refreshMe();
    } catch (_) {} // абонемент уже создан — сбой обновления списка не ошибка активации
    return m;
  }

  @override
  void onLoggedOut() {
    data = const GiftsData();
    loaded = false;
    notifyListeners();
  }
}
