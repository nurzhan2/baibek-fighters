// Аудит вёрстки (s8): все экраны демо на маленьком (360×640) и большом (430×932) экране,
// ru и kk, обычный и увеличенный шрифт. Любая ошибка фреймворка (RenderFlex overflow,
// исключение в build) попадает в список и роняет тест с перечнем экранов.
import 'package:baibek_fighters/app.dart';
import 'helpers/demo_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _routes = [
  '/home', '/schedule', '/assistant', '/progress', '/profile', '/qr', '/plans', '/memberships', '/history',
  '/notifications', '/achievements', '/timer', '/trainers', '/trial', '/referral', '/children', '/about', '/doc/rules', '/ai/paywall',
];

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<List<String>> _run(WidgetTester tester, {required Size size, required String lang, required double scale, bool populated = true, String phone = '+77011000001'}) async {
  SharedPreferences.setMockInitialValues({'lang': lang});
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  });

  final problems = <String>[];
  final oldHandler = FlutterError.onError;
  String where = 'start';
  FlutterError.onError = (d) {
    // место в нашем коде, где создан виджет-виновник (из текста ошибки RenderFlex)
    final t = d.toString() + (d.informationCollector?.call().map((e) => e.toString()).join(' ') ?? '');
    final loc = RegExp(r'lib/[\w/]+\.dart:\d+:\d+').firstMatch(t)?.group(0) ?? '';
    problems.add('[$where] ${d.exceptionAsString().split('\n').first} @ $loc');
    if (loc.isEmpty) debugPrint('FULL[$where] $t');
  };

  try {
  final deps = AppDeps.demo(latency: Duration.zero);
  await deps.auth.verifyOtp(phone, '0000');
  if (populated) {
    // клиент с данными: профиль, абонемент, посещение, ребёнок
    await onboardClient(deps.repo);
    await deps.repo.simulateScan(1);
    await deps.repo.addChild({'name': 'Тест Ребёнок', 'birth_date': '2016-03-01', 'section_ids': [6]});
  } else {
    // онбординг пропущен: пустой профиль и пустые состояния на всех экранах
    await deps.repo.onboarding({});
  }
  // язык профиля на «сервере» главнее сохранённого на устройстве — без этого kk-прогоны шли по-русски (найдено в s14)
  await deps.repo.patchMe(lang: lang);
  await tester.pumpWidget(BaibekApp(deps: deps));
  await _settle(tester);

  final plans = await deps.repo.plans();
  final mems = await deps.repo.memberships(1);
  final routes = [..._routes, '/checkout/${plans.first.id}', if (mems.isNotEmpty) '/memberships/${mems.first.id}', '/edit-profile/1',
    // s18: соревнования, семья, подарки
    '/competitions', '/competitions?tab=results', '/family', '/gifts', '/gift/buy/${plans.first.id}'];
  for (final r in routes) {
    where = r;
    final ctx = tester.element(find.byType(Scaffold).first);
    GoRouter.of(ctx).go(r);
    await _settle(tester);
    final ex = tester.takeException();
    if (ex != null) problems.add('[$r] $ex'.split('\n').first);
  }
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  } finally {
    FlutterError.onError = oldHandler;
  }
  return problems;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  for (final size in const [Size(360, 640), Size(430, 932)]) {
    for (final lang in const ['ru', 'kk']) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('вёрстка ${size.width.toInt()}x${size.height.toInt()} $lang x$scale', (tester) async {
          final problems = await _run(tester, size: size, lang: lang, scale: scale);
          expect(problems, isEmpty, reason: problems.toSet().join('\n'));
        });
      }
    }
  }

  // пустой клиент (онбординг пропущен) — честные пустые состояния без переполнений
  for (final lang in const ['ru', 'kk']) {
    testWidgets('вёрстка пустого клиента 360x640 $lang x1.3', (tester) async {
      final problems = await _run(tester, size: const Size(360, 640), lang: lang, scale: 1.3, populated: false);
      expect(problems, isEmpty, reason: problems.toSet().join('\n'));
    });
  }
}
