// s18: скриншоты новых экранов в docs/screens/s18/ (рендерит Flutter с настоящими шрифтами, как final_screens_test).
// В обычном `flutter test` пропускается; запуск:
//   flutter test --dart-define=SHOTS=true test/s18_screens_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:baibek_fighters/app.dart';
import 'package:baibek_fighters/core/format.dart';
import 'package:baibek_fighters/data/demo_ai_repository.dart';
import 'package:baibek_fighters/data/demo_repositories.dart';
import 'package:baibek_fighters/data/net_status.dart';
import 'package:baibek_fighters/features/gifts/gift_screens.dart';
import 'package:baibek_fighters/features/home/home_cards.dart';
import 'package:baibek_fighters/models/client_features.dart';
import 'package:baibek_fighters/staff/demo_repository.dart';
import 'package:baibek_fighters/staff/staff_app.dart';
import 'package:baibek_fighters/staff/controllers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/demo_client.dart';

const _enabled = bool.fromEnvironment('SHOTS');
final _out = Directory('../docs/screens/s18');

class _Writer extends GoldenFileComparator {
  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final f = File('${_out.path}/${golden.path}');
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync(imageBytes);
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) => compare(imageBytes, golden);
}

Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final l = FontLoader(family);
    for (final f in files) {
      l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await l.load();
  }

  final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map<String, dynamic>;
  final p = (cfg['packages'] as List).cast<Map<String, dynamic>>().firstWhere((e) => e['name'] == 'iconsax_flutter');
  await load('Inter', ['assets/fonts/Inter.ttf']);
  await load('Oswald', ['assets/fonts/Oswald.ttf']);
  await load('packages/iconsax_flutter/FlutterIconsax', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/fonts/FlutterIconsax.ttf']);
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  for (final (family, file) in [('MaterialIcons', 'materialicons-regular.otf'), ('Roboto', 'roboto-regular.ttf')]) {
    final f = File('$flutterRoot/bin/cache/artifacts/material_fonts/$file');
    if (f.existsSync()) await load(family, [f.path]);
  }
}

Future<void> _settle(WidgetTester t, {int frames = 10}) async {
  for (var i = 0; i < frames; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _shot(WidgetTester t, String path) async {
  for (var wave = 0; wave < 2; wave++) {
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate().toList()) {
        try {
          await precacheImage((e.widget as Image).image, e).timeout(const Duration(seconds: 15));
        } catch (_) {}
      }
    });
    await t.pump(const Duration(milliseconds: 300));
  }
  await expectLater(find.byKey(const ValueKey('shot-root')), matchesGoldenFile(path));
}

void _view(WidgetTester t, {Size size = const Size(430, 932), double scale = 1}) {
  final old = FlutterError.onError;
  FlutterError.onError = (d) {
    if (d.exception is MissingPluginException || d.exception is PlatformException) return;
    old?.call(d);
  };
  addTearDown(() => FlutterError.onError = old);
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    t.view.reset();
    t.platformDispatcher.clearAllTestValues();
  });
}

void _mockPlugins() {
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  for (final ch in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers', 'github.com/aaassseee/screen_brightness', 'vibration']) {
    m.setMockMethodCallHandler(MethodChannel(ch), (_) async => null);
  }
  const pigeon = StandardMessageCodec();
  for (final ch in ['toggle', 'isEnabled']) {
    m.setMockMessageHandler('dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.$ch', (_) async => pigeon.encodeMessage(<Object?>[ch == 'isEnabled' ? false : null]));
  }
}

Widget _root(Widget app) => RepaintBoundary(key: const ValueKey('shot-root'), child: app);

GoRouter _router(WidgetTester t) => GoRouter.of(t.element(find.byType(Scaffold).first));

/// Только для витрины: доска результатов как после того, как тренер внёс турнир в админке
/// (в демо-сборке результатов нет — без выдуманных людей; эти данные живут лишь в этом тесте).
class _ResultsRepo extends DemoGymRepository {
  _ResultsRepo(super.s);

