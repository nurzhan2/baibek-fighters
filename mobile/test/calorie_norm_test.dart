import 'package:baibek_fighters/core/calorie_norm.dart';
import 'package:baibek_fighters/core/format.dart';
import 'package:baibek_fighters/models/ai_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('норма калорий (Миффлин — Сан Жеор)', () {
    test('формула основного обмена: 80 кг, 180 см, 30 лет', () {
      expect(mifflinBmr(male: true, weightKg: 80, heightCm: 180, age: 30), 1780);
      expect(mifflinBmr(male: false, weightKg: 60, heightCm: 165, age: 25), 10 * 60 + 6.25 * 165 - 125 - 161);
    });

    test('те же числа, что на сервере (backend/tests/test_ai.py)', () {
      final keep = calcNorm(gender: 'm', weightKg: 80, heightCm: 180, age: 30, goal: 'get_fit', sessionsPerWeek: 3);
      expect(keep.ready, isTrue);
      expect(keep.bmr, 1780);
      expect(keep.kcal, (1780 * 1.55 / 10).round() * 10); // 2760
      expect(keep.protein, 144);
      expect(keep.fat, (keep.kcal * 0.25 / 9).round());
      // БЖУ складываются в норму с точностью до округления
      expect((keep.protein * 4 + keep.fat * 9 + keep.carbs * 4 - keep.kcal).abs(), lessThanOrEqualTo(8));

      final cut = calcNorm(gender: 'm', weightKg: 80, heightCm: 180, age: 30, goal: 'lose_weight', sessionsPerWeek: 3);
      expect(cut.kcal, (1780 * 1.55 * 0.85 / 10).round() * 10);
      expect(cut.kcal, lessThan(keep.kcal));
      expect(cut.protein, 160); // при дефиците белка больше — 2 г/кг
    });

    test('коэффициент активности растёт с числом тренировок', () {
      expect(activityFactor(0), 1.375);
      expect(activityFactor(2), 1.45);
      expect(activityFactor(3), 1.55);
      expect(activityFactor(4), 1.65);
      expect(activityFactor(6), 1.725);
    });

    test('безопасный минимум и дети без дефицита', () {
      final tiny = calcNorm(gender: 'f', weightKg: 45, heightCm: 150, age: 30, goal: 'lose_weight', sessionsPerWeek: 0);
      expect(tiny.kcal, greaterThanOrEqualTo(1200));
      final kid = calcNorm(gender: 'm', weightKg: 40, heightCm: 150, age: 12, goal: 'lose_weight', sessionsPerWeek: 3, isChild: true);
      final same = calcNorm(gender: 'm', weightKg: 40, heightCm: 150, age: 12, goal: 'get_fit', sessionsPerWeek: 3);
      expect(kid.kcal, same.kcal);
    });

    test('без данных профиля — не готово и перечислено, чего не хватает', () {
      final n = calcNorm(gender: null, weightKg: 80, heightCm: null, age: 30);
      expect(n.ready, isFalse);
      expect(n.missing, ['gender', 'height_cm']);
      expect(n.kcal, 0);
    });

    test('возраст считается в полных годах', () {
      expect(ageYears(DateTime(1999, 9, 15), DateTime(2026, 9, 14)), 26);
      expect(ageYears(DateTime(1999, 9, 15), DateTime(2026, 9, 15)), 27);
    });
  });

  group('вспомогательное', () {
    test('граммовка пересчитывает ккал и БЖУ пропорционально', () {
      const plov = RecognizedFood(name: 'Плов', grams: 300, kcal: 540, protein: 20, fat: 22, carbs: 62);
      final half = plov.withGrams(150);
      expect(half.kcal, 270);
      expect(half.protein, 10);
      expect(half.carbs, 31);
      expect(plov.withGrams(300).kcal, 540);
    });

    test('приём пищи по времени суток', () {
      expect(mealByHour(8), 'breakfast');
      expect(mealByHour(13), 'lunch');
      expect(mealByHour(19), 'dinner');
      expect(mealByHour(23), 'snack');
    });

    test('число с неразрывным пробелом', () {
      expect(formatNum(2640), '2 640');
      expect(formatNum(999), '999');
    });
  });
}
