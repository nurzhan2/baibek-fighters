/// Модели ИИ-помощника (docs/API.md, раздел 9a).
int _i(dynamic v, [int d = 0]) => (v as num?)?.toInt() ?? d;
double _d(dynamic v, [double d = 0]) => (v as num?)?.toDouble() ?? d;
String _s(dynamic v, [String d = '']) => v == null ? d : v.toString();
List<Map<String, dynamic>> _list(dynamic v) => ((v as List?) ?? const []).whereType<Map<String, dynamic>>().toList();
List<String> _strs(dynamic v) => ((v as List?) ?? const []).map((e) => e.toString()).toList();

const kMeals = ['breakfast', 'lunch', 'dinner', 'snack'];

/// Приём пищи по времени суток — подсказка при сохранении записи.
String mealByHour(int hour) {
  if (hour < 11) return 'breakfast';
  if (hour < 16) return 'lunch';
  if (hour < 21) return 'dinner';
  return 'snack';
}

class AiStatus {
  final bool enabled;
  final int dailyLimit;
  final int usedToday;
  final int remaining;
  final String disclaimer;
  const AiStatus({this.enabled = false, this.dailyLimit = 0, this.usedToday = 0, this.remaining = 0, this.disclaimer = ''});

  factory AiStatus.fromJson(Map<String, dynamic> j) => AiStatus(
        enabled: j['enabled'] == true,
        dailyLimit: _i(j['daily_limit']),
        usedToday: _i(j['used_today']),
        remaining: _i(j['remaining']),
        disclaimer: _s(j['disclaimer']),
      );

  AiStatus withRemaining(int remaining) => AiStatus(
        enabled: enabled,
        dailyLimit: dailyLimit,
        usedToday: dailyLimit - remaining,
        remaining: remaining,
        disclaimer: disclaimer,
      );
}

class CalorieNorm {
  final bool ready;
  final List<String> missing;
  final int kcal;
  final int protein;
  final int fat;
  final int carbs;
  final int bmr;
  final double factor;
  const CalorieNorm({required this.ready, this.missing = const [], this.kcal = 0, this.protein = 0, this.fat = 0, this.carbs = 0, this.bmr = 0, this.factor = 0});

  const CalorieNorm.missing(this.missing)
      : ready = false,
        kcal = 0,
        protein = 0,
        fat = 0,
        carbs = 0,
        bmr = 0,
        factor = 0;

  factory CalorieNorm.fromJson(Map<String, dynamic> j) => CalorieNorm(
        ready: j['ready'] == true,
        missing: _strs(j['missing']),
        kcal: _i(j['kcal']),
        protein: _i(j['protein']),
        fat: _i(j['fat']),
        carbs: _i(j['carbs']),
        bmr: _i(j['bmr']),
        factor: _d(j['factor']),
      );
}

/// Блюдо, распознанное по фото (ещё не сохранено; клиент правит значения).
class RecognizedFood {
  final String name;
  final int grams;
  final int kcal;
  final double protein;
  final double fat;
  final double carbs;
  final double confidence;
  const RecognizedFood({required this.name, this.grams = 0, this.kcal = 0, this.protein = 0, this.fat = 0, this.carbs = 0, this.confidence = 0.5});

  factory RecognizedFood.fromJson(Map<String, dynamic> j) => RecognizedFood(
        name: _s(j['name']),
        grams: _i(j['grams']),
        kcal: _i(j['kcal']),
        protein: _d(j['protein']),
        fat: _d(j['fat']),
        carbs: _d(j['carbs']),
        confidence: _d(j['confidence'], 0.5),
      );

  RecognizedFood copyWith({String? name, int? kcal}) =>
      RecognizedFood(name: name ?? this.name, grams: grams, kcal: kcal ?? this.kcal, protein: protein, fat: fat, carbs: carbs, confidence: confidence);

  /// Пересчёт при правке граммовки: калории и БЖУ пропорционально.
  RecognizedFood withGrams(int newGrams) {
    if (grams <= 0 || newGrams == grams) {
      return RecognizedFood(name: name, grams: newGrams, kcal: kcal, protein: protein, fat: fat, carbs: carbs, confidence: confidence);
    }
    final k = newGrams / grams;
    double r1(double v) => double.parse((v * k).toStringAsFixed(1));
    return RecognizedFood(name: name, grams: newGrams, kcal: (kcal * k).round(), protein: r1(protein), fat: r1(fat), carbs: r1(carbs), confidence: confidence);
  }
}

class RecognitionResult {
  final List<RecognizedFood> items;
  final String comment;
  const RecognitionResult({this.items = const [], this.comment = ''});

  factory RecognitionResult.fromJson(Map<String, dynamic> j) =>
      RecognitionResult(items: _list(j['items']).map(RecognizedFood.fromJson).toList(), comment: _s(j['comment']));
}

class FoodEntry {
  final int id;
  final String date;
  final String meal;
  final String name;
  final int grams;
  final int kcal;
  final double protein;
  final double fat;
  final double carbs;
  final String source;
  const FoodEntry({required this.id, required this.date, required this.meal, required this.name, this.grams = 0, this.kcal = 0, this.protein = 0, this.fat = 0, this.carbs = 0, this.source = 'manual'});

  factory FoodEntry.fromJson(Map<String, dynamic> j) => FoodEntry(
        id: _i(j['id']),
        date: _s(j['date']),
        meal: _s(j['meal'], 'snack'),
        name: _s(j['name']),
        grams: _i(j['grams']),
        kcal: _i(j['kcal']),
        protein: _d(j['protein']),
        fat: _d(j['fat']),
        carbs: _d(j['carbs']),
        source: _s(j['source'], 'manual'),
      );
}

