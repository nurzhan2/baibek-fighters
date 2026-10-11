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

/// Продукт подписки (docs/API.md §9b). `price` — тенге, запасной вариант, если стор цену не отдал.
class AiProduct {
  final String id; // ai_monthly | ai_yearly
  final String period; // month | year
  final int price;
  final int savePercent;
  const AiProduct({required this.id, required this.period, this.price = 0, this.savePercent = 0});

  bool get isYear => period == 'year';

  factory AiProduct.fromJson(Map<String, dynamic> j) =>
      AiProduct(id: _s(j['id']), period: _s(j['period'], 'month'), price: _i(j['price']), savePercent: _i(j['save_percent']));
}

/// Подписка на ИИ. Статус считает сервер — приложение только показывает.
class AiSubscription {
  final bool active;
  final String status; // none | active | grace | canceled | expired | refunded
  final String? productId;
  final String? platform;
  final DateTime? expiresAt;
  final bool autoRenew;
  const AiSubscription({this.active = false, this.status = 'none', this.productId, this.platform, this.expiresAt, this.autoRenew = false});

  /// Отменена (автопродления нет), но оплаченный срок ещё идёт.
  bool get canceled => status == 'canceled' || (active && !autoRenew);

  factory AiSubscription.fromJson(Map<String, dynamic>? j) => j == null
      ? const AiSubscription()
      : AiSubscription(
          active: j['active'] == true,
          status: _s(j['status'], 'none'),
          productId: j['product_id'] as String?,
          platform: j['platform'] as String?,
          expiresAt: DateTime.tryParse(_s(j['expires_at']))?.toLocal(),
          autoRenew: j['auto_renew'] == true,
        );
}

/// Пробный лимит без подписки (сейчас — фото еды).
class AiFree {
  final int foodPhotosTotal;
  final int foodPhotosLeft;
  const AiFree({this.foodPhotosTotal = 0, this.foodPhotosLeft = 0});

  factory AiFree.fromJson(Map<String, dynamic>? j) =>
      j == null ? const AiFree() : AiFree(foodPhotosTotal: _i(j['food_photos_total']), foodPhotosLeft: _i(j['food_photos_left']));
}

class AiLegal {
  final String termsUrl;
  final String privacyUrl;
  const AiLegal({this.termsUrl = '', this.privacyUrl = ''});

  factory AiLegal.fromJson(Map<String, dynamic>? j) => j == null ? const AiLegal() : AiLegal(termsUrl: _s(j['terms_url']), privacyUrl: _s(j['privacy_url']));
}

class AiStatus {
  final bool enabled;
  final int dailyLimit;
  final int usedToday;
  final int remaining;
  final String disclaimer;

  /// Есть ли платный доступ. Старый сервер (до s12) поля не отдаёт — тогда доступ открыт, ограничений не было.
  final bool access;
  final AiSubscription subscription;
  final AiFree free;
  final List<AiProduct> products;
  final AiLegal legal;
  const AiStatus({
    this.enabled = false,
    this.dailyLimit = 0,
    this.usedToday = 0,
    this.remaining = 0,
    this.disclaimer = '',
    this.access = false,
    this.subscription = const AiSubscription(),
    this.free = const AiFree(),
    this.products = const [],
    this.legal = const AiLegal(),
  });

  factory AiStatus.fromJson(Map<String, dynamic> j) => AiStatus(
        enabled: j['enabled'] == true,
        dailyLimit: _i(j['daily_limit']),
        usedToday: _i(j['used_today']),
        remaining: _i(j['remaining']),
        disclaimer: _s(j['disclaimer']),
        access: j.containsKey('access') ? j['access'] == true : true,
        subscription: AiSubscription.fromJson(j['subscription'] as Map<String, dynamic>?),
        free: AiFree.fromJson(j['free'] as Map<String, dynamic>?),
        products: _list(j['products']).map(AiProduct.fromJson).toList(),
        legal: AiLegal.fromJson(j['legal'] as Map<String, dynamic>?),
      );

  AiProduct? product(String id) => products.where((p) => p.id == id).firstOrNull;

