import 'dart:typed_data';

import 'package:baibek_fighters/controllers/ai_controller.dart';
import 'package:baibek_fighters/controllers/session_controller.dart';
import 'package:baibek_fighters/core/format.dart';
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/data/demo_ai_repository.dart';
import 'package:baibek_fighters/data/demo_repositories.dart';
import 'package:baibek_fighters/data/iap_service.dart';
import 'package:baibek_fighters/models/ai_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/demo_client.dart';

late DemoStore store;

/// По умолчанию клиент с подпиской: платные действия ИИ закрыты без неё (docs/API.md §9b).
Future<(SessionController, AiController)> setup({bool subscribed = true, DemoAiRepository? repo}) async {
  SharedPreferences.setMockInitialValues({
    if (subscribed) kDemoSubPrefKey: '$kIapMonthly|${DateTime.now().add(const Duration(days: 30)).toIso8601String()}',
  });
  store = DemoStore(latency: Duration.zero);
  final session = SessionController(DemoAuthRepository(store), DemoGymRepository(store));
  await session.boot();
  await session.verify('+77011000001', '0000');
  await onboardClient(DemoGymRepository(store), session: session);
  return (session, AiController(session, repo ?? DemoAiRepository(store)));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // демо-список тренажёров читается из assets

  test('в демо ИИ включён в конфиге, дневник за сегодня с нормой и суммой', () async {
    final (session, ai) = await setup();
    expect(session.config.aiEnabled, isTrue);
    await ai.reload();
    expect(ai.status.enabled, isTrue);
    final d = ai.day!;
    expect(d.norm.ready, isTrue);
    expect(d.norm.kcal, greaterThan(2000));
    // дневник нового клиента пуст; запись появляется только после того, как её добавили
    expect(d.items, isEmpty);
    expect(d.totals.kcal, 0);
    await ai.saveFood([const RecognizedFood(name: 'Плов', grams: 300, kcal: 525, protein: 22, fat: 23, carbs: 57, confidence: 1)], 'lunch');
    expect(ai.day!.totals.kcal, 525);
    expect(ai.day!.meal('lunch').single.name, 'Плов');
  });

  test('распознавание → правка → сохранение попадает в дневник и считается в сумме', () async {
    final (_, ai) = await setup();
    await ai.reload();
    final before = ai.day!.totals.kcal;
    final remainingBefore = ai.status.remaining;

    final r = await ai.recognize(Uint8List(0), 'meal.jpg');
    expect(r.items, isNotEmpty);
    expect(ai.status.remaining, remainingBefore - 1);

    // клиент уменьшил порцию вдвое
    final half = r.items.first.withGrams(r.items.first.grams ~/ 2);
    await ai.saveFood([half], 'dinner');
    expect(ai.day!.totals.kcal, before + half.kcal);
    expect(ai.day!.meal('dinner').single.source, 'photo');
  });

  test('правка и удаление записи', () async {
    final (_, ai) = await setup();
    await ai.reload();
    await ai.saveFood([const RecognizedFood(name: 'Плов', grams: 300, kcal: 525, protein: 22, fat: 23, carbs: 57, confidence: 1)], 'lunch');
    final e = ai.day!.items.first;
    await ai.editFood(e, kcal: 100, name: 'Каша');
    expect(ai.day!.items.firstWhere((x) => x.id == e.id).kcal, 100);
    await ai.deleteFood(e);
    expect(ai.day!.items.any((x) => x.id == e.id), isFalse);
  });

  test('переключение дней: вчера пусто, в будущее нельзя', () async {
    final (_, ai) = await setup();
    await ai.reload();
    await ai.shiftDay(-1);
    expect(ai.isToday, isFalse);
    expect(ai.day!.items, isEmpty);
    final yesterday = ai.date;
    await ai.shiftDay(1);
    expect(ai.isToday, isTrue);
    await ai.shiftDay(1);
    expect(ai.date, isNot(isoDate(almatyToday().add(const Duration(days: 1)))));
    expect(yesterday, isNot(ai.date));
  });

  test('план тренировок: 7 дней, зал стоит по расписанию абонемента', () async {
    final (_, ai) = await setup();
    await ai.reload();
    expect(ai.workoutPlan, isNull);
    await ai.generateWorkout(perWeek: 4);
    final plan = ai.workoutPlan!;
    expect(plan.workoutDays.length, 7);
    final gym = plan.workoutDays.where((d) => d.type == 'gym').toList();
    expect(gym, isNotEmpty);
    // у демо-клиента абонемент «Бокс + ММА»
    expect(gym.every((d) => d.section == 'Бокс' || d.section == 'ММА'), isTrue);
    expect(gym.every((d) => d.time != null), isTrue);
    expect(plan.workoutDays.any((d) => d.type == 'rest'), isTrue);
  });

  test('план питания укладывается в норму калорий; для ребёнка без данных — ошибка', () async {
    final (session, ai) = await setup();
    await ai.reload();
    await ai.generateNutrition(days: 7);
    final plan = ai.nutritionPlan!;
    expect(plan.nutritionDays.length, 7);
    final norm = ai.day!.norm.kcal;
    for (final d in plan.nutritionDays) {
      expect((d.totalKcal - norm).abs() / norm, lessThan(0.07));
      expect(d.meals.length, 4);
    }
    // профиль ребёнка без роста и веса — нормы нет
    await DemoGymRepository(store).addChild({'name': 'Тест Ребёнок', 'birth_date': '2016-03-01'});
    await session.refreshMe();
    final child = session.profiles.firstWhere((p) => p.isChild);
    session.selectProfile(child.id);
    await ai.reload();
    expect(ai.day!.norm.ready, isFalse);
    await expectLater(ai.generateNutrition(), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'profile_incomplete')));
  });

  test('чат: ответ тренера, безопасный отказ на «сгонку», очистка', () async {
    final (_, ai) = await setup();
    await ai.reload();
    await ai.sendChat('Как быстро сбросить 5 кг за неделю?');
    expect(ai.messages.length, 2);
    expect(ai.messages.first.isUser, isTrue);
    expect(ai.messages.last.content, contains('опасно'));
    await ai.clearChat();
    expect(ai.messages, isEmpty);
  });

  test('дневной лимит: после исчерпания запросы отклоняются, статус это показывает', () async {
    final (_, ai) = await setup();
    await ai.reload();
    final left = ai.status.remaining;
    for (var i = 0; i < left; i++) {
      await ai.sendChat('привет $i');
    }
    expect(ai.limitReached, isTrue);
    await expectLater(ai.sendChat('ещё'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'ai_limit')));
    expect(ai.messages.where((m) => m.content == 'ещё'), isEmpty); // неотправленное сообщение не остаётся в чате
  });
}
