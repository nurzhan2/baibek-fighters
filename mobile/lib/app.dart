import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'controllers/ai_controller.dart';
import 'controllers/club_controller.dart';
import 'controllers/gamification_controller.dart';
import 'controllers/home_controller.dart';
import 'controllers/extras_controller.dart';
import 'controllers/membership_controller.dart';
import 'controllers/notifications_controller.dart';
import 'controllers/progress_controller.dart';
import 'controllers/subscription_controller.dart';
import 'controllers/schedule_controller.dart';
import 'controllers/session_controller.dart';
import 'core/config.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/net_banner.dart';
import 'data/ai_repository.dart';
import 'data/api_client.dart';
import 'data/api_repositories.dart';
import 'data/demo_ai_repository.dart';
import 'data/iap_service.dart';
import 'data/net_status.dart';
import 'data/store_iap_service.dart';
import 'data/demo_repositories.dart';
import 'data/push_service.dart';
import 'data/repositories.dart';
import 'l10n/app_localizations.dart';
import 'router.dart';

/// Зависимости приложения: боевые (API) или демо (моки). Собираются в одном месте — удобно подменять в тестах.
class AppDeps {
  final AuthRepository auth;
  final GymRepository repo;
  final AiRepository ai;
  final ApiClient? api;
  final PushService push;

  /// Магазин подписок: боевой — `in_app_purchase`, демо — локальная имитация покупки.
  final IapService iap;

  /// Связь с сервером для баннера «нет интернета». В демо — всегда «онлайн» (кроме показа баннера на скриншотах).
  final NetStatus net;

  AppDeps({required this.auth, required this.repo, required this.ai, this.api, PushService? push, IapService? iap, NetStatus? net})
      : push = push ?? PushService(),
        iap = iap ?? DemoIapService(),
        net = net ?? api?.net ?? NetStatus();

  factory AppDeps.create() {
    if (kDemoMode) return AppDeps.demo(net: demoNetStatus());
    final net = NetStatus(internetProbe: defaultInternetProbe);
    // кэш GET-ответов: без сети пользователь видит последние данные, а не пустой экран с ошибкой
    final api = ApiClient(SecureTokenStore(), cache: PrefsResponseCache(), net: net);
    net.ping = api.ping;
    return AppDeps(auth: ApiAuthRepository(api), repo: ApiGymRepository(api), ai: ApiAiRepository(api), api: api, iap: StoreIapService());
  }

  factory AppDeps.demo({Duration latency = const Duration(milliseconds: 150), NetStatus? net}) {
    final store = DemoStore(latency: latency);
    return AppDeps(auth: DemoAuthRepository(store), repo: DemoGymRepository(store), ai: DemoAiRepository(store), net: net);
  }
}

class BaibekApp extends StatefulWidget {
  final AppDeps deps;
  const BaibekApp({super.key, required this.deps});

  @override
  State<BaibekApp> createState() => _BaibekAppState();
}

class _BaibekAppState extends State<BaibekApp> with WidgetsBindingObserver {
  late final SessionController _session = SessionController(widget.deps.auth, widget.deps.repo);
  late final GoRouter _router = buildRouter(_session);
  bool _pushStarted = false;

  @override
  void initState() {
    super.initState();
    widget.deps.api?.onSessionExpired = _session.sessionExpired;
    _session.beforeLogout = () => widget.deps.push.onLogout(widget.deps.repo);
    // зал сменил фирменный цвет в админке — перерисовать всё дерево с новой палитрой, состояние экранов сохраняется
    _session.onBrandChanged = () => WidgetsBinding.instance.reassembleApplication();
    _session.addListener(_onSession);
    WidgetsBinding.instance.addObserver(this);
    _session.boot();
  }

  /// Вернулись в приложение — переспросить конфиг зала (304, если в админке ничего не меняли).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _session.refreshConfig();
  }

  void _onSession() {
    if (_session.isReady && !_pushStarted) {
      _pushStarted = true;
      widget.deps.push.init(widget.deps.repo);
    }
    if (_session.status == SessionStatus.loggedOut && _pushStarted) {
      _pushStarted = false;
      widget.deps.push.onLogout(widget.deps.repo);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.removeListener(_onSession);
    _router.dispose();
    widget.deps.push.dispose();
    widget.deps.iap.dispose();
    widget.deps.net.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.deps.repo;
    return MultiProvider(
      providers: [
        Provider<GymRepository>.value(value: repo),
        ChangeNotifierProvider<SessionController>.value(value: _session),
        ChangeNotifierProvider(create: (c) => HomeController(c.read<SessionController>(), repo)),
        ChangeNotifierProvider(create: (c) => ScheduleController(c.read<SessionController>(), repo)),
        ChangeNotifierProvider(create: (c) => MembershipController(c.read<SessionController>(), repo)),
        ChangeNotifierProvider(create: (c) => ProgressController(c.read<SessionController>(), repo)),
        ChangeNotifierProvider(create: (c) => GamificationController(c.read<SessionController>(), repo)),
        ChangeNotifierProvider(create: (c) {
          final n = NotificationsController(c.read<SessionController>(), repo);
          widget.deps.push.onForegroundMessage = n.onPush;
          return n;
        }),
        ChangeNotifierProvider(create: (c) => ExtrasController(c.read<SessionController>(), repo)),
        // s18: соревнования, семья, подарки
        ChangeNotifierProvider(create: (c) => CompetitionsController(c.read<SessionController>(), repo)),
        ChangeNotifierProvider(create: (c) => FamilyController(c.read<SessionController>(), repo)),
        ChangeNotifierProvider(create: (c) => GiftsController(c.read<SessionController>(), repo)),
        ChangeNotifierProvider(create: (c) => AiController(c.read<SessionController>(), widget.deps.ai)),
        // lazy: false — слушать поток покупок надо с запуска: незавершённая покупка прошлого сеанса приходит сразу
        ChangeNotifierProvider(lazy: false, create: (c) => SubscriptionController(c.read<AiController>(), widget.deps.ai, widget.deps.iap)),
      ],
      // корень пересобирается только при смене языка или названия зала, а не на каждое уведомление сессии
      child: Selector<SessionController, (String, String)>(
        selector: (_, s) => (s.lang, s.config.gymName),
        builder: (context, v, _) => MaterialApp.router(
          title: v.$2,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          locale: Locale(v.$1),
          supportedLocales: const [Locale('ru'), Locale('kk')],
          localizationsDelegates: const [S.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
          routerConfig: _router,
          builder: (context, child) => NetBanner(status: widget.deps.net, child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}
