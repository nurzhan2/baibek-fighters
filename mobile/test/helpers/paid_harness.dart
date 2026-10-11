// s12: общая обвязка виджет-тестов платного ИИ (пейволл, план по тренажёрам).
import 'dart:async';

import 'package:baibek_fighters/app.dart';
import 'package:baibek_fighters/controllers/session_controller.dart';
import 'package:baibek_fighters/data/iap_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'demo_client.dart';

/// Основной вертикальный список экрана (горизонтальные чипы и табы пропускаем).
Finder vertical() => find.byWidgetPredicate((w) => w is Scrollable && (w.axisDirection == AxisDirection.down || w.axisDirection == AxisDirection.up)).last;

/// Докручивает список, пока элемент не окажется в зоне, свободной от шапки и плавающего таб-бара (ensureVisible во вложенных списках не всегда достаёт).
Future<void> reveal(WidgetTester t, Finder f) async {
  final h = t.view.physicalSize.height / t.view.devicePixelRatio;
  for (var i = 0; i < 30; i++) {
    final y = f.evaluate().isEmpty ? double.infinity : t.getCenter(f.first).dy;
    if (y > 220 && y < h - 160) return;
    await t.drag(vertical(), Offset(0, y < 220 ? 150 : -150));
    await t.pump(const Duration(milliseconds: 300));
  }
}

/// Крутит кадры и реальный I/O, пока условие не выполнится (ассеты и prefs читаются в настоящем async, fake-async их не двигает).
Future<void> until(WidgetTester t, bool Function() ok) async {
  for (var i = 0; i < 60 && !ok(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> settle(WidgetTester t, [int n = 8]) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50))); // дать завершиться реальному I/O (assets, prefs)
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

void Function(FlutterErrorDetails)? old;

/// Обработчик ошибок нужно вернуть до expect(): иначе binding считает, что тест «потерял» ошибки, и прячет настоящую причину.
void restore() {
  if (old != null) FlutterError.onError = old;
  old = null;
}

Future<(AppDeps, List<String>)> open(WidgetTester tester, {required Size size, required String lang, double scale = 1.0, bool subscribed = false, String route = '/ai/paywall'}) async {
  SharedPreferences.setMockInitialValues({'lang': lang, if (subscribed) kDemoSubPrefKey: '$kIapMonthly|${DateTime.now().add(const Duration(days: 30)).toIso8601String()}'});
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  });
  final problems = <String>[];
  old = FlutterError.onError;
  FlutterError.onError = (d) {
    problems.add(d.exceptionAsString().split('\n').first);
    debugPrint('ERR ${d.exceptionAsString()}');
  };
  addTearDown(restore);

  final deps = AppDeps.demo(latency: Duration.zero);
  await deps.auth.verifyOtp('+77011000001', '0000');
  await onboardClient(deps.repo);
  await tester.pumpWidget(BaibekApp(deps: deps));
  await settle(tester);
  // язык пользователя на сервере (ru) при входе перекрывает сохранённый — переключаем явно, иначе kk-прогоны шли бы на русском
  tester.element(find.byType(Scaffold).first).read<SessionController>().setLang(lang).ignore();
  await settle(tester);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);
  await settle(tester);
  final ex = tester.takeException();
  if (ex != null) problems.add('$ex');
  return (deps, problems);
}