  @override
  Future<ResultsBoard> results() async => ResultsBoard(items: [
        TournamentResult(id: 1, tournamentId: 9, tournament: 'Кубок города по боксу', tournamentKk: 'Бокстан қала кубогы', date: isoDate(DateTime.now()), city: 'Алматы', fighter: 'Тест К.', profileId: 1, place: 1, category: 'до 75 кг', me: true),
        const TournamentResult(id: 2, tournamentId: 9, tournament: 'Кубок города по боксу', tournamentKk: 'Бокстан қала кубогы', date: '2026-10-04', city: 'Алматы', fighter: 'Боец Б.', place: 2, category: 'до 63 кг'),
        const TournamentResult(id: 3, tournamentId: 9, tournament: 'Кубок города по боксу', tournamentKk: 'Бокстан қала кубогы', date: '2026-10-04', city: 'Алматы', fighter: 'Боец В.', place: 3, category: 'юниоры, до 57 кг'),
        const TournamentResult(id: 4, tournamentId: 9, tournament: 'Кубок города по боксу', tournamentKk: 'Бокстан қала кубогы', date: '2026-10-04', city: 'Алматы', fighter: 'Боец Г.', place: 0, category: 'до 81 кг'),
      ], medalTable: const [
        MedalRow(fighter: 'Тест К.', gold: 1, me: true),
        MedalRow(fighter: 'Боец Б.', silver: 1),
        MedalRow(fighter: 'Боец В.', bronze: 1),
      ]);

  @override
  Future<Medals> medals(int profileId) async => const Medals(gold: 1, tournaments: 1);
}

