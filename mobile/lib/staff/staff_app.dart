import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../core/app_version.dart';
import '../core/errors.dart';
import '../core/config.dart';
import '../core/motion.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/floating_tab_bar.dart';
import '../core/widgets/net_banner.dart';
import '../core/widgets/photo.dart';
import '../data/api_client.dart';
import '../data/demo_app_config.dart';
import '../data/net_status.dart';
import '../features/update/update_screen.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import 'controllers.dart';
import 'demo_repository.dart';
import 'models.dart';
import 'repository.dart';
import 'screens/client_screens.dart';
import 'screens/groups_screens.dart';
import 'screens/login_screen.dart';
import 'screens/more_screen.dart';
import 'screens/sale_screens.dart';
import 'screens/scanner_screen.dart';
import 'screens/today_screen.dart';

/// Зависимости Baibek Staff: боевые (API) или демо. [feedback] подменяется в тестах (без звука и вибрации).
class StaffDeps {
  final StaffRepository repo;
  final ApiClient? api;
  final ScanFeedback Function() feedback;
  final bool demo;

  /// false — без камеры (тесты): рамка-заглушка, отметка кнопками демо или вручную
  final bool camera;

  /// Связь для баннера «нет интернета / сервер недоступен» (кэша у Staff нет: сотруднику нужны только свежие данные).
  final NetStatus net;

  StaffDeps({required this.repo, this.api, ScanFeedback Function()? feedback, this.demo = false, this.camera = true, NetStatus? net})
      : feedback = feedback ?? DeviceScanFeedback.new,
        net = net ?? api?.net ?? NetStatus();

  factory StaffDeps.create() {
    if (kDemoMode) return StaffDeps.demo(net: demoNetStatus());
    final net = NetStatus(internetProbe: defaultInternetProbe);
    final api = ApiClient(SecureTokenStore(prefix: 'staff_'), refreshPath: '/staff/auth/refresh', net: net);
    net.ping = api.ping;
    return StaffDeps(repo: ApiStaffRepository(api), api: api);
  }

  factory StaffDeps.demo({Duration latency = const Duration(milliseconds: 250), ScanFeedback Function()? feedback, bool camera = true, NetStatus? net}) =>
      StaffDeps(repo: DemoStaffRepository(latency: latency), feedback: feedback, demo: true, camera: camera, net: net);
}

/// Цвета зала: тот же акцент, что у клиентского приложения (`/app/config` → brand.palette, s9).
Future<AppConfig?> applyGymBrand(ApiClient? api) async {
  try {
    Map<String, dynamic>? doc;
    if (api == null) {
      doc = jsonDecode(kDemoAppConfig) as Map<String, dynamic>;
    } else {
      doc = (await api.getIfChanged('/app/config', null)).$1;
    }
    if (doc == null) return null;
    final cfg = AppConfig.fromJson(doc);
    AppColors.applyBrand(BrandPalette.fromJson(cfg.palette));
    PhotoSlots.update(cfg.slots);
    return cfg;
  } catch (_) {
    // нет сети — остаёмся в фирменном лайме по умолчанию
    return null;
  }
}

/// Принудительное обновление Staff: версия ниже `app.min_staff_version`. Нет сети/поля — ограничений нет.
class UpdateGate extends ChangeNotifier {
  bool required = false;
  String url = '';

  void apply(bool value, String storeUrl) {
    if (required == value && url == storeUrl) return;
    required = value;
    url = storeUrl;
    notifyListeners();
  }

  /// Сверяет установленную версию с конфигом; в демо и без сервера ничего не блокирует.
  Future<void> check(AppConfig? cfg, {String Function()? versionProvider}) async {
    if (cfg == null || kDemoMode || cfg.minStaffVersion.isEmpty) return;
    try {
      final v = versionProvider != null ? versionProvider() : (await PackageInfo.fromPlatform()).version;
      apply(
        isUpdateRequired(v, cfg.minStaffVersion),
        updateStoreUrl(platform: defaultTargetPlatform, appId: 'kz.baibekfighters.staff', android: cfg.updateUrlAndroid, ios: cfg.updateUrlIos),
      );
    } catch (_) {
      // версию не узнать — не блокируем
    }
  }
}

class StaffApp extends StatefulWidget {
  final StaffDeps deps;
  const StaffApp({super.key, required this.deps});

  @override
  State<StaffApp> createState() => _StaffAppState();
}

class _StaffAppState extends State<StaffApp> {
  late final StaffSession _session = StaffSession(widget.deps.repo);
  final UpdateGate _gate = UpdateGate();
  late final GoRouter _router = buildStaffRouter(_session, gate: _gate);

  @override
  void initState() {
    super.initState();
    widget.deps.api?.onSessionExpired = _session.sessionExpired;
    _session.boot();
    applyGymBrand(widget.deps.api).then((cfg) async {
      if (!mounted) return;
      setState(() {});
      await _gate.check(cfg);
    });
  }

