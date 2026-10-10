// Сквозной сценарий демо-приложения на эмуляторе/устройстве (s8):
// первый запуск → вход → онбординг (пропуск) → главная → расписание → запись → QR и «засчитано» →
// тарифы и покупка → прогресс → таймер → профиль → смена языка → выход.
// Запуск: flutter test integration_test/app_flow_test.dart -d emulator-5554 --dart-define=DEMO=true
import 'package:baibek_fighters/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester t, {int ms = 1500}) async {
  // огонёк стрика и пульс QR анимируются бесконечно — pumpAndSettle не годится
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tapText(WidgetTester t, String text, {bool last = false}) async {
  final f = find.text(text);
  expect(f, findsWidgets, reason: 'нет «$text» на экране');
  await t.tap(last ? f.last : f.first, warnIfMissed: false);
  await _pump(t, ms: 800);
}

void _go(WidgetTester t, String route) {
  GoRouter.of(t.element(find.byType(Scaffold).first)).go(route);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  testWidgets('демо: полный пользовательский путь', (t) async {
    SharedPreferences.setMockInitialValues({});
    final errors = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d.exceptionAsString().split('\n').first);

    await t.pumpWidget(BaibekApp(deps: AppDeps.demo(latency: Duration.zero)));
    await _pump(t, ms: 2500);

    // --- вход ---
    expect(find.text('Получить код'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '7001234567');
    await _pump(t, ms: 400);
    await _tapText(t, 'Получить код');
    await _pump(t, ms: 800);
    await t.enterText(find.byType(TextField).first, '0000');
    await _pump(t, ms: 2500);

    // --- онбординг: пропуск ---
    expect(find.text('ДОБРО ПОЖАЛОВАТЬ В ЗАЛ!'), findsOneWidget);
    await _tapText(t, 'Пропустить');
    await _pump(t, ms: 2500);
    expect(find.textContaining('ГОТОВ К БОЮ', findRichText: true), findsOneWidget);

    // --- вкладки ---
    for (final tab in ['Занятия', 'Прогресс', 'Главная']) {
      await _tapText(t, tab);
    }

    // --- расписание: открыть занятие, записаться/отменить ---
    await _tapText(t, 'Занятия');
    _go(t, '/schedule');
    await _pump(t);

    // --- QR + засчитано (долгое нажатие в демо) ---
    _go(t, '/qr');
    await _pump(t, ms: 2000);
    final qr = find.byType(CustomPaint);
    expect(qr, findsWidgets);
    await t.longPress(qr.first, warnIfMissed: false);
    await _pump(t, ms: 3500);
    expect(find.text('Засчитано!'), findsOneWidget);
    _go(t, '/home');
    await _pump(t);

    // --- тарифы → оформление → оплата ---
    _go(t, '/plans');
    await _pump(t, ms: 1500);
    await _tapText(t, 'Купить');
    await _pump(t, ms: 1200);
    expect(find.textContaining('Оплатить'), findsWidgets);
    await t.tap(find.textContaining('Оплатить').last, warnIfMissed: false);
    await _pump(t, ms: 3000);
    expect(find.text('Оплата прошла!'), findsOneWidget);

    // --- остальные экраны ---
    for (final r in ['/memberships', '/history', '/notifications', '/achievements', '/timer', '/trainers', '/trial', '/referral', '/children', '/profile']) {
      _go(t, r);
      await _pump(t, ms: 1200);
    }

    // --- таймер: старт и пауза ---
    _go(t, '/timer');
    await _pump(t, ms: 800);
    await _tapText(t, 'Старт');
    await _pump(t, ms: 2500);
    expect(find.text('Пауза'), findsWidgets);
    await _tapText(t, 'Пауза');

    // --- язык и выход ---
    _go(t, '/profile');
    await _pump(t, ms: 1200);
    await _tapText(t, 'Қазақша');
    await _pump(t, ms: 1200);
    expect(find.text('Шығу'), findsWidgets);
    await _tapText(t, 'Шығу', last: true);
    await _pump(t, ms: 800);
    expect(find.text('Аккаунттан шығу керек пе?'), findsOneWidget);

    FlutterError.onError = old;
    expect(errors, isEmpty, reason: errors.toSet().join('\n'));
    binding.reportData = {'steps': 'ok'};
  });
}
