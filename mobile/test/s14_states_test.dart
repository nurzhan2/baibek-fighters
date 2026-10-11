// s14: состояния экранов — скелетон при первой загрузке → ошибка с «Повторить» → повтор успешен;
// сбой обновления при уже показанных данных не заменяет их ошибкой (снекбар); честные пустые состояния;
// права в Baibek Staff (прямой переход без права) и поиск клиентов без ложного «никого не нашли».
import 'dart:async';

import 'package:baibek_fighters/app.dart';
import 'package:baibek_fighters/controllers/schedule_controller.dart';
import 'package:baibek_fighters/core/widgets/common.dart';
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/data/demo_ai_repository.dart';
import 'package:baibek_fighters/data/demo_repositories.dart';
import 'package:baibek_fighters/features/common/state_views.dart';
import 'package:baibek_fighters/models/models.dart';
import 'package:baibek_fighters/staff/controllers.dart';
import 'package:baibek_fighters/staff/demo_repository.dart';
import 'package:baibek_fighters/staff/models.dart';
import 'package:baibek_fighters/staff/staff_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/demo_client.dart';

const _net = ApiException(0, 'network', 'Нет соединения с сервером');

/// Демо-репозиторий, которым тест управляет: «задержать ответ» (виден скелетон) и «уронить сеть».
class _ControlledRepo extends DemoGymRepository {
  _ControlledRepo(super.s);

  Completer<void>? gate;
  bool failTrainers = false;
  bool failSchedule = false;
  bool emptyPlans = false;

  Future<void> _wait() async {
    final g = gate;
    if (g != null) await g.future;
  }

  @override
  Future<List<Trainer>> trainers() async {
    await _wait();
    if (failTrainers) throw _net;
    return super.trainers();
  }

  @override
  Future<List<ScheduleItem>> schedule({required String from, required String to, int? sectionId, int? trainerId, int? profileId}) async {
    if (failSchedule) throw _net;
    return super.schedule(from: from, to: to, sectionId: sectionId, trainerId: trainerId, profileId: profileId);
  }

  @override
  Future<List<Plan>> plans({int? sectionId}) async {
    if (emptyPlans) return const [];
    return super.plans(sectionId: sectionId);
  }
}

Future<void> _frames(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<_ControlledRepo> _boot(WidgetTester t, {bool onboard = true}) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = const Size(390, 844) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  final store = DemoStore(latency: Duration.zero);
  final repo = _ControlledRepo(store);
  final deps = AppDeps(auth: DemoAuthRepository(store), repo: repo, ai: DemoAiRepository(store));
  await deps.auth.verifyOtp('+77011000001', '0000');
  if (onboard) {
    await onboardClient(repo);
  } else {
    await repo.onboarding({});
  }
  await t.pumpWidget(BaibekApp(deps: deps));
  await _frames(t);
  return repo;
}

void _go(WidgetTester t, String route) => GoRouter.of(t.element(find.byType(Scaffold).first)).go(route);

