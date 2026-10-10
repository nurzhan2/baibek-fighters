// s9 CMS: конфиг зала из админки — кэш на устройстве, версия/ETag, тема от акцента, тексты и фото-слоты.
import 'dart:convert';

import 'package:baibek_fighters/app.dart';
import 'package:baibek_fighters/controllers/session_controller.dart';
import 'package:baibek_fighters/core/theme/app_colors.dart';
import 'package:baibek_fighters/core/widgets/photo.dart';
import 'package:baibek_fighters/core/widgets/rich_doc.dart';
import 'package:baibek_fighters/data/demo_app_config.dart';
import 'package:baibek_fighters/data/demo_repositories.dart';
import 'package:baibek_fighters/data/repositories.dart';
import 'package:baibek_fighters/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _demo() => jsonDecode(kDemoAppConfig) as Map<String, dynamic>;

Map<String, dynamic> _red() {
  final j = _demo();
  j['version'] = 'red-1';
  j['brand'] = {
    'name': 'TIGER GYM',
    'logo_url': null,
    'accent': '#E10600',
    'palette': {'accent': '#E10600', 'grad_a': '#FF012D', 'grad_b': '#AE2D00', 'stroke': '#B31A2F', 'on_accent': '#FFFFFF', 'hero_top': '#500203', 'hero_mid': '#280C06'},
  };
  j['strings'] = {
    'loginTitle': {'ru': 'Заходи', 'kk': 'Кір'},
    'trialTitle': {'kk': 'Сынақ!'},
  };
  j['slots'] = {'login_hero': '/uploads/slots/x.webp'};
  return j;
}

/// Репозиторий, у которого «нет сети»: конфиг только из кэша.
class _Offline extends DemoGymRepository {
  _Offline(super.s);
  @override
  Future<ConfigFetch> appConfig({String? etag}) => Future.error(Exception('offline'));
}

void main() {
  setUp(() {
    AppColors.applyBrand(BrandPalette.lime);
    PhotoSlots.update(const {});
  });

  test('демо-конфиг: тот же формат, что /app/config; лайм по умолчанию', () async {
    SharedPreferences.setMockInitialValues({});
    final store = DemoStore(latency: Duration.zero);
    final session = SessionController(DemoAuthRepository(store), DemoGymRepository(store));
    await session.boot();
    expect(session.config.gymName, 'BAIBEK FIGHTERS');
    expect(session.config.aiEnabled, isTrue);
    expect(session.config.hours, hasLength(7));
    expect(session.config.raw.containsKey('belts'), isFalse); // поясов нет (11.10)
    expect(AppColors.palette, BrandPalette.lime);
    expect(AppColors.lime, const Color(0xFF51D33A));
    session.dispose();
  });

  test('смена бренда в админке: новая версия качается, та же — 304 без изменений', () async {
    SharedPreferences.setMockInitialValues({});
    final store = DemoStore(latency: Duration.zero);
    final session = SessionController(DemoAuthRepository(store), DemoGymRepository(store));
    var repaints = 0;
    session.onBrandChanged = () => repaints++;
    await session.boot();
    expect(await session.refreshConfig(), isFalse, reason: 'версия не менялась — тело не качаем');

    store.configJson = _red();
    expect(await session.refreshConfig(), isTrue);
    expect(session.config.gymName, 'TIGER GYM');
    expect(AppColors.lime, const Color(0xFFE10600));
    expect(AppColors.onLime, const Color(0xFFFFFFFF));
    expect(AppColors.limeGrad.colors.first, const Color(0xFFFF012D));
    expect(repaints, 1, reason: 'палитра поменялась после запуска — дерево перерисовывается');
    expect(PhotoSlots.urls.value['login_hero'], '/uploads/slots/x.webp');
    expect(session.config.text('loginTitle', 'ru'), 'Заходи');
    expect(session.config.text('trialTitle', 'ru'), isNull, reason: 'русского текста нет — строка из сборки');
    expect(session.config.text('trialTitle', 'kk'), 'Сынақ!');
    expect(await session.refreshConfig(), isFalse);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_config_etag'), '"red-1"');
    session.dispose();
  });

  test('без сети конфиг берётся из кэша на устройстве', () async {
    SharedPreferences.setMockInitialValues({'app_config_json': jsonEncode(_red()), 'app_config_etag': '"red-1"'});
    final store = DemoStore(latency: Duration.zero);
    final session = SessionController(DemoAuthRepository(store), _Offline(store));
    await session.boot();
    expect(session.config.gymName, 'TIGER GYM');
    expect(AppColors.lime, const Color(0xFFE10600));
    session.dispose();
  });

  test('битая палитра не ломает тему', () {
    final p = BrandPalette.fromJson({'accent': 'red', 'grad_a': '#12345'});
    expect(p.accent, BrandPalette.lime.accent);
    expect(p.gradA, BrandPalette.lime.gradA);
  });

  test('документы зала: казахский текст, если есть, иначе русский', () {
    final c = AppConfig.fromJson({
      'texts': {'rules_text': 'RU', 'rules_text_kk': '', 'about_text': 'A', 'about_text_kk': 'Ә'},
      'contacts': {'address': 'Алматы', 'address_kk': ''},
    });
    expect(c.doc('rules_text', 'kk'), 'RU');
    expect(c.doc('about_text', 'kk'), 'Ә');
    expect(c.addressFor('kk'), 'Алматы');
    expect(c.hours, isEmpty);
  });

  testWidgets('простая разметка текстов зала', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: RichDoc('# Правила\n- без **обуви**\n\nАбзац'))));
    expect(find.text('Правила'), findsOneWidget);
    expect(find.textContaining('обуви', findRichText: true), findsOneWidget);
    expect(find.text('Абзац', findRichText: true), findsOneWidget);
  });

  testWidgets('тексты из админки показываются на экране входа', (tester) async {
    await initializeDateFormatting('ru');
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final deps = AppDeps.demo(latency: Duration.zero);
    ((deps.repo as DemoGymRepository).s).configJson = _red();
    await tester.pumpWidget(BaibekApp(deps: deps));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('ЗАХОДИ'), findsOneWidget);
    expect(find.text('TIGER GYM'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
