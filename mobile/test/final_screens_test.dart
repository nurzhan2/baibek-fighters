// s14: скриншоты всех экранов клиента и Baibek Staff для docs/screens/final/ — 360×640 и 430×932, ru и kk,
// крупный шрифт, плюс состояния (загрузка, пусто, ошибка, нет сети). Рендерит сам Flutter с настоящими шрифтами.
// В обычном `flutter test` пропускается; запуск:
//   flutter test --dart-define=SHOTS=true test/final_screens_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:baibek_fighters/app.dart';
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/data/demo_ai_repository.dart';
import 'package:baibek_fighters/data/demo_repositories.dart';
import 'package:baibek_fighters/data/net_status.dart';
import 'package:baibek_fighters/models/models.dart';
import 'package:baibek_fighters/staff/controllers.dart';
import 'package:baibek_fighters/staff/demo_repository.dart';
import 'package:baibek_fighters/staff/staff_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/demo_client.dart';

const _enabled = bool.fromEnvironment('SHOTS');
final _out = Directory('../docs/screens/final/app');

/// Компаратор «золотых» файлов, который просто сохраняет кадр (сравнивать не с чем — это витрина).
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
  String pkg(String name) {
    final p = (cfg['packages'] as List).cast<Map<String, dynamic>>().firstWhere((e) => e['name'] == name);
    return Uri.parse(p['rootUri'] as String).toFilePath();
  }

  await load('Inter', ['assets/fonts/Inter.ttf']);
  await load('Oswald', ['assets/fonts/Oswald.ttf']);
  await load('packages/iconsax_flutter/FlutterIconsax', ['${pkg('iconsax_flutter')}/fonts/FlutterIconsax.ttf']);
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.path;
  final mi = File('$flutterRoot/bin/cache/artifacts/material_fonts/materialicons-regular.otf');
  if (mi.existsSync()) await load('MaterialIcons', [mi.path]);
  // Roboto — запасной шрифт Material, чтобы ни один текст не ушёл в «квадратики» Ahem
  final roboto = File('$flutterRoot/bin/cache/artifacts/material_fonts/roboto-regular.ttf');
  if (roboto.existsSync()) await load('Roboto', [roboto.path]);
}

Future<void> _settle(WidgetTester t, {int frames = 8}) async {
  for (var i = 0; i < frames; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

/// Дождаться декодирования всех картинок на экране (в тестах оно идёт только в runAsync).
Future<void> _images(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate().toList()) {
      final w = e.widget as Image;
      try {
        await precacheImage(w.image, e).timeout(const Duration(seconds: 15));
      } catch (_) {}
    }
  });
  await t.pump(const Duration(milliseconds: 300));
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> _shot(WidgetTester t, String path) async {
  // две волны: после первой декодировки появляются новые картинки (фото вместо заглушек)
  await _images(t);
  await _images(t);
  await expectLater(find.byKey(const ValueKey('shot-root')), matchesGoldenFile(path));
}

void _view(WidgetTester t, Size size, double scale) {
  // у плагинов звука динамические каналы событий (id плеера) — их не замокать; ошибки платформы витрине не важны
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

/// Демо-репозиторий с управляемыми сбоями — для экранов «ошибка» и «загрузка».
class _FlakyRepo extends DemoGymRepository {
  _FlakyRepo(super.s);
  bool fail = false;
  Duration delay = Duration.zero;

  Future<void> _gate() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (fail) throw const ApiException(0, 'network', 'offline');
  }

  @override
  Future<HomeData> home(int profileId) async {
    await _gate();
    return super.home(profileId);
  }

  @override
  Future<List<ScheduleItem>> schedule({required String from, required String to, int? sectionId, int? trainerId, int? profileId}) async {
    await _gate();
    return super.schedule(from: from, to: to, sectionId: sectionId, trainerId: trainerId, profileId: profileId);
  }

  @override
  Future<List<Membership>> memberships(int profileId) async {
    await _gate();
    return super.memberships(profileId);
  }

  @override
  Future<List<Plan>> plans({int? sectionId}) async {
    await _gate();
    return super.plans(sectionId: sectionId);
  }

  @override
  Future<({int unread, List<AppNotification> items})> notifications({int limit = 50, int offset = 0}) async {
    await _gate();
    return super.notifications(limit: limit, offset: offset);
  }

  @override
  Future<List<Achievement>> achievements(int profileId) async {
    await _gate();
    return super.achievements(profileId);
  }

  @override
  Future<WeightData> weight(int profileId) async {
    await _gate();
    return super.weight(profileId);
  }

  @override
  Future<AttendancePage> attendances(int profileId, {int limit = 50, int offset = 0}) async {
    await _gate();
    return super.attendances(profileId, limit: limit, offset: offset);
  }
}