Future<void> _leave(WidgetTester t) async {
  // уходим с экрана, чтобы остановить пульс скелетонов, огонёк стрика и таймеры
  await t.pumpWidget(const SizedBox());
  await t.pump();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('kk');
  });

  group('клиентское приложение', () {
    testWidgets('тренеры: скелетон → ошибка с «Повторить» → повтор показывает список', (t) async {
      final repo = await _boot(t);
      repo.gate = Completer<void>();
      repo.failTrainers = true;
      _go(t, '/trainers');
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));

      // первая загрузка — скелетон в форме строк, а не голый спиннер
      expect(find.byType(SkeletonList), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(ErrorState), findsNothing);

      repo.gate!.complete();
      repo.gate = null;
      await _frames(t, 4);
      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.text('Повторить'), findsOneWidget);
      expect(find.byType(SkeletonList), findsNothing);

      repo.failTrainers = false;
      await t.tap(find.text('Повторить'));
      await _frames(t, 4);
      expect(find.byType(ErrorState), findsNothing);
      expect(find.text('Бауыржан Сериков'), findsOneWidget);
      await _leave(t);
    });

    testWidgets('тренеры: сбой обновления при показанных данных — данные остаются, снекбар', (t) async {
      final repo = await _boot(t);
      _go(t, '/trainers');
      await _frames(t);
      expect(find.text('Бауыржан Сериков'), findsOneWidget);

      repo.failTrainers = true;
      await t.fling(find.text('Бауыржан Сериков'), const Offset(0, 400), 1200);
      await _frames(t, 8);

      expect(find.byType(ErrorState), findsNothing, reason: 'ошибка не должна заменить уже показанный список');
      expect(find.text('Бауыржан Сериков'), findsOneWidget);
      expect(find.text('Не удалось обновить — показываем прежние данные'), findsOneWidget);
      await _leave(t);
    });

    testWidgets('расписание: сбой при смене недели — ошибка с «Повторить», а не ложное «нет занятий»', (t) async {
      final repo = await _boot(t);
      _go(t, '/schedule');
      await _frames(t);
      expect(find.byType(ErrorState), findsNothing);

      repo.failSchedule = true;
      final c = Provider.of<ScheduleController>(t.element(find.byType(Scaffold).first), listen: false);
      unawaited(c.shiftWeek(1));
      await _frames(t, 4);
      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.text('Нет занятий'), findsNothing);

      repo.failSchedule = false;
      await t.tap(find.text('Повторить'));
      await _frames(t, 4);
      expect(find.byType(ErrorState), findsNothing);
      expect(c.itemsValid, isTrue);
      await _leave(t);
    });

    testWidgets('пустые состояния: тарифов нет, детей нет, уведомлений нет', (t) async {
      final repo = await _boot(t, onboard: false);
      repo.emptyPlans = true;

      _go(t, '/plans');
      await _frames(t);
      expect(find.text('Тарифов пока нет'), findsOneWidget);
      expect(find.byType(ErrorState), findsNothing);

      _go(t, '/children');
      await _frames(t);
      expect(find.text('Детей пока нет'), findsOneWidget);
      expect(find.text('Добавить ребёнка'), findsWidgets);

      _go(t, '/notifications');
      await _frames(t);
      expect(find.byType(EmptyState), findsOneWidget);
      await _leave(t);
    });

    testWidgets('оформление по прямой ссылке без открытого каталога — тариф подгружается', (t) async {
      await _boot(t);
      _go(t, '/checkout/20');
      await _frames(t);
      expect(find.byType(ErrorState), findsNothing);
      expect(find.textContaining('Оплатить'), findsOneWidget);
      await _leave(t);
    });

    testWidgets('кнопки-иконки подписаны для скринридера (колокольчик, звёзды, таймер)', (t) async {
      await _boot(t);
      final handle = t.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp('^Уведомления')), findsOneWidget);
      expect(find.bySemanticsLabel('Профиль и выбор профиля'), findsOneWidget);
      _go(t, '/timer');
      await _frames(t);
      expect(find.byTooltip('Старт'), findsOneWidget);
      expect(find.byTooltip('Пропустить'), findsOneWidget);
      handle.dispose();
      await _leave(t);
    });
  });

  group('Baibek Staff', () {
    Future<StaffDeps> bootStaff(WidgetTester t, String login) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(390, 844) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final deps = StaffDeps.demo(latency: Duration.zero, feedback: SilentScanFeedback.new, camera: false);
      await t.pumpWidget(StaffApp(deps: deps));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).at(0), login);
      await t.enterText(find.byType(TextField).at(1), 'pass');
      await t.pump();
      await t.tap(find.text('Войти'));
      await t.pumpAndSettle();
      return deps;
    }

    testWidgets('тренер: прямой переход на продажу и сканер — понятный отказ, без формы и камеры', (t) async {
      await bootStaff(t, 'trainer');
      GoRouter.of(t.element(find.byType(Scaffold).first)).push('/sell');
      await t.pumpAndSettle();
      expect(find.text('Недостаточно прав'), findsOneWidget);
      expect(find.textContaining('Принять оплату'), findsNothing);
      await _leave(t);
    });

    testWidgets('админ: тот же экран продажи открывается', (t) async {
      await bootStaff(t, 'admin');
      GoRouter.of(t.element(find.byType(Scaffold).first)).push('/sell');
      await t.pumpAndSettle();
      expect(find.text('Недостаточно прав'), findsNothing);
      expect(find.text('Выбрать клиента'), findsOneWidget);
      await _leave(t);
    });

    test('поиск клиентов: пока ждём паузу в наборе — загрузка, а не «никого не нашли»; очистка гасит старый ответ', () async {
      final repo = DemoStaffRepository(latency: Duration.zero);
      await repo.login('admin', 'x');
      final c = ClientSearchController(repo, debounce: const Duration(milliseconds: 30));
      c.search('Демо');
      expect(c.loading, isTrue, reason: 'до ответа экран показывает скелетон');
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(c.loading, isFalse);
      expect(c.items, isNotEmpty);

      // запрос ушёл, а поле очистили до ответа — старые результаты не возвращаются
      c.search('Демо-клиент');
      await Future<void>.delayed(const Duration(milliseconds: 40)); // таймер сработал, запрос в полёте
      c.search('');
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(c.items, isEmpty);
      expect(c.loading, isFalse);
      c.dispose();
    });

    test('у тренера нет права продажи — экран продажи закрыт и на уровне прав', () async {
      final repo = DemoStaffRepository(latency: Duration.zero);
      final u = await repo.login('trainer', 'x');
      expect(u.can(Perm.sell), isFalse);
      expect(u.can(Perm.scan) || u.can(Perm.checkin), isTrue);
    });
  });
}
