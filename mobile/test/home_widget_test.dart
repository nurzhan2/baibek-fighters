import 'package:baibek_fighters/app.dart';
import 'package:baibek_fighters/features/common/consent_checkbox.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/demo_client.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  testWidgets('главная клиента с купленным абонементом: карта абонемента, стрик, нижняя навигация', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final deps = AppDeps.demo(latency: Duration.zero);
    await deps.auth.verifyOtp('+77011000001', '0000');
    await onboardClient(deps.repo);
    await deps.repo.simulateScan(1);
    await tester.pumpWidget(BaibekApp(deps: deps));
    // кольцо и счётчики анимируются, а огонёк стрика пульсирует бесконечно — pumpAndSettle не годится
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }

    // герой: «Готов к бою» капсом в две строки, плитки абонемента и стрика
    expect(find.textContaining('ГОТОВ К БОЮ,', findRichText: true), findsOneWidget);
    expect(find.text('Абонемент'), findsOneWidget);
    expect(find.textContaining(' / 20'), findsOneWidget);
    expect(find.text('Стрик'), findsOneWidget);
    expect(find.text('1'), findsWidgets); // стрик
    expect(find.text('Мой QR'), findsWidgets);
    // чипы секций под плитками: «Все» + секции зала
    expect(find.text('Все'), findsOneWidget);
    expect(find.text('ММА'), findsWidgets);
    expect(find.text('Главная'), findsOneWidget);
    expect(find.text('Занятия'), findsOneWidget);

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
    expect(find.text('ВХОД'), findsOneWidget);
    expect(find.text('Получить код'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '7001234567');
    await tester.pump();
    // без галочки согласия кнопка неактивна: нажатие ничего не делает
    await tester.tap(find.text('Получить код'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('ВВЕДИТЕ КОД'), findsNothing);
    expect(find.byType(ConsentCheckbox), findsOneWidget);

    await tester.tap(find.byType(InkResponse).first);
    await tester.pump();
    await tester.tap(find.text('Получить код'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('ВВЕДИТЕ КОД'), findsOneWidget);

    // код 0000 из демо → новый номер попадает на онбординг
    await tester.enterText(find.byType(TextField).first, '0000');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('ДОБРО ПОЖАЛОВАТЬ В ЗАЛ!'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