  AiStatus copyWith({int? remaining, AiFree? free}) => AiStatus(
        enabled: enabled,
        dailyLimit: dailyLimit,
        usedToday: remaining == null ? usedToday : dailyLimit - remaining,
        remaining: remaining ?? this.remaining,
        disclaimer: disclaimer,
        access: access,
        subscription: subscription,
        free: free ?? this.free,
        products: products,
        legal: legal,
      );

  AiStatus withRemaining(int remaining) => copyWith(remaining: remaining);
}

/// Ответ verify/restore: актуальная подписка и признак доступа.
class SubscriptionResult {
  final AiSubscription subscription;
  final bool access;
  const SubscriptionResult({required this.subscription, required this.access});

  factory SubscriptionResult.fromJson(Map<String, dynamic> j) =>
      SubscriptionResult(subscription: AiSubscription.fromJson(j['subscription'] as Map<String, dynamic>?), access: j['access'] == true);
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

/// Замена упражнения, если тренажёр занят (тоже из списка зала).
class ExerciseAlt {
  final int? equipmentId;
  final String name;
  const ExerciseAlt({this.equipmentId, required this.name});

  factory ExerciseAlt.fromJson(Map<String, dynamic> j) => ExerciseAlt(equipmentId: (j['equipment_id'] as num?)?.toInt(), name: _s(j['name']));
}

/// Упражнение плана v2. Старые планы (до s12) приходят строками — разбираем их в [Exercise.legacy].
class Exercise {
  final String name;
  final int? equipmentId; // null — собственный вес
  final String equipmentName;
  final int? sets;
  final String reps; // «10-12», «30 сек»
  final int? restSec;
  final String note;
  final List<ExerciseAlt> alternatives;
  const Exercise({required this.name, this.equipmentId, this.equipmentName = '', this.sets, this.reps = '', this.restSec, this.note = '', this.alternatives = const []});

  factory Exercise.legacy(String text) => Exercise(name: text);

  /// Принимает и строку (legacy), и объект (v2) — клиент не должен падать на старом плане.
  factory Exercise.parse(dynamic v) {
    if (v is Map<String, dynamic>) {
      return Exercise(
        name: _s(v['name']),
        equipmentId: (v['equipment_id'] as num?)?.toInt(),
        equipmentName: _s(v['equipment_name']),
        sets: (v['sets'] as num?)?.toInt(),
        reps: _s(v['reps']),
        restSec: (v['rest_sec'] as num?)?.toInt(),
        note: _s(v['note']),
        alternatives: _list(v['alternatives']).map(ExerciseAlt.fromJson).toList(),
      );
    }
    return Exercise.legacy(_s(v));
  }

  /// Подходы × повторы: «3 × 10-12»; пусто, если сервер не дал ни того ни другого (legacy).
  String get scheme {
    if (sets != null && reps.isNotEmpty) return '$sets × $reps';
    if (sets != null) return '$sets';
    return reps;
  }

  /// Упражнение, показанное вместо исходного при замене тренажёра (локально, на время сессии).
  Exercise swapped(ExerciseAlt alt) => Exercise(name: name, equipmentId: alt.equipmentId, equipmentName: alt.name, sets: sets, reps: reps, restSec: restSec, note: note, alternatives: alternatives);
}

class WorkoutDay {
  final String date;
  final int weekday;
  final String type; // gym | workout | rest (legacy «home» читаем как workout)
  final String title;
  final String? time;
  final String? end;
  final String? section;
  final String? trainer;
  final int durationMin;
  final List<Exercise> exercises;
  const WorkoutDay({required this.date, required this.weekday, required this.type, required this.title, this.time, this.end, this.section, this.trainer, this.durationMin = 0, this.exercises = const []});

  factory WorkoutDay.fromJson(Map<String, dynamic> j) {
    final type = _s(j['type'], 'rest');
    return WorkoutDay(
      date: _s(j['date']),
      weekday: _i(j['weekday']),
      type: type == 'home' ? 'workout' : type,
      title: _s(j['title']),
      time: j['time'] as String?,
      end: j['end'] as String?,
      section: j['section'] as String?,
      trainer: j['trainer'] as String?,
      durationMin: _i(j['duration_min']),
      exercises: ((j['exercises'] as List?) ?? const []).map(Exercise.parse).toList(),
    );
  }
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
  final int week;

