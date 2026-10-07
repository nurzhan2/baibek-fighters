import 'package:baibek_fighters/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  testWidgets('главная в демо-режиме: карта абонемента, стрик, нижняя навигация', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final deps = AppDeps.demo(latency: Duration.zero);
    await deps.auth.verifyOtp('+77011000001', '0000');
    await tester.pumpWidget(BaibekApp(deps: deps));
    // кольцо и счётчики анимируются, а огонёк стрика пульсирует бесконечно — pumpAndSettle не годится
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(find.text('Привет, Ерлан!'), findsOneWidget);
    expect(find.text('Бокс + ММА · 12 занятий'), findsOneWidget);
    expect(find.text('из 12'), findsOneWidget);
    expect(find.text('Мой QR'), findsOneWidget);
    expect(find.text('9'), findsWidgets); // стрик
    expect(find.text('Главная'), findsOneWidget);
    expect(find.text('Расписание'), findsOneWidget);
    expect(find.text('Профиль'), findsOneWidget);

    // уходим с экрана, чтобы остановить анимации и таймеры
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('экран входа: кнопка неактивна, пока номер неполный', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(BaibekApp(deps: AppDeps.demo(latency: Duration.zero)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Вход в зал'), findsOneWidget);
    expect(find.text('Получить код'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '7001234567');
    await tester.pump();
    await tester.tap(find.text('Получить код'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Введите код'), findsOneWidget);

    // код 0000 из демо → новый номер попадает на онбординг
    await tester.enterText(find.byType(TextField).first, '0000');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Добро пожаловать в зал!'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