class MacroTotals {
  final int kcal;
  final double protein;
  final double fat;
  final double carbs;
  const MacroTotals({this.kcal = 0, this.protein = 0, this.fat = 0, this.carbs = 0});

  factory MacroTotals.fromJson(Map<String, dynamic>? j) =>
      j == null ? const MacroTotals() : MacroTotals(kcal: _i(j['kcal']), protein: _d(j['protein']), fat: _d(j['fat']), carbs: _d(j['carbs']));

  factory MacroTotals.sum(Iterable<FoodEntry> e) => MacroTotals(
        kcal: e.fold(0, (a, b) => a + b.kcal),
        protein: e.fold(0.0, (a, b) => a + b.protein),
        fat: e.fold(0.0, (a, b) => a + b.fat),
        carbs: e.fold(0.0, (a, b) => a + b.carbs),
      );
}

/// Дневник за один день: записи, суммы, норма.
class FoodDay {
  final String date;
  final List<FoodEntry> items;
  final MacroTotals totals;
  final CalorieNorm norm;
  const FoodDay({required this.date, this.items = const [], this.totals = const MacroTotals(), this.norm = const CalorieNorm(ready: false)});

  factory FoodDay.fromJson(Map<String, dynamic> j) => FoodDay(
        date: _s(j['date']),
        items: _list(j['items']).map(FoodEntry.fromJson).toList(),
        totals: MacroTotals.fromJson(j['totals'] as Map<String, dynamic>?),
        norm: CalorieNorm.fromJson((j['norm'] as Map<String, dynamic>?) ?? const {}),
      );

  List<FoodEntry> meal(String m) => items.where((e) => e.meal == m).toList();
}

class WorkoutDay {
  final String date;
  final int weekday;
  final String type; // gym | home | rest
  final String title;
  final String? time;
  final String? end;
  final String? section;
  final String? trainer;
  final int durationMin;
  final List<String> exercises;
  const WorkoutDay({required this.date, required this.weekday, required this.type, required this.title, this.time, this.end, this.section, this.trainer, this.durationMin = 0, this.exercises = const []});

  factory WorkoutDay.fromJson(Map<String, dynamic> j) => WorkoutDay(
        date: _s(j['date']),
        weekday: _i(j['weekday']),
        type: _s(j['type'], 'rest'),
        title: _s(j['title']),
        time: j['time'] as String?,
        end: j['end'] as String?,
        section: j['section'] as String?,
        trainer: j['trainer'] as String?,
        durationMin: _i(j['duration_min']),
        exercises: _strs(j['exercises']),
      );
}

class PlannedMeal {
  final String meal;
  final String title;
  final List<String> items;
  final int kcal;
  final int protein;
  final int fat;
  final int carbs;
  const PlannedMeal({required this.meal, required this.title, this.items = const [], this.kcal = 0, this.protein = 0, this.fat = 0, this.carbs = 0});

  factory PlannedMeal.fromJson(Map<String, dynamic> j) => PlannedMeal(
        meal: _s(j['meal'], 'snack'),
        title: _s(j['title']),
        items: _strs(j['items']),
        kcal: _i(j['kcal']),
        protein: _i(j['protein']),
        fat: _i(j['fat']),
        carbs: _i(j['carbs']),
      );
}

class NutritionDay {
  final int day;
  final int totalKcal;
  final List<PlannedMeal> meals;
  const NutritionDay({required this.day, required this.totalKcal, this.meals = const []});

  factory NutritionDay.fromJson(Map<String, dynamic> j) =>
      NutritionDay(day: _i(j['day']), totalKcal: _i(j['total_kcal']), meals: _list(j['meals']).map(PlannedMeal.fromJson).toList());
}

class AiPlan {
  final int id;
  final String kind; // workout | nutrition
  final String createdAt;
  final String summary;
  final List<String> tips;
  final List<WorkoutDay> workoutDays;
  final List<NutritionDay> nutritionDays;
  const AiPlan({required this.id, required this.kind, required this.createdAt, this.summary = '', this.tips = const [], this.workoutDays = const [], this.nutritionDays = const []});

  bool get isWorkout => kind == 'workout';

  factory AiPlan.fromJson(Map<String, dynamic> j) {
    final c = (j['content'] as Map<String, dynamic>?) ?? const {};
    final kind = _s(j['kind']);
    return AiPlan(
      id: _i(j['id']),
      kind: kind,
      createdAt: _s(j['created_at']),
      summary: _s(c['summary']),
      tips: _strs(c['tips']),
      workoutDays: kind == 'workout' ? _list(c['days']).map(WorkoutDay.fromJson).toList() : const [],
      nutritionDays: kind == 'nutrition' ? _list(c['days']).map(NutritionDay.fromJson).toList() : const [],
    );
  }
}

class ChatMessage {
  final int id;
  final String role; // user | assistant
  final String content;
  final String createdAt;
  const ChatMessage({required this.id, required this.role, required this.content, this.createdAt = ''});

  bool get isUser => role == 'user';

  factory ChatMessage.fromJson(Map<String, dynamic> j) =>
      ChatMessage(id: _i(j['id']), role: _s(j['role'], 'assistant'), content: _s(j['content']), createdAt: _s(j['created_at']));
}

class ChatReply {
  final ChatMessage user;
  final ChatMessage reply;
  final int remaining;
  const ChatReply({required this.user, required this.reply, required this.remaining});

  factory ChatReply.fromJson(Map<String, dynamic> j) => ChatReply(
        user: ChatMessage.fromJson(j['user'] as Map<String, dynamic>),
        reply: ChatMessage.fromJson(j['reply'] as Map<String, dynamic>),
        remaining: _i(j['remaining']),
      );
}
