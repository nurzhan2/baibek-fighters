// Baibek Staff (s10): права ролей, двойной скан, повтор при плохой сети, продажа, ключевые экраны в демо.
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/staff/controllers.dart';
import 'package:baibek_fighters/staff/demo_repository.dart';
import 'package:baibek_fighters/staff/models.dart';
import 'package:baibek_fighters/staff/staff_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<DemoStaffRepository> _repo(String login) async {
  final r = DemoStaffRepository(latency: Duration.zero);
  await r.login(login, 'x');
  return r;
}

/// Репозиторий, у которого первая отметка «теряется» в сети: запоминает request_id каждой попытки.
class _FlakyRepo extends DemoStaffRepository {
  _FlakyRepo() : super(latency: Duration.zero);
  final ids = <String>[];
  int fails = 1;

  @override
  Future<ScanResult> scan(String token, {int? sectionId, required String requestId}) async {
    ids.add(requestId);
    if (fails-- > 0) throw const ApiException(0, 'network', 'Нет соединения с сервером');
    return super.scan(token, sectionId: sectionId, requestId: requestId);
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  group('права', () {
    test('тренер не видит денег и не продаёт', () async {
      final r = await _repo('trainer');
      expect(() => r.plans(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)));
      expect(() => r.sell(profileId: 1, planId: 12, method: SaleMethod.cash, requestId: 'r1'), throwsA(isA<ApiException>()));
      final today = await r.today();
      expect(today.cash, isNull);
      expect(today.sales, isNull);
      final card = await r.client(1);
      expect(card.payments, isNull);
    });

    test('тренер видит только свои группы и своих клиентов', () async {
      final r = await _repo('trainer');
      final classes = await r.classes();
      // у демо-тренера — бокс, кикбоксинг и детские группы
      for (final c in classes.items) {
        expect(['Бокс', 'Кикбоксинг', 'Детские группы'], contains(c.section.name));
      }
      // Демо-клиент 2 ходит только на ММА
      expect(() => r.client(2), throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)));
      // Демо-клиент 8 — грэпплинг: карточки и ручной отметки нет, скан его QR — «другая группа», без списания
      expect(() => r.checkin(8, requestId: 'x'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)));
      final res = await r.scan(r.demoToken(8), requestId: 'y');
      expect(res.code, 'other_section');
      expect(res.ok, isFalse);
    });

    test('администратор видит кассу и платежи', () async {
      final r = await _repo('admin');
      final today = await r.today();
      expect(today.cash, isNotNull);
      expect(today.cash!.total, greaterThan(0));
      expect((await r.client(8)).payments, isNotEmpty);
    });
  });

  group('сканер', () {
    test('двойной скан: второй код во время проверки и тот же QR сразу после — игнорируются, списание одно', () async {
      final r = await _repo('admin');
      final fb = SilentScanFeedback();
      var now = DateTime(2026, 10, 11, 12);
      final c = ScannerController(r, feedback: fb, resultDuration: const Duration(milliseconds: 10), clock: () => now);
      final token = r.demoToken(2);
      final before = (await r.client(2)).activeMembership!.visitsLeft!;

      final first = c.onCode(token);
      await c.onCode(token); // камера видит тот же QR, пока идёт проверка
      await first;
      expect(c.phase, ScanPhase.result);
      expect(c.result!.ok, isTrue);
      expect(c.result!.profile!.name, 'Демо-клиент 2');
      expect(fb.ok, 1);

      c.dismiss();
      await c.onCode(token); // клиент ещё не убрал телефон
      expect(c.phase, ScanPhase.idle);
      expect(c.ignored, 2);

      now = now.add(const Duration(seconds: 10));
      await c.onCode(token); // прошло время — сервер (демо) говорит «QR уже использован»
      expect(c.result!.ok, isFalse);
      expect(c.result!.code, 'qr_used');
      expect(fb.bad, 1);
      expect((await r.client(2)).activeMembership!.visitsLeft, before - 1);
      c.dispose();
    });

    test('красный экран: причина и клиент (0 посещений)', () async {
      final r = await _repo('admin');
      final c = ScannerController(r, feedback: SilentScanFeedback());
      await c.onCode(r.demoToken(4));
      expect(c.result!.ok, isFalse);
      expect(c.result!.code, 'no_visits');
      expect(c.result!.profile!.name, 'Демо-клиент 4');
      await c.onCode('мусор');
      expect(c.ignored, 1); // пока виден результат — новые коды не принимаются
      c.dismiss();
      await c.onCode('мусор');
      expect(c.result!.code, 'qr_invalid');
      c.dispose();
    });

    test('нет связи: экран повтора, повтор с тем же request_id', () async {
      final r = _FlakyRepo();
      await r.login('admin', 'x');
      final c = ScannerController(r, feedback: SilentScanFeedback());
      await c.onCode(r.demoToken(2));
      expect(c.phase, ScanPhase.network);
      await c.retry();
      expect(c.phase, ScanPhase.result);
      expect(c.result!.ok, isTrue);
      expect(r.ids, hasLength(2));
      expect(r.ids[0], r.ids[1]);
      c.dispose();
    });

    test('повтор отметки с тем же request_id не списывает второй раз', () async {
      final r = await _repo('admin');
      final a = await r.checkin(7, requestId: 'same', sectionId: 1);
      final b = await r.checkin(7, requestId: 'same', sectionId: 1);
      expect(a.ok, isTrue);
      expect(b.ok, isTrue);
      expect((await r.client(7)).activeMembership!.visitsLeft, 14);
    });
  });

  group('продажа', () {
    test('продажа создаёт абонемент, чек, строку кассы; повтор — тот же чек', () async {
      final r = await _repo('admin');
      final before = (await r.today()).cash!.total;
      final rec = await r.sell(profileId: 6, planId: 12, method: SaleMethod.kaspiQr, amount: 18000, comment: 'скидка', requestId: 'sale-1');
      expect(rec.number, startsWith('BF-'));
      expect(rec.amount, 18000);
      expect(rec.membership!.visitsLeft, 12);
      final again = await r.sell(profileId: 6, planId: 12, method: SaleMethod.kaspiQr, amount: 18000, requestId: 'sale-1');
      expect(again.paymentId, rec.paymentId);
      final today = await r.today();
      expect(today.cash!.total, before + 18000);
      expect(today.cash!.byMethod['kaspi_qr'], 18000);
      expect((await r.client(6)).activeMembership, isNotNull);
      expect(() => r.sell(profileId: 6, planId: 12, method: 'bitcoin', requestId: 'sale-2'), throwsA(isA<ApiException>()));
    });
  });

  group('экраны (демо)', () {
    Future<void> boot(WidgetTester t, String login) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(390, 844) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final deps = StaffDeps.demo(latency: Duration.zero, feedback: SilentScanFeedback.new, camera: false);
      await t.pumpWidget(StaffApp(deps: deps));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).at(0), login);
      await t.enterText(find.byType(TextField).at(1), 'pass');
      await t.pump(); // кнопка «Войти» становится активной после перерисовки
      await t.tap(find.text('Войти'));
      await t.pumpAndSettle();
    }

    testWidgets('администратор: касса за день, продажа до чека', (t) async {
      await boot(t, 'admin');
      expect(find.text('Касса за день'), findsOneWidget);
      expect(find.text('Продать'), findsOneWidget);
      await t.tap(find.text('Продать'));
      await t.pumpAndSettle();
      expect(find.text('Продажа абонемента'), findsWidgets);
      // клиент
      await t.tap(find.text('Выбрать клиента'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, 'Демо-клиент 6');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      await t.tap(find.text('Демо-клиент 6').last);
      await t.pumpAndSettle();
      // тариф и способ оплаты
      await t.tap(find.text('Бокс · 12 занятий'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Kaspi QR'), 200, scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      await t.tap(find.text('Kaspi QR'));
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Принять оплату'));
      await t.pumpAndSettle();
      expect(find.text('Оплата получена?'), findsOneWidget);
      await t.tap(find.textContaining('Принять оплату').last);
      await t.pumpAndSettle();
      expect(find.text('АБОНЕМЕНТ ОФОРМЛЕН'), findsOneWidget);
      expect(find.text('Kaspi QR'), findsOneWidget);
    });

    testWidgets('тренер: нет кассы и продажи; сканер — зелёный экран и возврат', (t) async {
      await boot(t, 'trainer');
      expect(find.text('Касса за день'), findsNothing);
      expect(find.text('Продать'), findsNothing);
      expect(find.text('Групп сегодня'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Сканер')); // круглая кнопка таб-бара
      await t.pumpAndSettle();
      await t.tap(find.text('Демо: пропуск'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('ОТМЕЧЕН'), findsOneWidget);
      await t.pump(const Duration(seconds: 3)); // авто-возврат к сканеру
      await t.pumpAndSettle();
      expect(find.text('ОТМЕЧЕН'), findsNothing);
      expect(find.text('Наведите камеру на QR клиента'), findsOneWidget);
      await t.tap(find.text('Демо: отказ'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('НЕ ПРОПУСКАТЬ'), findsOneWidget);
      await t.tap(find.text('НЕ ПРОПУСКАТЬ')); // тап — сразу к сканеру
      await t.pumpAndSettle();
      expect(find.text('НЕ ПРОПУСКАТЬ'), findsNothing);
    });

    testWidgets('карточка: переход между клиентами открывает нужного (не старую карточку)', (t) async {
      await boot(t, 'admin');
      GoRouter r() => GoRouter.of(t.element(find.byType(Scaffold).first));
      r().go('/client/3');
      await t.pumpAndSettle();
      expect(find.text('ДЕМО-КЛИЕНТ 3'), findsOneWidget);
      expect(find.text('Демо-ребёнок 1'), findsOneWidget); // ребёнок с его абонементом
      expect(find.textContaining('Детские группы'), findsOneWidget);
      r().go('/client/6');
      await t.pumpAndSettle();
      expect(find.text('ДЕМО-КЛИЕНТ 6'), findsOneWidget);
      expect(find.text('ДЕМО-КЛИЕНТ 3'), findsNothing);
    });

    testWidgets('группа: отметить выбранных', (t) async {
      await boot(t, 'admin');
      await t.tap(find.text('Группы'));
      await t.pumpAndSettle();
      final cards = find.textContaining('–');
      if (cards.evaluate().isEmpty) return; // сегодня в демо-сетке нет занятий
      await t.tap(cards.first);
      await t.pumpAndSettle();
      expect(find.textContaining('Отметить выбранных'), findsOneWidget);
    });
  });
}
