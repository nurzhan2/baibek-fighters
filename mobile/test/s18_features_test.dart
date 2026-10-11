// s18: промокоды, подарки, день рождения, оценка тренировки, соревнования, семья — логика демо и экраны (ru/kk).
import 'package:baibek_fighters/app.dart';
import 'package:baibek_fighters/core/format.dart';
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/data/demo_repositories.dart';
import 'package:baibek_fighters/controllers/home_controller.dart';
import 'package:baibek_fighters/features/home/home_cards.dart';
import 'package:baibek_fighters/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/demo_client.dart';

DemoGymRepository _repo() => DemoGymRepository(DemoStore(latency: Duration.zero));

Future<void> _settle(WidgetTester tester, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// Приложение в демо с клиентом после онбординга; [lang] — язык интерфейса.
Future<AppDeps> _pumpApp(WidgetTester tester, {String lang = 'ru', String? birthDate, bool child = false, Size size = const Size(1170, 2532)}) async {
  SharedPreferences.setMockInitialValues({'lang': lang});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final deps = AppDeps.demo(latency: Duration.zero);
  await deps.auth.verifyOtp('+77011000001', '0000');
  await onboardClient(deps.repo);
  if (birthDate != null) await deps.repo.updateProfile((await deps.repo.me()).profiles.first, {'birth_date': birthDate});
  if (child) await deps.repo.addChild({'name': 'Алихан', 'birth_date': '2016-03-01', 'section_ids': [6]});
  await deps.repo.patchMe(lang: lang);
  await tester.pumpWidget(BaibekApp(deps: deps));
  await _settle(tester);
  return deps;
}

Future<void> _go(WidgetTester tester, String path) async {
  GoRouter.of(tester.element(find.byType(Navigator).first)).push(path);
  await _settle(tester, 6);
}

Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  group('демо-логика', () {
    test('промокод: скидка, второй раз — promo_used, неизвестный — promo_not_found', () async {
      final repo = _repo();
      await onboardClient(repo, buyPlan: false);
      final q = await repo.promoCheck(11, 'baibek10');
      expect(q.amount, 18000);
      expect(q.discount, 2000);
      final pay = await repo.pay(11, 1, promoCode: 'BAIBEK10');
      expect(pay.payment.amount, 18000);
      expect(pay.payment.discount, 2000);
      await expectLater(repo.promoCheck(11, 'BAIBEK10'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'promo_used')));
      await expectLater(repo.promoCheck(11, 'NOPE'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'promo_not_found')));
    });

    test('подарок: покупка → код, активация на ребёнка, повтор — gift_redeemed', () async {
      final repo = _repo();
      await onboardClient(repo, buyPlan: false);
      final child = await repo.addChild({'name': 'Алихан'});
      final g = await repo.buyGift(planId: 12, recipientName: 'Друг', recipientPhone: '+77001112233', message: 'С днём рождения!');
      expect(RegExp(r'^[A-Z0-9]{4}-[A-Z0-9]{4}$').hasMatch(g.code), isTrue);
      expect((await repo.gifts()).sent.single.status, 'active');
      expect(await repo.memberships(1), isEmpty); // покупателю абонемент не создаётся
      final m = await repo.redeemGift(g.code.toLowerCase().replaceAll('-', ''), child.id);
      expect(m.profileId, child.id);
      expect((await repo.gifts()).sent.single.status, 'redeemed');
      await expectLater(repo.redeemGift(g.code, child.id), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'gift_redeemed')));
    });

    test('соревнования: календарь зала, «я участвую» и отзыв; результатов без админки нет', () async {
      final repo = _repo();
      await onboardClient(repo, buyPlan: false);
      final list = await repo.tournaments();
      expect(list.upcoming, isNotEmpty);
      final t = list.upcoming.first;
      await repo.applyTournament(t.id, 1, weightClass: '70 кг');
      expect((await repo.tournament(t.id)).entryFor(1)!.status, 'applied');
      await repo.withdrawTournament(t.id, 1);
      expect((await repo.tournament(t.id)).myEntries, isEmpty);
      final board = await repo.results();
      expect(board.items, isEmpty); // никаких выдуманных бойцов
      expect(board.medalTable, isEmpty);
      final ach = await repo.achievements(1);
      expect(ach.map((a) => a.code), containsAll(['medal_gold', 'medal_silver', 'medal_bronze', 'first_tournament']));
    });

    test('семья: все профили, отметка ребёнка видна родителю', () async {
      final repo = _repo();
      await onboardClient(repo);
      final child = await repo.addChild({'name': 'Алихан'});
      await repo.pay(16, child.id);
      await repo.simulateScan(child.id);
      final fam = await repo.family();
      expect(fam.map((m) => m.profile.isChild), [false, true]);
      expect(fam[1].checkedInToday, isTrue);
      expect(fam[1].visitsMonth, 1);
      expect(fam[0].checkedInToday, isFalse);
    });

    test('день рождения: карточка только в свой день, без скидки; ребёнок — родителю', () async {
      final repo = _repo();
      await onboardClient(repo, buyPlan: false);
      final today = almatyToday();
      expect((await repo.home(1)).birthday, isNull);
      await repo.addChild({'name': 'Айым', 'birth_date': isoDate(DateTime(today.year - 7, today.month, today.day))});
      final card = (await repo.home(1)).birthday!;
      expect(card.isChild, isTrue);
      expect(card.title, contains('Айым'));
      expect('${card.title} ${card.body}'.toLowerCase(), isNot(contains('скидк')));
    });
  });

  group('экраны', () {
    testWidgets('главная: праздничная карточка, оценка тренировки и переключатель профиля', (tester) async {
      final today = almatyToday();
      final deps = await _pumpApp(tester, birthDate: isoDate(DateTime(1995, today.month, today.day)), child: true);
      expect(find.byType(BirthdayCardView), findsOneWidget);
      expect(find.textContaining('С ДНЁМ РОЖДЕНИЯ'), findsOneWidget);
      expect(find.byType(ProfileSwitcher), findsOneWidget);
      expect(find.text('Вы'), findsWidgets);
      expect(find.text('Алихан'), findsWidgets);

      // отметка → через «час» (в демо — задержка 0) карточка «Как прошла тренировка?» в ленте
      final store = (deps.repo as DemoGymRepository).s..ratingDelay = Duration.zero;
      await deps.repo.simulateScan(1);
      expect(store.attendances[1], isNotEmpty);
      await tester.element(find.byType(HomeScreen)).read<HomeController>().reload(silent: true);
      await _settle(tester, 4);
      await tester.scrollUntilVisible(find.byType(RateCard), 300, scrollable: find.byType(Scrollable).first);
      expect(find.text('Как прошла тренировка?'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Оценка 5 из 5'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.ensureVisible(find.text('Отправить'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Отправить'));
      await _settle(tester, 4);
      expect(find.byType(RateCard), findsNothing);
      expect(store.dismissedRatings, isEmpty);
      expect(store.ratings.values.single, 5);
      await _done(tester);
    });

    for (final lang in ['ru', 'kk']) {
      testWidgets('соревнования, подарки, семья открываются без переполнений ($lang, 360 px)', (tester) async {
        await _pumpApp(tester, lang: lang, child: true, size: const Size(1080, 2340));
        await _go(tester, '/competitions');
        expect(find.text(lang == 'ru' ? 'Я участвую' : 'Мен қатысамын'), findsNothing); // кнопка — в карточке турнира
        expect(find.textContaining(lang == 'ru' ? 'Открытый турнир' : 'ашық турнирі'), findsOneWidget);
        await tester.tap(find.textContaining(lang == 'ru' ? 'Открытый турнир' : 'ашық турнирі'));
        await _settle(tester, 4);
        expect(find.text(lang == 'ru' ? 'Я участвую' : 'Мен қатысамын'), findsOneWidget);
        await tester.tap(find.text(lang == 'ru' ? 'Я участвую' : 'Мен қатысамын'));
        await _settle(tester, 4);
        expect(find.text(lang == 'ru' ? 'Заявка у тренера' : 'Өтінім жаттықтырушыда'), findsWidgets);
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await _settle(tester, 3);
        await tester.tap(find.text(lang == 'ru' ? 'Результаты' : 'Нәтижелер'));
        await _settle(tester, 3);
        expect(find.text(lang == 'ru' ? 'Результатов пока нет' : 'Нәтижелер әзірге жоқ'), findsOneWidget);

        await _go(tester, '/family');
        expect(find.text('Алихан'), findsWidgets);
        expect(find.text('QR'), findsWidgets);

        await _go(tester, '/gift/buy/11');
        expect(find.text(lang == 'ru' ? 'Есть промокод?' : 'Промокод бар ма?'), findsOneWidget);
        await tester.enterText(find.byType(TextField).at(0), 'Друг');
        await tester.enterText(find.byType(TextField).at(1), '7001112233');
        await tester.tap(find.text(lang == 'ru' ? 'Есть промокод?' : 'Промокод бар ма?'));
        await _settle(tester, 2);
        await tester.enterText(find.byType(TextField).last, 'BAIBEK10');
        await tester.tap(find.text(lang == 'ru' ? 'Применить' : 'Қолдану'));
        await _settle(tester, 3);
        expect(find.textContaining('BAIBEK10'), findsWidgets);
        await tester.tap(find.textContaining(formatMoney(18000)));
        await _settle(tester, 8);
        expect(find.text(lang == 'ru' ? 'ПОДАРОК ГОТОВ!' : 'СЫЙЛЫҚ ДАЙЫН!'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _done(tester);
      });
    }

    testWidgets('оформление: промокод снижает сумму на кнопке', (tester) async {
      await _pumpApp(tester);
      await _go(tester, '/checkout/11');
      expect(find.textContaining(formatMoney(20000)), findsWidgets);
      await tester.tap(find.text('Есть промокод?'));
      await _settle(tester, 2);
      await tester.enterText(find.byType(TextField).last, 'baibek10');
      await tester.tap(find.text('Применить'));
      await _settle(tester, 3);
      expect(find.text('Промокод BAIBEK10'), findsWidgets);
      expect(find.textContaining(formatMoney(18000)), findsWidgets);
      await _done(tester);
    });
  });
}