const _clientRoutes = <String, String>{
  '01-home': '/home',
  '02-schedule': '/schedule',
  '03-qr': '/qr',
  '04-assistant': '/assistant',
  '05-progress': '/progress',
  '06-plans': '/plans',
  '08-memberships': '/memberships',
  '10-history': '/history',
  '11-notifications': '/notifications',
  '12-achievements': '/achievements',
  '13-timer': '/timer',
  '14-trainers': '/trainers',
  '15-trial': '/trial',
  '16-referral': '/referral',
  '17-profile': '/profile',
  '18-children': '/children',
  '19-edit-profile': '/edit-profile/1',
  '20-about': '/about',
  '21-doc-rules': '/doc/rules',
  '22-paywall': '/ai/paywall',
};

Future<(AppDeps, _FlakyRepo, NetStatus)> _client({bool populated = true, String lang = 'ru'}) async {
  final store = DemoStore(latency: Duration.zero);
  final repo = _FlakyRepo(store);
  final net = NetStatus();
  final deps = AppDeps(auth: DemoAuthRepository(store), repo: repo, ai: DemoAiRepository(store), net: net);
  await deps.auth.verifyOtp('+77011000001', '0000');
  if (populated) {
    await onboardClient(repo);
    await repo.simulateScan(1);
  } else {
    await repo.onboarding({});
  }
  await repo.patchMe(lang: lang); // язык профиля на «сервере» главнее сохранённого на устройстве
  return (deps, repo, net);
}

/// Лист «Оцените тренировку» после демо-посещения: снимаем его отдельно и закрываем, чтобы не закрывал экраны.
Future<void> _closeSheets(WidgetTester t, String shotPath) async {
  final sheet = find.byType(BottomSheet);
  if (sheet.evaluate().isEmpty) return;
  await _shot(t, shotPath);
  Navigator.of(t.element(sheet.first), rootNavigator: true).pop();
  await _settle(t);
}

/// Плагины без платформы в тестах (звук таймера, экран не гаснет на QR, яркость) — отвечаем «ок».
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

void _go(WidgetTester t, String route) => GoRouter.of(t.element(find.byType(Scaffold).first)).go(route);

