import 'package:baibek_fighters/app.dart';
import 'package:baibek_fighters/controllers/session_controller.dart';
import 'package:baibek_fighters/core/app_version.dart';
import 'package:baibek_fighters/core/links.dart';
import 'package:baibek_fighters/features/common/consent_checkbox.dart';
import 'package:baibek_fighters/features/profile/children_screen.dart';
import 'package:baibek_fighters/features/update/update_screen.dart';
import 'package:baibek_fighters/l10n/app_localizations.dart';
import 'package:baibek_fighters/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/demo_client.dart';

Widget _host(Widget child, {String lang = 'ru'}) => MaterialApp(
      locale: Locale(lang),
      supportedLocales: const [Locale('ru'), Locale('kk')],
      localizationsDelegates: const [S.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      home: child,
    );

Future<void> _pumpSome(WidgetTester tester, [int n = 4]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  group('сравнение версий', () {
    test('разбор: суффикс +build, v-префикс, короткие версии', () {
      expect(parseVersion('1.2.3+45'), [1, 2, 3]);
      expect(parseVersion('v2.0'), [2, 0, 0]);
      expect(parseVersion('3'), [3, 0, 0]);
      expect(parseVersion('1.0.0-beta+7'), [1, 0, 0]);
      expect(parseVersion(''), isNull);
      expect(parseVersion('abc'), isNull);
      expect(parseVersion(null), isNull);
    });

    test('compareVersions: числовое, а не строковое сравнение', () {
      expect(compareVersions('1.0.0', '1.0.0'), 0);
      expect(compareVersions('1.0.0+5', '1.0.0+99'), 0);
      expect(compareVersions('1.9.0', '1.10.0'), -1);
      expect(compareVersions('2.0.0', '1.99.99'), 1);
      expect(compareVersions('1.0.1', '1.0.0'), 1);
    });

    test('isUpdateRequired: только когда версия строго ниже минимальной', () {
      expect(isUpdateRequired('1.0.0', '1.0.1'), isTrue);
      expect(isUpdateRequired('1.0.0+3', '1.1.0'), isTrue);
      expect(isUpdateRequired('1.0.0', '1.0.0'), isFalse);
      expect(isUpdateRequired('1.2.0', '1.0.0'), isFalse);
      // нет данных — ограничений нет
      expect(isUpdateRequired('1.0.0', ''), isFalse);
      expect(isUpdateRequired('1.0.0', null), isFalse);
      expect(isUpdateRequired(null, '2.0.0'), isFalse);
      expect(isUpdateRequired('1.0.0', 'мусор'), isFalse);
    });

    test('updateStoreUrl: ссылка из конфига, иначе магазин по applicationId', () {
      expect(updateStoreUrl(platform: TargetPlatform.android, appId: 'kz.x', android: 'https://a'), 'https://a');
      expect(updateStoreUrl(platform: TargetPlatform.android, appId: 'kz.x'), contains('id=kz.x'));
      expect(updateStoreUrl(platform: TargetPlatform.iOS, appId: 'kz.x', ios: 'https://i'), 'https://i');
      expect(updateStoreUrl(platform: TargetPlatform.iOS, appId: 'kz.x'), contains('apple.com'));
    });
  });

  test('AppConfig: блок app и отсутствие блока', () {
    final c = AppConfig.fromJson({
      'app': {
        'min_version': '1.2.0',
        'min_staff_version': '1.1.0',
        'update_url': {'android': 'https://play', 'ios': 'https://ios'},
        'legal_version': '2026-10-11',
      },
    });
    expect(c.minVersion, '1.2.0');
    expect(c.minStaffVersion, '1.1.0');
    expect(c.updateUrlAndroid, 'https://play');
    expect(c.updateUrlIos, 'https://ios');
    expect(c.legalVersion, '2026-10-11');
    final empty = AppConfig.fromJson({});
    expect(empty.minVersion, '');
    expect(empty.legalVersion, '');
  });

  test('MeData: consent_ok в user или на верхнем уровне; поля нет — согласие есть', () {
    final a = MeData.fromJson({
      'user': {'id': 1, 'phone': '+7'},
      'profiles': [],
      'consent_ok': false,
      'legal_version': 'v2',
    });
    expect(a.user.consentOk, isFalse);
    expect(a.legalVersion, 'v2');
    final b = MeData.fromJson({
      'user': {'id': 1, 'phone': '+7', 'consent_ok': false},
      'profiles': [],
    });
    expect(b.user.consentOk, isFalse);
    final c = MeData.fromJson({
      'user': {'id': 1, 'phone': '+7'},
      'profiles': [],
    });
    expect(c.user.consentOk, isTrue);
  });

  test('legalUrl: казахский — параметр lang=kk', () {
    expect(legalUrl('privacy', 'ru'), endsWith('/legal/privacy'));
    expect(legalUrl('terms', 'kk'), endsWith('/legal/terms?lang=kk'));
  });

  testWidgets('экран обновления: заголовок, кнопка, назад не уходит', (tester) async {
    await tester.pumpWidget(_host(const UpdateScreen(url: 'https://play.google.com/store/apps/details?id=kz.baibekfighters.app')));
    await tester.pump();
    expect(find.text('ОБНОВИТЕ ПРИЛОЖЕНИЕ'), findsOneWidget);
    expect(find.text('Обновить'), findsOneWidget);
    final pop = tester.widget<PopScope>(find.byType(PopScope));
    expect(pop.canPop, isFalse);
  });

  testWidgets('экран обновления на казахском', (tester) async {
    await tester.pumpWidget(_host(const UpdateScreen(url: 'x'), lang: 'kk'));
    await tester.pump();
    expect(find.text('ҚОЛДАНБАНЫ ЖАҢАРТЫҢЫЗ'), findsOneWidget);
    expect(find.text('Жаңарту'), findsOneWidget);
  });

  testWidgets('роутер: версия ниже минимальной запирает на экране обновления', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(BaibekApp(deps: AppDeps.demo(latency: Duration.zero)));
    await _pumpSome(tester);
    expect(find.text('ВХОД'), findsOneWidget);
    final session = tester.element(find.byType(Scaffold).first).read<SessionController>();
    session.appVersion = '1.0.0';
    session.config = AppConfig.fromJson({
      'app': {'min_version': '1.1.0'},
    });
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    session.notifyListeners();
    await _pumpSome(tester);
    expect(find.text('ОБНОВИТЕ ПРИЛОЖЕНИЕ'), findsOneWidget);
    // версия догнала минимальную — экран закрывается
    session.appVersion = '1.1.0';
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    session.notifyListeners();
    await _pumpSome(tester);
    expect(find.text('ОБНОВИТЕ ПРИЛОЖЕНИЕ'), findsNothing);
    expect(find.text('ВХОД'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('экран входа: «Получить код» неактивна без галочки; фраза со ссылками на документы', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(BaibekApp(deps: AppDeps.demo(latency: Duration.zero)));
    await _pumpSome(tester);
    await tester.enterText(find.byType(TextField).first, '7001234567');
    await tester.pump();
    expect(find.textContaining('Пользовательское соглашение', findRichText: true), findsOneWidget);
    expect(find.textContaining('Политику конфиденциальности', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Получить код'));
    await _pumpSome(tester, 2);
    expect(find.text('ВВЕДИТЕ КОД'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('добавление ребёнка: без согласия родителя «Добавить» неактивна', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final deps = AppDeps.demo(latency: Duration.zero);
    await deps.auth.verifyOtp('+77011000001', '0000');
    await onboardClient(deps.repo, buyPlan: false);
    final session = SessionController(deps.auth, deps.repo);
    await session.boot();
    await tester.pumpWidget(MultiProvider(
      providers: [Provider.value(value: deps.repo), ChangeNotifierProvider.value(value: session)],
      child: _host(const Scaffold(body: SingleChildScrollView(child: AddChildSheet()))),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField).first, 'Малыш');
    await tester.pump();
    expect(find.byType(ConsentCheckbox), findsOneWidget);
    await tester.ensureVisible(find.text('Добавить'));
    await tester.tap(find.text('Добавить'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(session.profiles.where((p) => p.isChild), isEmpty);
    await tester.tap(find.byType(InkResponse).first);
    await tester.pump();
    await tester.ensureVisible(find.text('Добавить'));
    await tester.tap(find.text('Добавить'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(session.profiles.where((p) => p.isChild).length, 1);
    await tester.pumpWidget(const SizedBox());
    session.dispose();
  });
}
