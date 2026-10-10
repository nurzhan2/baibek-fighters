// Аудит вёрстки Baibek Staff (s10): все экраны демо для администратора и тренера на 360×640 и 430×932,
// ru и kk, обычный и увеличенный шрифт. Любая ошибка фреймворка (переполнение, исключение в build) роняет тест.
import 'package:baibek_fighters/staff/controllers.dart';
import 'package:baibek_fighters/staff/demo_repository.dart';
import 'package:baibek_fighters/staff/staff_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<List<String>> _run(WidgetTester tester, {required Size size, required String lang, required double scale, required String login}) async {
  SharedPreferences.setMockInitialValues({'staff_lang': lang});
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  });
  final problems = <String>[];
  final old = FlutterError.onError;
  var where = 'start';
  FlutterError.onError = (d) {
    final t = d.toString() + (d.informationCollector?.call().map((e) => e.toString()).join(' ') ?? '');
    final loc = RegExp(r'lib/[\w/]+\.dart:\d+:\d+').firstMatch(t)?.group(0) ?? '';
    problems.add('[$where] ${d.exceptionAsString().split('\n').first} @ $loc');
  };
  try {
    final deps = StaffDeps.demo(latency: Duration.zero, feedback: SilentScanFeedback.new, camera: false);
    final repo = deps.repo as DemoStaffRepository;
    await repo.login(login, 'x');
    await tester.pumpWidget(StaffApp(deps: deps));
    await _settle(tester);
    final classes = await repo.classes();
    final routes = [
      '/today', '/groups', '/clients', '/more', '/scan', '/client/1', '/client/3', '/client/9',
      if (login == 'admin') '/sell',
      if (classes.focusSlotId != null) '/group/${classes.focusSlotId}',
    ];
    for (final r in routes) {
      where = r;
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(r);
      await _settle(tester);
      final ex = tester.takeException();
      if (ex != null) problems.add('[$r] $ex'.split('\n').first);
    }
    // результат скана: зелёный и красный экран
    where = 'scan-result';
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/scan');
    await _settle(tester);
    for (final label in [lang == 'kk' ? 'Демо: сәтті сканер' : 'Демо: успешный скан', lang == 'kk' ? 'Демо: бас тарту' : 'Демо: отказ']) {
      final btn = find.text(label);
      if (btn.evaluate().isEmpty) continue;
      await tester.tap(btn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 3));
      await _settle(tester);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  } finally {
    FlutterError.onError = old;
  }
  return problems;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  for (final login in const ['admin', 'trainer']) {
    for (final size in const [Size(360, 640), Size(430, 932)]) {
      for (final lang in const ['ru', 'kk']) {
        for (final scale in const [1.0, 1.3]) {
          testWidgets('staff $login ${size.width.toInt()}x${size.height.toInt()} $lang x$scale', (tester) async {
            final problems = await _run(tester, size: size, lang: lang, scale: scale, login: login);
            expect(problems, isEmpty, reason: problems.toSet().join('\n'));
          });
        }
      }
    }
  }
}
