// s12: платный ИИ — разбор моделей (в т.ч. старые планы), гейтинг, подписка через IAP, планы по тренажёрам.
import 'dart:typed_data';

import 'package:baibek_fighters/controllers/ai_controller.dart';
import 'package:baibek_fighters/controllers/session_controller.dart';
import 'package:baibek_fighters/controllers/subscription_controller.dart';
import 'package:baibek_fighters/core/format.dart';
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/data/demo_ai_repository.dart';
import 'package:baibek_fighters/data/demo_repositories.dart';
import 'package:baibek_fighters/data/iap_service.dart';
import 'package:baibek_fighters/models/ai_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/demo_client.dart';
import 'helpers/fake_iap.dart';

/// Репозиторий, у которого можно «уронить» отметку выполнения и проверку подписки.
class FlakyRepo extends DemoAiRepository {
  bool failProgress = false;
  bool failVerify = false;
  FlakyRepo(super.s);

  @override
  Future<AiPlan> setProgress(int planId, {required String date, required int exercise, required bool done}) {
    if (failProgress) throw const ApiException(0, 'network', 'offline');
    return super.setProgress(planId, date: date, exercise: exercise, done: done);
  }

  @override
  Future<SubscriptionResult> verifySubscription(IapPurchase p) {
    if (failVerify) throw const ApiException(502, 'iap_store_error', 'store down');
    return super.verifySubscription(p);
  }
}

