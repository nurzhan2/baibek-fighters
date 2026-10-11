import 'package:baibek_fighters/controllers/home_controller.dart';
import 'package:baibek_fighters/controllers/session_controller.dart';
import 'package:baibek_fighters/data/demo_repositories.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/demo_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(SessionController, DemoGymRepository, HomeController)> setup() async {
  SharedPreferences.setMockInitialValues({});
  final store = DemoStore(latency: Duration.zero);
  final repo = DemoGymRepository(store);
  final session = SessionController(DemoAuthRepository(store), repo);
  await session.boot();
  expect(session.status, SessionStatus.loggedOut);
  await session.verify('+77011000001', '0000');
  await onboardClient(repo, session: session);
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
    // новый клиент: профиль один, без выдуманных детей и имени
    expect(session.profiles.length, 1);
    expect(session.profile.name, isEmpty);
  });

  test('главная нового клиента: абонемента нет, стрик 0, неделя из 7 дней', () async {
    SharedPreferences.setMockInitialValues({});
    final store = DemoStore(latency: Duration.zero);
    final repo = DemoGymRepository(store);
    final session = SessionController(DemoAuthRepository(store), repo);
    await session.boot();
    await session.verify('+77011000001', '0000');
    await session.completeOnboarding({});
    final home = HomeController(session, repo);
    await home.reload();
    final d = home.data!;
    expect(d.membership, isNull);
    expect(d.streak.current, 0);
    expect(d.week.length, 7);
    expect(d.totalVisits, 0);
    expect(d.totalVisits, greaterThanOrEqualTo(0));
    expect(d.profile.name, isEmpty);
    expect(d.unreadNotifications, 0);
    home.dispose();
  });

  test('главная после покупки: абонемент 0/20, ближайшая тренировка', () async {
    final (_, _, home) = await setup();
    await home.reload();
    final d = home.data!;
    expect(d.membership, isNotNull);
    expect(d.membership!.visitsUsed, 0);
    expect(d.membership!.visitsTotal, 20);
    expect(d.nextClass, isNotNull);
    expect(d.news, isNotEmpty); // новости — демо-контент зала
    expect(home.error, isNull);
    home.dispose();
  });

  test('имитация скана: +1 посещение, стрик 1, неделя отмечена', () async {
    final (session, repo, home) = await setup();
    await home.reload();
    await repo.simulateScan(session.profileId);
    await home.reload(silent: true);
    final d = home.data!;
    expect(d.membership!.visitsUsed, 1);
    expect(d.membership!.visitsLeft, 19);
    expect(d.streak.current, 1);
    expect(d.totalVisits, 1);
    expect(d.week.any((w) => w.today && w.trained), isTrue);
    expect(d.totalVisits, greaterThanOrEqualTo(0));
    // повторная отметка в тот же день запрещена
    await expectLater(repo.simulateScan(session.profileId), throwsA(isA<Object>()));
    home.dispose();
  });

  test('оценка тренировки: карточка не сразу, а после задержки; оценка или «не сейчас» снимают её', () async {
    final (session, repo, home) = await setup();
    await repo.simulateScan(session.profileId);
    await home.reload();
    expect(home.ratePrompt, isNull); // сразу после отметки не спрашиваем
    repo.s.ratingDelay = Duration.zero;
    await home.reload();
    expect(home.ratePrompt, isNotNull);
    expect(home.ratePrompt!.trainerName, isNotNull);
    await home.rate(5, 'огонь');
    expect(home.ratePrompt, isNull);
    await home.reload();
    expect(home.ratePrompt, isNull); // один раз за занятие
    home.dispose();
  });

  test('«не сейчас» на карточке оценки больше её не показывает', () async {
    final (session, repo, home) = await setup();
    repo.s.ratingDelay = Duration.zero;
    await repo.simulateScan(session.profileId);
    await home.reload();
    expect(home.ratePrompt, isNotNull);
    await home.dismissRating();
    await home.reload();
    expect(home.ratePrompt, isNull);
    home.dispose();
  });

  test('переключение на детский профиль перезагружает главную', () async {
    final (session, repo, home) = await setup();
    await home.reload();
    expect(home.data!.profile.isChild, isFalse);
    await repo.addChild({'name': 'Тест Ребёнок', 'birth_date': '2016-03-01', 'section_ids': [6]});
    await session.refreshMe();
    final child = session.profiles.firstWhere((p) => p.isChild);
    session.selectProfile(child.id);
    for (var i = 0; i < 10 && home.data?.profile.id != child.id; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(home.data!.profile.id, child.id);
    expect(home.data!.membership, isNull);
    expect(home.data!.streak.current, 0);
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
