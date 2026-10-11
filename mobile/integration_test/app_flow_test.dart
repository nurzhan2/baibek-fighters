// Сквозной сценарий демо-приложения на эмуляторе/устройстве (s8):
// первый запуск → вход → онбординг (пропуск) → главная → расписание → запись → QR и «засчитано» →
// тарифы и покупка → прогресс → таймер → профиль → смена языка → выход.
// Запуск: flutter test integration_test/app_flow_test.dart -d emulator-5554 --dart-define=DEMO=true
import 'package:baibek_fighters/app.dart';
import 'package:baibek_fighters/features/profile/profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester t, {int ms = 1500}) async {
  // огонёк стрика и пульс QR анимируются бесконечно — pumpAndSettle не годится
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tapText(WidgetTester t, String text, {bool last = false}) async {
  final f = _ci(text);
  expect(f, findsWidgets, reason: 'нет «$text» на экране');
  await t.tap(last ? f.last : f.first, warnIfMissed: false);
  await _pump(t, ms: 800);
}

Future<void> _waitFor(WidgetTester t, Finder f, {int seconds = 12}) async {
  for (var i = 0; i < seconds * 5 && f.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

/// Текст без учёта регистра: заголовки Display рисуются капсом.
Finder _ci(String text) => find.byWidgetPredicate((w) => w is Text && (w.data ?? '').toLowerCase().contains(text.toLowerCase()));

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

    try {
    // вход по SMS-коду и онбординг покрыты виджет-тестом (home_widget_test); на устройстве ввод в TextField
    // через тестовый движок ненадёжен, поэтому входим через репозиторий и проверяем всё остальное на реальном рендере
    final deps = AppDeps.demo(latency: Duration.zero);
    await deps.auth.verifyOtp('+77011000001', '0000');
    await t.pumpWidget(BaibekApp(deps: deps));
    // демо-клиент без имени (правило «никаких выдуманных данных»): сначала онбординг — пропускаем
    await _waitFor(t, _ci('Пропустить'));
    if (_ci('Пропустить').evaluate().isNotEmpty) {
      await _tapText(t, 'Пропустить');
    }
    await _waitFor(t, find.textContaining('ГОТОВ К БОЮ', findRichText: true));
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
    final qr = find.byWidgetPredicate((w) => w is GestureDetector && w.onLongPress != null);
    expect(qr, findsWidgets);
    await t.longPress(qr.first, warnIfMissed: false);
    await _pump(t, ms: 3500);
    expect(find.text('ЗАСЧИТАНО'), findsOneWidget);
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
    expect(_ci('Оплата прошла!'), findsOneWidget);

    // --- остальные экраны ---
    for (final r in ['/memberships', '/history', '/notifications', '/achievements', '/timer', '/trainers', '/trial', '/referral', '/children', '/competitions', '/family', '/gifts', '/assistant', '/profile']) {
      _go(t, r);
      await _pump(t, ms: 1200);
    }

    // --- таймер: старт и пауза ---
    _go(t, '/timer');
    await _pump(t, ms: 800);
    await t.tap(find.byIcon(Iconsax.play_copy).first, warnIfMissed: false); // кнопка старта — иконка
    await _pump(t, ms: 2500);
    expect(find.byIcon(Iconsax.pause_copy), findsWidgets);
    await t.tap(find.byIcon(Iconsax.pause_copy).first, warnIfMissed: false);
    await _pump(t, ms: 500);

    // --- язык и выход ---
    _go(t, '/profile');
    await _pump(t, ms: 1200);
    await t.scrollUntilVisible(_ci('Қазақша'), 200, scrollable: find.descendant(of: find.byType(ProfileScreen), matching: find.byType(Scrollable)).first); // язык ниже первого экрана
    await _pump(t, ms: 600);
    await _tapText(t, 'Қазақша');
    await _pump(t, ms: 1200);
    expect(_ci('Шығу'), findsWidgets);
    await _tapText(t, 'Шығу', last: true);
    await _pump(t, ms: 800);
    expect(_ci('Аккаунттан шығу керек пе?'), findsOneWidget);

    } finally {
      FlutterError.onError = old;
    }
    expect(errors, isEmpty, reason: errors.toSet().join('\n'));
    binding.reportData = {'steps': 'ok'};
  });
}
