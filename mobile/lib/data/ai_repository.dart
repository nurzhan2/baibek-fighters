import 'dart:typed_data';

import '../models/ai_models.dart';
import 'api_client.dart';

/// ИИ-помощник. Реализации: [ApiAiRepository] (docs/API.md, раздел 9a) и `DemoAiRepository` (моки).
abstract class AiRepository {
  Future<AiStatus> status();
  Future<CalorieNorm> norm(int profileId);
  Future<RecognitionResult> recognize(int profileId, Uint8List bytes, String filename);

  Future<FoodDay> foodDay(int profileId, String date);
  Future<FoodEntry> addFood(int profileId, {required String date, required String meal, required String name, int grams = 0, required int kcal, double protein = 0, double fat = 0, double carbs = 0, String source = 'manual'});
  Future<FoodEntry> updateFood(int id, {String? meal, String? name, int? grams, int? kcal, double? protein, double? fat, double? carbs});
  Future<void> deleteFood(int id);

  Future<List<AiPlan>> plans(int profileId, {String? kind});
  Future<AiPlan> generateWorkout(int profileId, {int? perWeek, String notes = ''});
  Future<AiPlan> generateNutrition(int profileId, {int days = 1, String preferences = ''});

  Future<List<ChatMessage>> chat(int profileId);
  Future<ChatReply> sendChat(int profileId, String message);
  Future<void> clearChat(int profileId);
}

/// Генерация планов может занимать десятки секунд — таймаут больше обычного.
const _slow = Duration(seconds: 90);

class ApiAiRepository implements AiRepository {
  final ApiClient api;
  ApiAiRepository(this.api);

  Map<String, dynamic> _pid(int id) => {'profile_id': id};
  List<Map<String, dynamic>> _items(dynamic res) => (((res as Map)['items'] as List?) ?? const []).cast<Map<String, dynamic>>();

  @override
  Future<AiStatus> status() async => AiStatus.fromJson(await api.get('/ai/status') as Map<String, dynamic>);

  @override
  Future<CalorieNorm> norm(int profileId) async => CalorieNorm.fromJson(await api.get('/ai/norm', query: _pid(profileId)) as Map<String, dynamic>);

  @override
  Future<RecognitionResult> recognize(int profileId, Uint8List bytes, String filename) async {
    final res = await api.upload('/ai/food/recognize', bytes, filename, field: 'photo', fields: {'profile_id': '$profileId'}, timeout: _slow);
    return RecognitionResult.fromJson(res as Map<String, dynamic>);
  }

  @override
  Future<FoodDay> foodDay(int profileId, String date) async =>
      FoodDay.fromJson(await api.get('/ai/food', query: {'date': date, 'profile_id': profileId}) as Map<String, dynamic>);

  @override
  Future<FoodEntry> addFood(int profileId, {required String date, required String meal, required String name, int grams = 0, required int kcal, double protein = 0, double fat = 0, double carbs = 0, String source = 'manual'}) async {
    final res = await api.post('/ai/food', body: {
      'profile_id': profileId,
      'date': date,
      'meal': meal,
      'name': name,
      'grams': grams,
      'kcal': kcal,
      'protein': protein,
      'fat': fat,
      'carbs': carbs,
      'source': source,
    });
    return FoodEntry.fromJson(res as Map<String, dynamic>);
  }

  @override
  Future<FoodEntry> updateFood(int id, {String? meal, String? name, int? grams, int? kcal, double? protein, double? fat, double? carbs}) async {
    final res = await api.patch('/ai/food/$id', body: {
      'meal': ?meal,
      'name': ?name,
      'grams': ?grams,
      'kcal': ?kcal,
      'protein': ?protein,
      'fat': ?fat,
      'carbs': ?carbs,
    });
    return FoodEntry.fromJson(res as Map<String, dynamic>);
  }

  @override
  Future<void> deleteFood(int id) async {
    await api.delete('/ai/food/$id');
  }

  @override
  Future<List<AiPlan>> plans(int profileId, {String? kind}) async {
    final res = await api.get('/ai/plans', query: {'profile_id': profileId, 'kind': ?kind, 'limit': 1});
    return _items(res).map(AiPlan.fromJson).toList();
  }

  @override
  Future<AiPlan> generateWorkout(int profileId, {int? perWeek, String notes = ''}) async {
    final res = await api.post('/ai/plans/workout', body: {'profile_id': profileId, 'trainings_per_week': perWeek, 'notes': notes}, timeout: _slow);
    return AiPlan.fromJson(res as Map<String, dynamic>);
  }

  @override
  Future<AiPlan> generateNutrition(int profileId, {int days = 1, String preferences = ''}) async {
    final res = await api.post('/ai/plans/nutrition', body: {'profile_id': profileId, 'days': days, 'preferences': preferences}, timeout: _slow);
    return AiPlan.fromJson(res as Map<String, dynamic>);
  }

  @override
  Future<List<ChatMessage>> chat(int profileId) async => _items(await api.get('/ai/chat', query: _pid(profileId))).map(ChatMessage.fromJson).toList();

  @override
  Future<ChatReply> sendChat(int profileId, String message) async =>
      ChatReply.fromJson(await api.post('/ai/chat', body: {'profile_id': profileId, 'message': message}, timeout: _slow) as Map<String, dynamic>);

  @override
  Future<void> clearChat(int profileId) async {
    await api.delete('/ai/chat', query: _pid(profileId));
  }
}
