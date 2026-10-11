import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'controllers/session_controller.dart';
import 'core/theme/app_colors.dart';
import 'features/about/about_screen.dart';
import 'features/achievements/achievements_screen.dart';
import 'features/ai/assistant_screen.dart';
import 'features/ai/paywall_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/competitions/competitions_screen.dart';
import 'features/extras/referral_screen.dart';
import 'features/extras/trainers_screen.dart';
import 'features/extras/trial_screen.dart';
import 'features/family/family_screen.dart';
import 'features/gifts/gift_screens.dart';
import 'features/home/home_screen.dart';
import 'features/home/news_screen.dart';
import 'features/memberships/history_screen.dart';
import 'features/memberships/memberships_screen.dart';
import 'features/notifications/notifications_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/plans/checkout_screen.dart';
import 'features/plans/plans_screen.dart';
import 'features/profile/children_screen.dart';
import 'features/profile/edit_profile_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/progress/progress_screen.dart';
import 'features/qr/qr_screen.dart';
import 'features/schedule/schedule_screen.dart';
import 'features/shell/main_shell.dart';
import 'features/splash/splash_screen.dart';
import 'features/update/update_screen.dart';
import 'features/timer/timer_screen.dart';
import 'core/motion.dart';

/// Плавный переход: fade + лёгкий подъём.
CustomTransitionPage<void> _page(GoRouterState state, Widget child, {bool fromBottom = false}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondary, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      // «уменьшить движение» — только растворение, без сдвига экрана
      if (reduceMotion(context)) return FadeTransition(opacity: curved, child: child);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(position: Tween(begin: Offset(0, fromBottom ? 0.08 : 0.03), end: Offset.zero).animate(curved), child: child),
      );
    },
  );
}

GoRouter buildRouter(SessionController session) {
  const gated = {'/splash', '/login', '/onboarding'};
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: session,
    redirect: (context, state) {
      final path = state.uri.path;
      // версия ниже минимальной: всё закрыто экраном обновления, уйти с него нельзя
      if (session.updateRequired) return path == '/update' ? null : '/update';
      if (path == '/update') return '/splash';
      switch (session.status) {
        case SessionStatus.booting:
          return path == '/splash' ? null : '/splash';
        case SessionStatus.loggedOut:
          return path == '/login' ? null : '/login';
        case SessionStatus.onboarding:
          return path == '/onboarding' ? null : '/onboarding';
        case SessionStatus.ready:
          return gated.contains(path) ? '/home' : null;
      }
    },
    routes: [
      GoRoute(path: '/splash', pageBuilder: (c, s) => _page(s, const SplashScreen())),
      GoRoute(path: '/update', pageBuilder: (c, s) => _page(s, UpdateScreen(url: session.updateUrl))),
      GoRoute(path: '/login', pageBuilder: (c, s) => _page(s, const LoginScreen())),
      GoRoute(path: '/onboarding', pageBuilder: (c, s) => _page(s, const OnboardingScreen())),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (c, s) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/schedule', builder: (c, s) => const ScheduleScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/assistant', builder: (c, s) => const AssistantScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/progress', builder: (c, s) => const ProgressScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (c, s) => const ProfileScreen())]),
        ],
      ),
      GoRoute(path: '/ai/paywall', pageBuilder: (c, s) => _page(s, const PaywallScreen(), fromBottom: true)),
      GoRoute(path: '/qr', pageBuilder: (c, s) => _page(s, const QrScreen(), fromBottom: true)),
      GoRoute(path: '/news', redirect: (c, s) => s.extra is NewsViewArgs ? null : '/home', pageBuilder: (c, s) => _page(s, NewsScreen(args: s.extra as NewsViewArgs), fromBottom: true)),
      GoRoute(path: '/plans', pageBuilder: (c, s) => _page(s, const PlansScreen())),
      GoRoute(path: '/checkout/:planId', redirect: (c, s) => int.tryParse(s.pathParameters['planId'] ?? '') == null ? '/home' : null, pageBuilder: (c, s) => _page(s, CheckoutScreen(planId: int.parse(s.pathParameters['planId']!)), fromBottom: true)),
      GoRoute(path: '/memberships', pageBuilder: (c, s) => _page(s, const MembershipsScreen())),
      GoRoute(path: '/memberships/:id', redirect: (c, s) => int.tryParse(s.pathParameters['id'] ?? '') == null ? '/home' : null, pageBuilder: (c, s) => _page(s, MembershipDetailScreen(id: int.parse(s.pathParameters['id']!)))),
      GoRoute(path: '/history', pageBuilder: (c, s) => _page(s, const HistoryScreen())),
      GoRoute(path: '/notifications', pageBuilder: (c, s) => _page(s, const NotificationsScreen())),
      GoRoute(path: '/achievements', pageBuilder: (c, s) => _page(s, const AchievementsScreen())),
      GoRoute(path: '/about', pageBuilder: (c, s) => _page(s, const AboutScreen())),
      GoRoute(path: '/doc/:key', redirect: (c, s) => kGymDocs.containsKey(s.pathParameters['key']) ? null : '/about', pageBuilder: (c, s) => _page(s, GymDocScreen(docKey: s.pathParameters['key']!))),
      GoRoute(path: '/timer', pageBuilder: (c, s) => _page(s, const TimerScreen())),
      GoRoute(path: '/trainers', pageBuilder: (c, s) => _page(s, const TrainersScreen())),
      GoRoute(path: '/trial', pageBuilder: (c, s) => _page(s, const TrialScreen())),
      GoRoute(path: '/referral', pageBuilder: (c, s) => _page(s, const ReferralScreen())),
      GoRoute(path: '/children', pageBuilder: (c, s) => _page(s, const ChildrenScreen())),
      // s18: соревнования, семья, подарки
      GoRoute(path: '/competitions', pageBuilder: (c, s) => _page(s, CompetitionsScreen(initialTab: s.uri.queryParameters['tab'] == 'results' ? 1 : 0))),
      GoRoute(path: '/family', pageBuilder: (c, s) => _page(s, const FamilyScreen())),
      GoRoute(path: '/gifts', pageBuilder: (c, s) => _page(s, GiftsScreen(openRedeem: s.uri.queryParameters['redeem'] == '1'))),
      GoRoute(path: '/gift/buy/:planId', redirect: (c, s) => int.tryParse(s.pathParameters['planId'] ?? '') == null ? '/plans' : null, pageBuilder: (c, s) => _page(s, GiftBuyScreen(planId: int.parse(s.pathParameters['planId']!)), fromBottom: true)),
      GoRoute(path: '/edit-profile/:id', redirect: (c, s) => int.tryParse(s.pathParameters['id'] ?? '') == null ? '/home' : null, pageBuilder: (c, s) => _page(s, EditProfileScreen(profileId: int.parse(s.pathParameters['id']!)))),
    ],
    errorBuilder: (context, state) => const Scaffold(backgroundColor: AppColors.bg, body: Center(child: Text('404'))),
  );
}