Future<(AppDeps, DemoGymRepository)> _client({String lang = 'ru', bool results = false}) async {
  final store = DemoStore(latency: Duration.zero)..ratingDelay = Duration.zero;
  final repo = results ? _ResultsRepo(store) : DemoGymRepository(store);
  final deps = AppDeps(auth: DemoAuthRepository(store), repo: repo, ai: DemoAiRepository(store), net: NetStatus());
  await deps.auth.verifyOtp('+77011000001', '0000');
  final today = almatyToday();
  await onboardClient(repo);
  await repo.updateProfile((await repo.me()).profiles.first, {'birth_date': isoDate(DateTime(1995, today.month, today.day))});
  final kid = await repo.addChild({'name': 'Алихан', 'birth_date': '2016-03-01', 'section_ids': [6]});
  await repo.pay(16, kid.id);
  await repo.simulateScan(kid.id);
  await repo.simulateScan(1);
  await repo.patchMe(lang: lang);
  return (deps, repo);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
    if (_enabled) {
      _mockPlugins();
      await _loadFonts();
      goldenFileComparator = _Writer();
    }
  });

  for (final lang in ['ru', 'kk']) {
    testWidgets('s18 клиент $lang', (t) async {
      SharedPreferences.setMockInitialValues({'lang': lang});
      _view(t);
      final (deps, repo) = await _client(lang: lang);
      await t.pumpWidget(_root(BaibekApp(deps: deps)));
      await _settle(t);
      await _shot(t, '$lang-01-home-birthday-switcher.png');
      await t.scrollUntilVisible(find.byType(RateCard), 250, scrollable: find.byType(Scrollable).first);
      await t.drag(find.byType(Scrollable).first, const Offset(0, -120));
      await _settle(t, frames: 4);
      await _shot(t, '$lang-02-home-rate-card.png');
      await t.tap(find.descendant(of: find.byType(RateCard), matching: find.byIcon(Icons.star_outline_rounded)).last);
      await _settle(t, frames: 4);
      await t.ensureVisible(find.byType(RateCard));
      await _settle(t, frames: 2);
      await _shot(t, '$lang-03-home-rate-stars.png');

      _router(t).go('/competitions');
      await _settle(t);
      await _shot(t, '$lang-04-competitions.png');
      await t.tap(find.textContaining(lang == 'ru' ? 'Открытый турнир' : 'ашық турнирі'));
      await _settle(t);
      await _shot(t, '$lang-05-tournament-sheet.png');
      await t.tap(find.text(lang == 'ru' ? 'Я участвую' : 'Мен қатысамын'));
      await _settle(t);
      await _shot(t, '$lang-06-tournament-applied.png');
      Navigator.of(t.element(find.byType(BottomSheet)), rootNavigator: true).pop();
      await _settle(t);
      await t.tap(find.text(lang == 'ru' ? 'Результаты' : 'Нәтижелер'));
      await _settle(t);
      await _shot(t, '$lang-07-results-empty.png');

      _router(t).go('/family');
      await _settle(t);
      await _shot(t, '$lang-08-family.png');

      _router(t).go('/plans');
      await _settle(t);
      await _shot(t, '$lang-09-plans-gift.png');

      _router(t).go('/checkout/11');
      await _settle(t);
      await t.tap(find.text(lang == 'ru' ? 'Есть промокод?' : 'Промокод бар ма?'));
      await _settle(t, frames: 3);
      await t.enterText(find.byType(TextField).last, 'BAIBEK10');
      await t.tap(find.text(lang == 'ru' ? 'Применить' : 'Қолдану'));
      FocusManager.instance.primaryFocus?.unfocus();
      await _settle(t);
      await _shot(t, '$lang-10-checkout-promo.png');

      _router(t).go('/gift/buy/12');
      await _settle(t);
      await t.enterText(find.byType(TextField).at(0), lang == 'ru' ? 'Данияр' : 'Данияр');
      await t.enterText(find.byType(TextField).at(1), '7001112233');
      await t.enterText(find.byType(TextField).at(2), lang == 'ru' ? 'С днём рождения! Ждём тебя на тренировке' : 'Туған күніңмен! Жаттығуда күтеміз');
      FocusManager.instance.primaryFocus?.unfocus();
      await _settle(t);
      await _shot(t, '$lang-11-gift-buy.png');
      await t.tap(find.textContaining(formatMoney(20000)).last); // «Оплатить 20 000 ₸» внизу экрана
      await _settle(t, frames: 12);
      await _shot(t, '$lang-12-gift-ready.png');

      _router(t).go('/gifts');
      await _settle(t);
      await _shot(t, '$lang-13-gifts.png');
      final code = (await repo.gifts()).sent.first.code;
      showRedeemSheet(t.element(find.byType(GiftsScreen)), code: code);
      await _settle(t, frames: 12);
      await _shot(t, '$lang-14-redeem-preview.png');

      await t.pumpWidget(const SizedBox());
      await t.pump();
    }, skip: !_enabled);
  }

  testWidgets('s18 результаты (витрина с данными из админки)', (t) async {
    SharedPreferences.setMockInitialValues({'lang': 'ru'});
    _view(t);
    final (deps, _) = await _client(results: true);
    await t.pumpWidget(_root(BaibekApp(deps: deps)));
    await _settle(t);
    _router(t).go('/competitions?tab=results');
    await _settle(t);
    await _shot(t, 'ru-15-results-board.png');
    _router(t).go('/achievements');
    await _settle(t);
    await _shot(t, 'ru-16-achievements-medals.png');
    await t.pumpWidget(const SizedBox());
    await t.pump();
  }, skip: !_enabled);

  testWidgets('s18 семья: 360 px, kk, шрифт 130 %', (t) async {
    SharedPreferences.setMockInitialValues({'lang': 'kk'});
    _view(t, size: const Size(360, 640), scale: 1.3);
    final (deps, _) = await _client(lang: 'kk');
    await t.pumpWidget(_root(BaibekApp(deps: deps)));
    await _settle(t);
    _router(t).go('/family');
    await _settle(t);
    await _shot(t, 'kk-17-family-360-font130.png');
    await t.pumpWidget(const SizedBox());
    await t.pump();
  }, skip: !_enabled);

  testWidgets('s18 Staff: продажа с промокодом и чек', (t) async {
    SharedPreferences.setMockInitialValues({'staff_lang': 'ru'});
    _view(t);
    final deps = StaffDeps.demo(latency: Duration.zero, feedback: SilentScanFeedback.new, camera: false);
    final repo = deps.repo as DemoStaffRepository;
    await repo.login('admin', 'x');
    await t.pumpWidget(_root(StaffApp(deps: deps)));
    await _settle(t);
    final client = (await repo.searchClients('Демо-клиент')).first;
    _router(t).push('/sell', extra: client);
    await _settle(t);
    await t.ensureVisible(find.textContaining('12 занятий').last);
    await _settle(t, frames: 2);
    await t.tap(find.textContaining('12 занятий').last);
    await _settle(t, frames: 3);
    await t.scrollUntilVisible(find.text('Применить'), 200, scrollable: find.byType(Scrollable).first);
    await t.enterText(find.byType(TextField).at(t.widgetList(find.byType(TextField)).length - 2), 'BAIBEK10');
    await t.tap(find.text('Применить'));
    FocusManager.instance.primaryFocus?.unfocus();
    await _settle(t);
    await _shot(t, 'staff-01-sale-promo.png');
    await t.pumpWidget(const SizedBox());
    await t.pump();
  }, skip: !_enabled);
}