Widget _root(Widget app) => RepaintBoundary(key: const ValueKey('shot-root'), child: app);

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

  const configs = [
    ('360x640-ru', Size(360, 640), 'ru', 1.0),
    ('430x932-ru', Size(430, 932), 'ru', 1.0),
    ('360x640-kk', Size(360, 640), 'kk', 1.0),
    ('430x932-kk-font130', Size(430, 932), 'kk', 1.3),
    ('360x640-ru-font130', Size(360, 640), 'ru', 1.3),
  ];

  for (final (name, size, lang, scale) in configs) {
    testWidgets('клиент $name', (t) async {
      SharedPreferences.setMockInitialValues({'lang': lang});
      _view(t, size, scale);
      final (deps, repo, _) = await _client(lang: lang);
      await t.pumpWidget(_root(BaibekApp(deps: deps)));
      await _settle(t);
      await _closeSheets(t, '$name/00-rating-sheet.png');
      final plans = await repo.plans();
      final mems = await repo.memberships(1);
      final routes = {
        ..._clientRoutes,
        '07-checkout': '/checkout/${plans.first.id}',
        if (mems.isNotEmpty) '09-membership-detail': '/memberships/${mems.first.id}',
      };
      for (final e in (routes.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))) {
        _go(t, e.value);
        await _settle(t, frames: 14);
        await _shot(t, '$name/${e.key}.png');
      }
      await t.pumpWidget(const SizedBox());
      await t.pump();
    }, skip: !_enabled);
  }

  testWidgets('клиент: вход и онбординг', (t) async {
    SharedPreferences.setMockInitialValues({'lang': 'ru'});
    _view(t, const Size(430, 932), 1.0);
    final deps = AppDeps.demo(latency: Duration.zero);
    await t.pumpWidget(_root(BaibekApp(deps: deps)));
    await _settle(t);
    await _shot(t, 'states/00-login.png');
    await t.pumpWidget(const SizedBox());
    await t.pump();
    // новый номер → онбординг (новые зависимости: поток покупок слушается один раз на экземпляр)
    final deps2 = AppDeps.demo(latency: Duration.zero);
    await deps2.auth.verifyOtp('+77011000002', '0000');
    await t.pumpWidget(_root(BaibekApp(deps: deps2)));
    await _settle(t);
    await _shot(t, 'states/00-onboarding.png');
    await t.pumpWidget(const SizedBox());
    await t.pump();
  }, skip: !_enabled);

  testWidgets('клиент: состояния — пусто, загрузка, ошибка, нет сети', (t) async {
    SharedPreferences.setMockInitialValues({'lang': 'ru'});
    _view(t, const Size(430, 932), 1.0);

    // пустой клиент (онбординг пропущен)
    var (deps, repo, net) = await _client(populated: false);
    await t.pumpWidget(_root(BaibekApp(deps: deps)));
    await _settle(t);
    for (final e in const {'01-home': '/home', '08-memberships': '/memberships', '10-history': '/history', '11-notifications': '/notifications', '05-progress': '/progress', '18-children': '/children'}.entries) {
      _go(t, e.value);
      await _settle(t);
      await _shot(t, 'states/empty-${e.key}.png');
    }
    await t.pumpWidget(const SizedBox());
    await t.pump();

    // ошибка с «Повторить» (сеть пропала до первой загрузки)
    (deps, repo, net) = await _client();
    repo.fail = true;
    await t.pumpWidget(_root(BaibekApp(deps: deps)));
    await _settle(t);
    await _closeSheets(t, 'states/rating-sheet.png');
    for (final e in const {'01-home': '/home', '02-schedule': '/schedule', '06-plans': '/plans', '08-memberships': '/memberships', '11-notifications': '/notifications', '12-achievements': '/achievements'}.entries) {
      _go(t, e.value);
      await _settle(t);
      await _shot(t, 'states/error-${e.key}.png');
    }
    // баннеры связи
    net.forceForDemo(NetState.offline);
    _go(t, '/home');
    await _settle(t);
    await _shot(t, 'states/offline-banner.png');
    net.forceForDemo(NetState.serverDown);
    await _settle(t);
    await _shot(t, 'states/server-down-banner.png');
    await t.pumpWidget(const SizedBox());
    await t.pump();
  }, skip: !_enabled);

  testWidgets('клиент: загрузка (скелетоны)', (t) async {
    SharedPreferences.setMockInitialValues({'lang': 'ru'});
    _view(t, const Size(430, 932), 1.0);
    // ответ сервера «висит»
    final (deps, repo, _) = await _client();
    repo.delay = const Duration(seconds: 30);
    await t.pumpWidget(_root(BaibekApp(deps: deps)));
    await _settle(t, frames: 4);
    for (final e in const {'01-home': '/home', '02-schedule': '/schedule', '08-memberships': '/memberships', '11-notifications': '/notifications'}.entries) {
      _go(t, e.value);
      await _settle(t, frames: 3);
      await _shot(t, 'states/loading-${e.key}.png');
    }
    repo.delay = Duration.zero;
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(seconds: 10));
    }
    await t.pumpWidget(const SizedBox());
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(seconds: 10));
    }
  }, skip: !_enabled);

  for (final (name, size, lang, scale) in configs) {
    for (final login in const ['admin', 'trainer1']) {
      testWidgets('staff $login $name', (t) async {
        SharedPreferences.setMockInitialValues({'staff_lang': lang});
        _view(t, size, scale);
        final deps = StaffDeps.demo(latency: Duration.zero, feedback: SilentScanFeedback.new, camera: false);
        final repo = deps.repo as DemoStaffRepository;
        await repo.login(login, 'x');
        await t.pumpWidget(_root(StaffApp(deps: deps)));
        await _settle(t);
        final classes = await repo.classes();
        final who = login == 'admin' ? 'admin' : 'trainer';
        final routes = <String, String>{
          '01-today': '/today',
          '02-groups': '/groups',
          '03-clients': '/clients',
          '04-more': '/more',
          '05-scan': '/scan',
          '06-client': '/client/1',
          '07-client-child': '/client/3',
          if (login == 'admin') '08-sell': '/sell',
          if (classes.focusSlotId != null) '09-group': '/group/${classes.focusSlotId}',
        };
        for (final e in routes.entries) {
          GoRouter.of(t.element(find.byType(Scaffold).first)).go(e.value);
          await _settle(t);
          await _shot(t, 'staff-$name/$who-${e.key}.png');
        }
        await t.pumpWidget(const SizedBox());
        await t.pump();
      }, skip: !_enabled || (login == 'trainer1' && name != '430x932-ru'));
    }
  }
}