  /// Дата → индексы выполненных упражнений.
  final Map<String, Set<int>> progress;
  final int? _donePercent;
  final bool trainerEdited;
  const AiPlan({
    required this.id,
    required this.kind,
    required this.createdAt,
    this.summary = '',
    this.tips = const [],
    this.workoutDays = const [],
    this.nutritionDays = const [],
    this.week = 1,
    this.progress = const {},
    int? donePercent,
    this.trainerEdited = false,
  }) : _donePercent = donePercent; // ignore: prefer_initializing_formals

  bool get isWorkout => kind == 'workout';

  factory AiPlan.fromJson(Map<String, dynamic> j) {
    final c = (j['content'] as Map<String, dynamic>?) ?? const {};
    final kind = _s(j['kind']);
    final prog = <String, Set<int>>{};
    final rawProg = j['progress'];
    if (rawProg is Map) {
      rawProg.forEach((k, v) => prog[k.toString()] = ((v as List?) ?? const []).whereType<num>().map((e) => e.toInt()).toSet());
    }
    return AiPlan(
      id: _i(j['id']),
      kind: kind,
      createdAt: _s(j['created_at']),
      summary: _s(c['summary']),
      tips: _strs(c['tips']),
      workoutDays: kind == 'workout' ? _list(c['days']).map(WorkoutDay.fromJson).toList() : const [],
      nutritionDays: kind == 'nutrition' ? _list(c['days']).map(NutritionDay.fromJson).toList() : const [],
      week: _i(j['week'] ?? c['week'], 1).clamp(1, 1000),
      progress: prog,
      donePercent: (j['done_percent'] as num?)?.toInt(),
      trainerEdited: j['trainer_edited'] == true,
    );
  }

  int get totalExercises => workoutDays.fold(0, (a, d) => a + d.exercises.length);
  int get doneCount => workoutDays.fold(0, (a, d) => a + doneInDay(d.date, d.exercises.length));

  int doneInDay(String date, int exerciseCount) => (progress[date] ?? const <int>{}).where((i) => i >= 0 && i < exerciseCount).length;
  bool isDone(String date, int index) => progress[date]?.contains(index) ?? false;

  /// Процент выполнения недели. Серверное значение приоритетно; при оптимистичной отметке пересчитываем локально.
  int get donePercent => _donePercent ?? percentOf(doneCount, totalExercises);

  static int percentOf(int done, int total) => total <= 0 ? 0 : (done * 100 / total).round();

  /// Неделя закончилась: последний день плана уже в прошлом.
  bool weekOver(DateTime today) {
    if (workoutDays.isEmpty) return false;
    final last = workoutDays.map((d) => d.date).reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    final d = DateTime.tryParse(last);
    return d != null && DateTime(d.year, d.month, d.day).isBefore(DateTime(today.year, today.month, today.day));
  }

  /// «Следующая неделя» доступна при ≥ 80 % выполнения либо когда неделя прошла (docs/API.md §9b).
  bool canAdvance(DateTime today) => isWorkout && totalExercises > 0 && (donePercent >= 80 || weekOver(today));

  /// Копия с отметкой одного упражнения; процент пересчитывается локально.
  AiPlan withMark(String date, int index, bool done) {
    final next = {for (final e in progress.entries) e.key: {...e.value}};
    final set = next.putIfAbsent(date, () => <int>{});
    done ? set.add(index) : set.remove(index);
    return AiPlan(
      id: id, kind: kind, createdAt: createdAt, summary: summary, tips: tips, workoutDays: workoutDays, nutritionDays: nutritionDays,
      week: week, progress: next, donePercent: null, trainerEdited: trainerEdited,
    );
  }
}

/// Тренажёр/инвентарь зала (GET /equipment, docs/API.md).
class Equipment {
  final int id;
  final String name;
  final String group; // muscle_group
  final int quantity;

  /// Название упражнения на этом тренажёре — только в демо-списке (сервер план строит сам).
  final String exercise;
  const Equipment({required this.id, required this.name, this.group = '', this.quantity = 1, this.exercise = ''});

  factory Equipment.fromJson(Map<String, dynamic> j) => Equipment(
        id: _i(j['id']),
        name: _s(j['name']),
        group: _s(j['muscle_group'] ?? j['group']),
        quantity: _i(j['quantity'], 1),
        exercise: _s(j['exercise']),
      );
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
