import 'dart:math' as math;

import '../models/ai_models.dart';

/// Возраст в полных годах на дату [today].
int ageYears(DateTime birth, DateTime today) {
  var a = today.year - birth.year;
  if (today.month < birth.month || (today.month == birth.month && today.day < birth.day)) a--;
  return a;
}

/// Коэффициент активности по числу тренировок в неделю (бойцовский зал — не «сидячий» 1.2).
double activityFactor(double sessionsPerWeek) {
  if (sessionsPerWeek < 1.5) return 1.375;
  if (sessionsPerWeek < 2.5) return 1.45;
  if (sessionsPerWeek < 3.5) return 1.55;
  if (sessionsPerWeek < 4.5) return 1.65;
  return 1.725;
}

/// Основной обмен по формуле Миффлина — Сан Жеора.
double mifflinBmr({required bool male, required double weightKg, required double heightCm, required int age}) =>
    10 * weightKg + 6.25 * heightCm - 5 * age + (male ? 5 : -161);

/// Суточная норма ккал и БЖУ. Зеркало серверного `calc_norm` (backend/app/services/ai/nutrition.py):
/// в демо-режиме норма считается на устройстве, в боевом приходит с сервера — числа обязаны совпадать.
/// Без пола/роста/веса/возраста возвращает `ready=false` и список недостающего.
CalorieNorm calcNorm({
  String? gender,
  double? weightKg,
  double? heightCm,
  int? age,
  String? goal,
  double sessionsPerWeek = 2,
  bool isChild = false,
}) {
  final missing = <String>[
    if (gender == null || gender.isEmpty) 'gender',
    if (weightKg == null || weightKg <= 0) 'weight_kg',
    if (heightCm == null || heightCm <= 0) 'height_cm',
    if (age == null || age <= 0) 'birth_date',
  ];
  if (missing.isNotEmpty) return CalorieNorm.missing(missing);
  final male = gender == 'm';
  final bmr = mifflinBmr(male: male, weightKg: weightKg!, heightCm: heightCm!, age: age!);
  final factor = activityFactor(sessionsPerWeek);
  // дефицит не больше 15% и не ниже безопасного минимума; детям не применяется вовсе
  final goalK = (goal == 'lose_weight' && !isChild) ? 0.85 : 1.0;
  final floor = male ? 1500.0 : 1200.0;
  final kcal = (math.max(bmr * factor * goalK, floor) / 10).round() * 10;
  final protein = (weightKg * (goal == 'lose_weight' ? 2.0 : 1.8)).round();
  final fat = (kcal * 0.25 / 9).round();
  final carbs = math.max(0, ((kcal - protein * 4 - fat * 9) / 4).round());
  return CalorieNorm(ready: true, missing: const [], kcal: kcal, protein: protein, fat: fat, carbs: carbs, bmr: bmr.round(), factor: factor);
}