  @override
  void dispose() {
    _router.dispose();
    _gate.dispose();
    widget.deps.net.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<StaffDeps>.value(value: widget.deps),
        Provider<StaffRepository>.value(value: widget.deps.repo),
        ChangeNotifierProvider<StaffSession>.value(value: _session),
      ],
      // корень пересобирается только при смене языка
      child: Selector<StaffSession, String>(
        selector: (_, s) => s.lang,
        builder: (context, lang, _) => MaterialApp.router(
          title: 'Baibek Staff',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          locale: Locale(lang),
          supportedLocales: const [Locale('ru'), Locale('kk')],
          localizationsDelegates: const [S.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
          routerConfig: _router,
          builder: (context, child) => NetBanner(status: widget.deps.net, child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}

CustomTransitionPage<void> _page(GoRouterState state, Widget child) => CustomTransitionPage<void>(
      // ключ страницы — по полному адресу: /client/3 → /client/6 должно открыть новую карточку, а не обновить старую
      key: ValueKey(state.uri.toString()),
      child: child,
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      transitionsBuilder: (context, a, _, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        if (reduceMotion(context)) return FadeTransition(opacity: c, child: child);
        return FadeTransition(opacity: c, child: SlideTransition(position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(c), child: child));
      },
    );

GoRouter buildStaffRouter(StaffSession session, {UpdateGate? gate}) {
  return GoRouter(
    initialLocation: '/today',
    refreshListenable: gate == null ? session : Listenable.merge([session, gate]),
    redirect: (context, state) {
      final path = state.uri.path;
      // версия ниже минимальной: только экран обновления, назад не уйти
      if (gate != null && gate.required) return path == '/update' ? null : '/update';
      if (path == '/update') return '/splash';
      switch (session.status) {
        case StaffStatus.unknown:
          return path == '/splash' ? null : '/splash';
        case StaffStatus.loggedOut:
          return path == '/login' ? null : '/login';
        case StaffStatus.ready:
          return (path == '/login' || path == '/splash') ? '/today' : null;
      }
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const Scaffold(backgroundColor: AppColors.bg)),
      GoRoute(path: '/update', pageBuilder: (_, s) => _page(s, UpdateScreen(url: gate?.url ?? ''))),
      GoRoute(path: '/login', pageBuilder: (_, s) => _page(s, const StaffLoginScreen())),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => StaffShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/today', builder: (_, _) => const TodayScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/groups', builder: (_, _) => const GroupsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/clients', builder: (_, _) => const ClientsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/more', builder: (_, _) => const MoreScreen())]),
        ],
      ),
      GoRoute(path: '/scan', pageBuilder: (_, s) => _page(s, const ScannerScreen())),
      GoRoute(path: '/client/:id', pageBuilder: (_, s) => _page(s, ClientCardScreen(key: ValueKey('client-${s.pathParameters['id']}'), id: int.parse(s.pathParameters['id']!)))),
      GoRoute(path: '/checkin/:id', pageBuilder: (_, s) => _page(s, ManualCheckinScreen(key: ValueKey('checkin-${s.pathParameters['id']}'), profileId: int.parse(s.pathParameters['id']!)))),
      GoRoute(path: '/group/:slot', pageBuilder: (_, s) => _page(s, RosterScreen(key: ValueKey('group-${s.pathParameters['slot']}'), slotId: int.parse(s.pathParameters['slot']!)))),
      GoRoute(path: '/sell', pageBuilder: (_, s) => _page(s, SaleScreen(client: s.extra as StaffClient?))),
      // чек открывается только после продажи (данные в extra); прямой переход или восстановление вкладки — на «Сегодня»
      GoRoute(
        path: '/receipt',
        redirect: (_, s) => s.extra is Receipt ? null : '/today',
        pageBuilder: (_, s) => _page(s, ReceiptScreen(receipt: s.extra! as Receipt)),
      ),
    ],
  );
}

/// Плавающий таб-бар (как у клиентского приложения, s9): Сегодня · Группы · Клиенты · Профиль + круглая кнопка «Сканер».
class StaffShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const StaffShell({super.key, required this.shell});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final canScan = context.select<StaffSession, bool>((c) => c.can(Perm.scan));
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: FloatingTabBar(
        items: [
          FloatingTabItem(icon: Iconsax.home_2_copy, label: s.stNavToday),
          FloatingTabItem(icon: Iconsax.people_copy, label: s.stNavGroups),
          FloatingTabItem(icon: Iconsax.user_search_copy, label: s.stNavClients),
          FloatingTabItem(icon: Iconsax.profile_circle_copy, label: s.stNavMore),
        ],
        current: shell.currentIndex,
        onSelect: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        onQr: canScan ? () => context.push('/scan') : () => showSnack(context, s.stForbidden, error: true), // не «мёртвая» кнопка (s19)
        qrLabel: s.stNavScan,
      ),
    );
  }
}
