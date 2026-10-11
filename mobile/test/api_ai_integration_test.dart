// Интеграционный прогон ApiAiRepository против живого бэкенда с поддельным ИИ-провайдером. Запуск:
//   (backend) python scripts/fake_ai_server.py 8099
//   (backend, .env) AI_BASE_URL=http://127.0.0.1:8099/v1  AI_API_KEY=fake ; в админке/БД ai_enabled=true
//   uvicorn app.main:app --port 8010
//   flutter test test/api_ai_integration_test.dart --dart-define=API_IT=true --dart-define=API_URL=http://127.0.0.1:8010
import 'dart:typed_data';

import 'package:baibek_fighters/core/format.dart';
import 'package:baibek_fighters/models/models.dart';
import 'package:baibek_fighters/data/ai_repository.dart';
import 'package:baibek_fighters/data/api_client.dart';
import 'package:baibek_fighters/data/api_repositories.dart';
import 'package:flutter_test/flutter_test.dart';

const runIt = bool.fromEnvironment('API_IT');

void main() {
  test('ИИ-помощник по API: статус, норма, фото → дневник, планы, чат, лимит', () async {
    final api = ApiClient(MemoryTokenStore());
    final auth = ApiAuthRepository(api);
    final gym = ApiGymRepository(api);
    final ai = ApiAiRepository(api);

    expect(AppConfig.fromJson((await gym.appConfig()).json!).aiEnabled, isTrue);
    await auth.requestOtp('+77011000001');
    await auth.verifyOtp('+77011000001', '0000', consent: true);
    final pid = (await gym.me()).profiles.first.id;

    final st = await ai.status();
    expect(st.enabled, isTrue);
    expect(st.dailyLimit, greaterThan(0));
    expect(st.disclaimer, isNotEmpty);

    final norm = await ai.norm(pid);
    expect(norm.ready, isTrue);
    expect(norm.kcal, greaterThan(1500));

    // фото (multipart): сервер ждёт jpeg
    final rec = await ai.recognize(pid, Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]), 'meal.jpg');
    expect(rec.items, isNotEmpty);
    final food = rec.items.first.withGrams(160);
    final today = isoDate(almatyToday());
    final before = (await ai.foodDay(pid, today)).totals.kcal;
    final saved = await ai.addFood(pid, date: today, meal: 'lunch', name: food.name, grams: food.grams, kcal: food.kcal, protein: food.protein, fat: food.fat, carbs: food.carbs, source: 'photo');
    var day = await ai.foodDay(pid, today);
    expect(day.totals.kcal, before + food.kcal);
    expect(day.norm.kcal, norm.kcal);
    await ai.updateFood(saved.id, kcal: 111);
    day = await ai.foodDay(pid, today);
    expect(day.items.firstWhere((e) => e.id == saved.id).kcal, 111);
    await ai.deleteFood(saved.id);
    expect((await ai.foodDay(pid, today)).items.any((e) => e.id == saved.id), isFalse);

    final w = await ai.generateWorkout(pid, perWeek: 4);
    expect(w.isWorkout, isTrue);
    expect(w.workoutDays.length, 7);
    expect(w.workoutDays.any((d) => d.type == 'gym'), isTrue); // зал — из расписания витринного клиента
    final n = await ai.generateNutrition(pid, days: 1);
    expect(n.nutritionDays.single.meals.length, 4);
    expect((await ai.plans(pid, kind: 'workout')).first.id, w.id);

    final r = await ai.sendChat(pid, 'Что съесть перед тренировкой?');
    expect(r.reply.content, isNotEmpty);
    expect((await ai.chat(pid)).length, greaterThanOrEqualTo(2));
    await ai.clearChat(pid);
    expect(await ai.chat(pid), isEmpty);

    expect((await ai.status()).usedToday, greaterThanOrEqualTo(4));
  }, skip: runIt ? false : 'нужен бэкенд с поддельным ИИ: --dart-define=API_IT=true');
}
