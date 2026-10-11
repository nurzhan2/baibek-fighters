// s8b: в демо нет заготовленного человека. Профиль создаётся только из того, что ввёл сам клиент.
import 'package:baibek_fighters/app.dart';
import 'package:baibek_fighters/controllers/session_controller.dart';
import 'package:baibek_fighters/data/demo_repositories.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  testWidgets('пропуск онбординга: нет имени «Ерлан» и нет выдуманных данных', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(BaibekApp(deps: AppDeps.demo(latency: Duration.zero)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.enterText(find.byType(TextField).first, '7001234567');
    await tester.pump();
    await tester.tap(find.byType(InkResponse).first); // галочка согласия
    await tester.pump();
    await tester.tap(find.text('Получить код'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.enterText(find.byType(TextField).first, '0000');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('ДОБРО ПОЖАЛОВАТЬ В ЗАЛ!'), findsOneWidget);

    await tester.tap(find.text('Пропустить'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    // главная: нейтральное приветствие, никаких чужих имён
    expect(find.textContaining('ГОТОВ К БОЮ?', findRichText: true), findsOneWidget);
    expect(find.textContaining('Ерлан'), findsNothing);
    expect(find.textContaining('Ахметов'), findsNothing);
    expect(find.textContaining('Алихан'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  test('данные пропустившего онбординг клиента пусты во всех репозиториях', () async {
    SharedPreferences.setMockInitialValues({});
    final store = DemoStore(latency: Duration.zero);
    final repo = DemoGymRepository(store);
    final session = SessionController(DemoAuthRepository(store), repo);
    await session.boot();
    await session.verify('+77001234567', '0000');
    await session.completeOnboarding({}); // «Пропустить»

    final me = await repo.me();
    expect(me.profiles.length, 1);
    final p = me.profiles.single;
    expect(p.name, isEmpty);
    expect(p.birthDate, isNull);
    expect(p.gender, isNull);
    expect(p.heightCm, isNull);
    expect(p.weightKg, isNull);
    expect(p.goal, isNull);
    expect(p.experience, isNull);
    expect(p.sectionIds, isEmpty);
    expect(p.targetWeightKg, isNull);
    expect(me.user.phone, '+77001234567');

    expect(await repo.memberships(p.id), isEmpty);
    expect(await repo.payments(p.id), isEmpty);
    expect((await repo.attendances(p.id)).items, isEmpty);
    expect(await repo.bookings(p.id), isEmpty);
    final n = await repo.notifications();
    expect(n.items, isEmpty);
    expect(n.unread, 0);
    final w = await repo.weight(p.id);
    expect(w.items, isEmpty);
    expect(w.targetWeightKg, isNull);
    expect((await repo.achievements(p.id)).where((a) => a.earned), isEmpty);
    final lb = await repo.leaderboard(profileId: p.id);
    expect(lb.items, isEmpty);
    expect(lb.myRank, isNull);
    final ref = await repo.referral();
    expect(ref.invited, 0);
    final home = await repo.home(p.id);
    expect(home.membership, isNull);
    expect(home.streak.current, 0);
    expect(home.totalVisits, 0);
    expect(home.week.any((d) => d.trained), isFalse);
    expect(home.totalVisits, 0);
  });

  test('демо-путь: купить абонемент → записаться → скан → появляются уже собственные данные', () async {
    SharedPreferences.setMockInitialValues({});
    final store = DemoStore(latency: Duration.zero);
    final repo = DemoGymRepository(store);
    final session = SessionController(DemoAuthRepository(store), repo);
    await session.boot();
    await session.verify('+77001234567', '0000');
    await session.completeOnboarding({'name': 'Асхат Тестов', 'section_ids': [2]});

    await repo.pay(12, 1);
    expect((await repo.payments(1)).single.amount, 20000);
    await repo.simulateScan(1);
    final home = await repo.home(1);
    expect(home.profile.name, 'Асхат Тестов');
    expect(home.membership!.visitsUsed, 1);
    expect(home.streak.current, 1);
    final lb = await repo.leaderboard(profileId: 1);
    expect(lb.items.single.me, isTrue);
    expect(lb.items.single.name, 'Асхат Тестов');
  });
}
