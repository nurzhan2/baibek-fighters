import 'package:baibek_fighters/controllers/home_controller.dart';
import 'package:baibek_fighters/controllers/session_controller.dart';
import 'package:baibek_fighters/data/demo_repositories.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(SessionController, DemoGymRepository, HomeController)> setup() async {
  SharedPreferences.setMockInitialValues({});
  final store = DemoStore(latency: Duration.zero);
  final repo = DemoGymRepository(store);
  final session = SessionController(DemoAuthRepository(store), repo);
  await session.boot();
  expect(session.status, SessionStatus.loggedOut);
  await session.verify('+77011000001', '0000');
  return (session, repo, HomeController(session, repo));
}

void main() {
  test('вход по коду 0000 открывает приложение, неверный код — ошибка', () async {
    SharedPreferences.setMockInitialValues({});
    final store = DemoStore(latency: Duration.zero);
    final session = SessionController(DemoAuthRepository(store), DemoGymRepository(store));
    await session.boot();
    await expectLater(session.verify('+77011000001', '1234'), throwsA(isA<Object>()));
    expect(session.isReady, isFalse);
    await session.verify('+77011000001', '0000');
    expect(session.isReady, isTrue);
    expect(session.profiles.length, 2);
  });

  test('главная: абонемент 7/12, стрик 9, неделя из 7 дней, ближайшая тренировка', () async {
    final (_, _, home) = await setup();
    await home.reload();
    final d = home.data!;
    expect(d.membership, isNotNull);
    expect(d.membership!.visitsUsed, 7);
    expect(d.membership!.visitsTotal, 12);
    expect(d.membership!.progress, closeTo(7 / 12, 1e-9));
    expect(d.streak.current, 9);
    expect(d.week.length, 7);
    expect(d.nextClass, isNotNull);
    expect(d.news, isNotEmpty);
    expect(d.level.code, 'yellow');
    expect(d.totalVisits, 29);
    expect(home.error, isNull);
    home.dispose();
  });

  test('имитация скана: кольцо +1 посещение, стрик +1, неделя отмечена, пояс «оранжевый»', () async {
    final (session, repo, home) = await setup();
    await home.reload();
    await repo.simulateScan(session.profileId);
    await home.reload(silent: true);
    final d = home.data!;
    expect(d.membership!.visitsUsed, 8);
    expect(d.membership!.visitsLeft, 4);
    expect(d.streak.current, 10);
    expect(d.week.any((w) => w.today && w.trained), isTrue);
    expect(d.level.code, 'orange');
    // повторная отметка в тот же день запрещена
    await expectLater(repo.simulateScan(session.profileId), throwsA(isA<Object>()));
    home.dispose();
  });

  test('после отметки главная просит оценить тренировку, оценка снимает запрос', () async {
    final (session, repo, home) = await setup();
    await repo.simulateScan(session.profileId);
    await home.reload();
    expect(home.pendingRating, isNotNull);
    await home.rate(5, 'огонь');
    expect(home.pendingRating, isNull);
    home.dispose();
  });

  test('переключение на детский профиль перезагружает главную', () async {
    final (session, _, home) = await setup();
    await home.reload();
    expect(home.data!.profile.isChild, isFalse);
    final child = session.profiles.firstWhere((p) => p.isChild);
    session.selectProfile(child.id);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(home.data!.profile.id, child.id);
    expect(home.data!.membership!.visitsTotal, 12);
    expect(home.data!.streak.current, 3);
    home.dispose();
  });

  test('выход очищает данные главной', () async {
    final (session, _, home) = await setup();
    await home.reload();
    await session.logout();
    expect(home.data, isNull);
    home.dispose();
  });
}