Future<(SessionController, AiController, FlakyRepo)> setup({bool subscribed = false}) async {
  SharedPreferences.setMockInitialValues({if (subscribed) kDemoSubPrefKey: '$kIapMonthly|${DateTime.now().add(const Duration(days: 30)).toIso8601String()}'});
  final store = DemoStore(latency: Duration.zero);
  final session = SessionController(DemoAuthRepository(store), DemoGymRepository(store));
  await session.boot();
  await session.verify('+77011000001', '0000');
  await onboardClient(DemoGymRepository(store), session: session);
  final repo = FlakyRepo(store);
  return (session, AiController(session, repo), repo);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('модели', () {
    test('статус v2: доступ, подписка, пробные, продукты, ссылки', () {
      final st = AiStatus.fromJson({
        'enabled': true,
        'daily_limit': 20,
        'used_today': 3,
        'remaining': 17,
        'disclaimer': 'x',
        'access': true,
        'subscription': {'active': true, 'status': 'canceled', 'product_id': 'ai_monthly', 'platform': 'google', 'expires_at': '2026-11-11T09:00:00+00:00', 'auto_renew': false},
        'free': {'food_photos_total': 3, 'food_photos_left': 2},
        'products': [
          {'id': 'ai_monthly', 'period': 'month', 'price': 2490},
          {'id': 'ai_yearly', 'period': 'year', 'price': 19900, 'save_percent': 33},
        ],
        'legal': {'terms_url': 'https://x/offer', 'privacy_url': 'https://x/privacy'},
      });
      expect(st.access, isTrue);
      expect(st.subscription.canceled, isTrue);
      expect(st.subscription.expiresAt, isNotNull);
      expect(st.free.foodPhotosLeft, 2);
      expect(st.product('ai_yearly')!.savePercent, 33);
      expect(st.legal.termsUrl, 'https://x/offer');
    });

    test('старый статус без полей подписки не закрывает доступ', () {
      final st = AiStatus.fromJson({'enabled': true, 'daily_limit': 20, 'used_today': 0, 'remaining': 20});
      expect(st.access, isTrue);
      expect(st.products, isEmpty);
      expect(st.subscription.active, isFalse);
    });

    test('подписка без покупок: nulls не роняют разбор', () {
      final st = AiStatus.fromJson({
        'enabled': true,
        'access': false,
        'subscription': {'active': false, 'status': 'none', 'product_id': null, 'platform': null, 'expires_at': null, 'auto_renew': null},
      });
      expect(st.access, isFalse);
      expect(st.subscription.expiresAt, isNull);
    });

    test('план v2: упражнения, замены, прогресс, процент, тренер', () {
      final p = AiPlan.fromJson({
        'id': 7,
        'kind': 'workout',
        'created_at': '2026-10-12T00:00:00Z',
        'week': 2,
        'progress': {
          '2026-10-12': [0, 2],
        },
        'done_percent': 40,
        'trainer_edited': true,
        'content': {
          'version': 2,
          'summary': 's',
          'tips': ['t'],
          'days': [
            {
              'date': '2026-10-12',
              'weekday': 0,
              'type': 'workout',
              'title': 'Грудь',
              'time': null,
              'duration_min': 60,
              'exercises': [
                {
                  'name': 'Жим лёжа',
                  'equipment_id': 3,
                  'equipment_name': 'Скамья',
                  'sets': 3,
                  'reps': '10-12',
                  'rest_sec': 90,
                  'note': '',
                  'alternatives': [
                    {'equipment_id': 5, 'name': 'Хаммер'},
                  ],
                },
                {'name': 'Планка', 'equipment_id': null, 'sets': 3, 'reps': '40 сек'},
                {'name': 'Бег', 'equipment_id': 9, 'equipment_name': 'Дорожка', 'sets': 1, 'reps': '15 мин'},
              ],
            },
          ],
        },
      });
      expect(p.week, 2);
      expect(p.trainerEdited, isTrue);
      expect(p.donePercent, 40);
      final e = p.workoutDays.single.exercises;
      expect(e[0].scheme, '3 × 10-12');
      expect(e[0].restSec, 90);
      expect(e[0].alternatives.single.name, 'Хаммер');
      expect(e[1].equipmentId, isNull);
      expect(p.isDone('2026-10-12', 2), isTrue);
      expect(p.isDone('2026-10-12', 1), isFalse);
    });

    test('старый план: упражнения-строки и тип home читаются без падений', () {
      final p = AiPlan.fromJson({
        'id': 1,
        'kind': 'workout',
        'created_at': '',
        'content': {
          'days': [
            {
              'date': '2026-10-01',
              'weekday': 3,
              'type': 'home',
              'title': 'ОФП дома',
              'exercises': ['Скакалка: 5 × 2 мин', 'Планка: 3 × 45 с'],
            },
            {'date': '2026-10-02', 'weekday': 4, 'type': 'rest', 'title': 'Отдых'},
          ],
        },
      });
      final d = p.workoutDays.first;
      expect(d.type, 'workout');
      expect(d.exercises.first.name, 'Скакалка: 5 × 2 мин');
      expect(d.exercises.first.alternatives, isEmpty);
      expect(d.exercises.first.scheme, '');
      expect(p.week, 1);
      expect(p.trainerEdited, isFalse);
      expect(p.donePercent, 0);
    });

    test('выгода годовой: из цен стора, иначе серверная, иначе из запасных цен', () {
      expect(computeSavePercent(monthly: 2490, yearly: 19900, monthlyCurrency: 'KZT', yearlyCurrency: 'KZT'), 33);
      expect(computeSavePercent(monthly: 5, yearly: 40, monthlyCurrency: 'USD', yearlyCurrency: 'EUR', serverPercent: 33), 33);
      expect(computeSavePercent(fallbackMonthly: 2490, fallbackYearly: 19900), 33);
      expect(computeSavePercent(), 0);
    });
  });

  group('гейтинг', () {
    test('без подписки: 3 пробных фото, потом 402; платное закрыто', () async {
      final (_, ai, _) = await setup();
      await ai.reload();
      expect(ai.hasAccess, isFalse);
      expect(ai.freePhotosLeft, 3);
      expect(ai.canSnap, isTrue);
      for (var i = 0; i < 3; i++) {
        await ai.recognize(Uint8List(0), 'a.jpg');
      }
      expect(ai.freePhotosLeft, 0);
      expect(ai.canSnap, isFalse);
      await expectLater(ai.recognize(Uint8List(0), 'a.jpg'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ai_subscription_required')));
      await expectLater(ai.sendChat('привет'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 402)));
      await expectLater(ai.generateWorkout(perWeek: 3), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ai_subscription_required')));
      expect(ai.messages, isEmpty);
      expect(ai.limitReached, isFalse); // дневной лимит у не подписчика не показываем
    });

    test('с подпиской пробные не тратятся', () async {
      final (_, ai, _) = await setup(subscribed: true);
      await ai.reload();
      expect(ai.hasAccess, isTrue);
      await ai.recognize(Uint8List(0), 'a.jpg');
      expect(ai.freePhotosLeft, 3);
      expect(ai.status.subscription.expiresAt, isNotNull);
    });
  });

  group('подписка через IAP', () {
    test('покупка: verify на сервере раньше completePurchase, затем доступ открыт', () async {
      final (_, ai, repo) = await setup();
      await ai.reload();
      final iap = FakeIap();
      final sub = SubscriptionController(ai, repo, iap);
      addTearDown(sub.dispose);
      expect(sub.selected, kIapYearly); // годовая выбрана заранее
      await sub.buy();
      await pumpEventQueue();
      expect(iap.log, ['buy:ai_yearly', 'complete:ai_yearly']);
      expect(sub.outcome, PurchaseOutcome.success);
      expect(ai.hasAccess, isTrue);
      expect(sub.busy, isFalse);
    });

    test('сервер не принял покупку — completePurchase не вызывается', () async {
      final (_, ai, repo) = await setup();
      await ai.reload();
      repo.failVerify = true;
      final iap = FakeIap();
      final sub = SubscriptionController(ai, repo, iap);
      addTearDown(sub.dispose);
      await sub.buy();
      await pumpEventQueue();
      expect(iap.log.where((e) => e.startsWith('complete')), isEmpty);
      expect(sub.outcome, PurchaseOutcome.serverError);
      expect(ai.hasAccess, isFalse);
      expect(sub.busy, isFalse);
    });

    test('отмена, ожидание и ошибка стора дают понятные итоги', () async {
      final (_, ai, repo) = await setup();
      final iap = FakeIap();
      final sub = SubscriptionController(ai, repo, iap);
      addTearDown(sub.dispose);
      for (final (event, expected) in [(const IapCanceled(), PurchaseOutcome.canceled), (const IapPending(), PurchaseOutcome.pending), (const IapFailed('boom'), PurchaseOutcome.failed)]) {
        iap.onBuy = event;
        await sub.buy();
        await pumpEventQueue();
        expect(sub.outcome, expected, reason: '$event');
        expect(sub.busy, isFalse);
      }
      expect(ai.hasAccess, isFalse);
    });

    test('магазин недоступен — покупка не стартует', () async {
      final (_, ai, repo) = await setup();
      final iap = FakeIap(available: false);
      final sub = SubscriptionController(ai, repo, iap);
      addTearDown(sub.dispose);
      await sub.loadProducts();
      await sub.buy();
      expect(sub.outcome, PurchaseOutcome.storeUnavailable);
      expect(iap.log, isEmpty);
    });

    test('цены: из стора, а без стора — из статуса; выгода считается', () async {
      final (_, ai, repo) = await setup();
      await ai.reload();
      final iap = FakeIap(
        products: const [
          IapProduct(id: kIapMonthly, price: '2 490,00 ₸', rawPrice: 2490, currency: 'KZT'),
          IapProduct(id: kIapYearly, price: '19 900,00 ₸', rawPrice: 19900, currency: 'KZT'),
        ],
      );
      final sub = SubscriptionController(ai, repo, iap);
      addTearDown(sub.dispose);
      expect(sub.options.map((o) => o.storePrice), [null, null]);
      expect(sub.options.map((o) => o.fallbackPrice), [2490, 19900]);
      await sub.loadProducts();
      expect(sub.options.first.storePrice, '2 490,00 ₸');
      expect(sub.options.last.savePercent, 33);
      expect(sub.options.last.isYear, isTrue);
    });

    test('восстановление: пусто — «нечего восстанавливать», найдено — доступ открыт', () async {
      final (_, ai, repo) = await setup();
      await ai.reload();
      final iap = FakeIap();
      final sub = SubscriptionController(ai, repo, iap);
      addTearDown(sub.dispose);
      await sub.restore();
      expect(sub.outcome, PurchaseOutcome.nothingToRestore);
      expect(ai.hasAccess, isFalse);
      iap.restorable = [const IapPurchase(productId: kIapMonthly, platform: 'mock', token: 't', restored: true)];
      await sub.restore();
      expect(sub.outcome, PurchaseOutcome.restored);
      expect(ai.hasAccess, isTrue);
      expect(iap.log, contains('complete:ai_monthly'));
    });

    test('демо-магазин: покупка и восстановление сохраняются в shared_preferences', () async {
      final (_, ai, repo) = await setup();
      await ai.reload();
      final iap = DemoIapService(delay: Duration.zero);
      final sub = SubscriptionController(ai, repo, iap);
      addTearDown(sub.dispose);
      sub.select(kIapMonthly);
      await sub.buy();
      await pumpEventQueue(times: 50);
      expect(sub.outcome, PurchaseOutcome.success);
      expect(ai.hasAccess, isTrue);
      expect((await SharedPreferences.getInstance()).getString(kDemoSubPrefKey), startsWith('ai_monthly|'));
      // «новый запуск»: тот же prefs, свежий репозиторий
      final again = await iap.restore();
      expect(again.single.productId, kIapMonthly);
    });
  });

  group('планы по тренажёрам', () {
    test('упражнения и замены — только из списка зала, есть подходы/повторы/отдых', () async {
      final (_, ai, repo) = await setup(subscribed: true);
      await ai.reload();
      await ai.generateWorkout(perWeek: 7);
      final eq = {for (final e in await repo.equipment()) e.id: e.name};
      final plan = ai.workoutPlan!;
      final work = plan.workoutDays.where((d) => d.type == 'workout').toList();
      expect(work, isNotEmpty);
      for (final d in work) {
        for (final e in d.exercises) {
          if (e.equipmentId != null) {
            expect(eq.containsKey(e.equipmentId), isTrue, reason: e.name);
            expect(eq[e.equipmentId], e.equipmentName);
            for (final a in e.alternatives) {
              expect(eq.containsKey(a.equipmentId), isTrue);
              expect(a.equipmentId, isNot(e.equipmentId));
            }
          }
          expect(e.sets, isNotNull);
          expect(e.reps, isNotEmpty);
        }
      }
      expect(work.any((d) => d.exercises.any((e) => e.alternatives.isNotEmpty)), isTrue);
      expect(plan.workoutDays.where((d) => d.type == 'rest'), isNotEmpty);
    });

    test('ограничение «колено» исключает приседания и жим ногами', () async {
      final (_, ai, _) = await setup(subscribed: true);
      await ai.reload();
      await ai.generateWorkout(perWeek: 7, limitations: 'болит колено');
      final names = ai.workoutPlan!.workoutDays.expand((d) => d.exercises).map((e) => '${e.name} ${e.alternatives.map((a) => a.name).join()}'.toLowerCase()).join(' ');
      expect(names.contains('присед'), isFalse);
      expect(names.contains('жим ногами'), isFalse);
      expect(ai.workoutPlan!.summary, contains('болит колено'));
    });

    test('без тренажёров в зале план не строится (422 no_equipment)', () async {
      SharedPreferences.setMockInitialValues({kDemoSubPrefKey: '$kIapMonthly|${DateTime.now().add(const Duration(days: 5)).toIso8601String()}'});
      final store = DemoStore(latency: Duration.zero);
      final session = SessionController(DemoAuthRepository(store), DemoGymRepository(store));
      await session.boot();
      await session.verify('+77011000001', '0000');
      await onboardClient(DemoGymRepository(store), session: session);
      final ai = AiController(session, DemoAiRepository(store, equipmentLoader: () async => []));
      await ai.reload();
      await expectLater(ai.generateWorkout(), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'no_equipment')));
    });

    test('отметка выполнения: оптимистично, процент растёт; при ошибке — откат', () async {
      final (_, ai, repo) = await setup(subscribed: true);
      await ai.reload();
      await ai.generateWorkout(perWeek: 7);
      final plan = ai.workoutPlan!;
      final day = plan.workoutDays.firstWhere((d) => d.exercises.isNotEmpty);
      expect(plan.donePercent, 0);

      final f = ai.toggleExercise(day.date, 0);
      expect(ai.workoutPlan!.isDone(day.date, 0), isTrue); // отметка видна сразу, до ответа сервера
      await f;
      expect(ai.workoutPlan!.isDone(day.date, 0), isTrue);
      expect(ai.workoutPlan!.donePercent, greaterThan(0));

      repo.failProgress = true;
      await expectLater(ai.toggleExercise(day.date, 1), throwsA(isA<ApiException>()));
      expect(ai.workoutPlan!.isDone(day.date, 1), isFalse); // откатили
      expect(ai.workoutPlan!.isDone(day.date, 0), isTrue);

      repo.failProgress = false;
      await ai.toggleExercise(day.date, 0); // снять отметку
      expect(ai.workoutPlan!.isDone(day.date, 0), isFalse);
    });

    test('«Следующая неделя» доступна от 80 %, прогрессия добавляет нагрузку', () async {
      final (_, ai, _) = await setup(subscribed: true);
      await ai.reload();
      await ai.generateWorkout(perWeek: 7);
      final first = ai.workoutPlan!;
      expect(ai.canAdvance(), isFalse);
      for (final d in first.workoutDays) {
        for (var i = 0; i < d.exercises.length; i++) {
          await ai.toggleExercise(d.date, i);
        }
      }
      expect(ai.workoutPlan!.donePercent, 100);
      expect(ai.canAdvance(), isTrue);

      await ai.nextWeek();
      final next = ai.workoutPlan!;
      expect(next.week, 2);
      expect(next.id, isNot(first.id));
      expect(next.donePercent, 0);
      // у тренажёрных упражнений, повторившихся с прошлой недели, нагрузка выросла (подход или повторы)
      final before = {
        for (final e in first.workoutDays.expand((d) => d.exercises))
          if (e.equipmentId != null && (e.sets ?? 0) > 1) e.name: e,
      };
      final grown = next.workoutDays.expand((d) => d.exercises).where((e) => before.containsKey(e.name)).toList();
      expect(grown, isNotEmpty);
      for (final e in grown) {
        final b = before[e.name]!;
        expect((e.sets! > b.sets!) || e.reps != b.reps, isTrue, reason: e.name);
      }
    });

    test('мало выполнено — прогрессия облегчает, а кнопка «Следующая неделя» скрыта', () async {
      final (_, ai, _) = await setup(subscribed: true);
      await ai.reload();
      await ai.generateWorkout(perWeek: 7);
      expect(ai.canAdvance(), isFalse);
      final first = ai.workoutPlan!;
      await ai.nextWeek(); // сервер разрешает и при низком проценте (неделя могла пройти)
      final before = {
        for (final e in first.workoutDays.expand((d) => d.exercises))
          if (e.equipmentId != null && (e.sets ?? 0) > 2) e.name: e,
      };
      final next = ai.workoutPlan!.workoutDays.expand((d) => d.exercises).where((e) => before.containsKey(e.name));
      for (final e in next) {
        expect(e.sets! <= before[e.name]!.sets!, isTrue, reason: e.name);
      }
    });

    test('замена тренажёра — локальная, на время сессии', () async {
      final (_, ai, _) = await setup(subscribed: true);
      await ai.reload();
      await ai.generateWorkout(perWeek: 7);
      final plan = ai.workoutPlan!;
      final day = plan.workoutDays.firstWhere((d) => d.exercises.any((e) => e.alternatives.isNotEmpty));
      final i = day.exercises.indexWhere((e) => e.alternatives.isNotEmpty);
      final alt = day.exercises[i].alternatives.first;
      ai.swapExercise(plan, day.date, i, alt);
      expect(ai.exerciseView(plan, day, i).equipmentName, alt.name);
      expect(ai.isSwapped(plan, day.date, i), isTrue);
      expect(day.exercises[i].equipmentName, isNot(alt.name)); // исходный план не тронут
      ai.swapExercise(plan, day.date, i, null);
      expect(ai.isSwapped(plan, day.date, i), isFalse);
    });

    test('дата последнего дня в прошлом = неделя прошла', () {
      final today = almatyToday();
      final old = AiPlan(
        id: 1,
        kind: 'workout',
        createdAt: '',
        workoutDays: [
          WorkoutDay(
            date: isoDate(today.subtract(const Duration(days: 3))),
            weekday: 0,
            type: 'workout',
            title: 't',
            exercises: const [Exercise(name: 'a')],
          ),
        ],
      );
      expect(old.weekOver(today), isTrue);
      expect(old.canAdvance(today), isTrue);
    });
  });
}
