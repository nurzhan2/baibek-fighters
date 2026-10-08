import 'dart:typed_data';

import '../core/calorie_norm.dart';
import '../core/format.dart';
import '../models/ai_models.dart';
import 'ai_repository.dart';
import 'api_client.dart';
import 'demo_repositories.dart';

/// Демо ИИ-помощника: правдоподобные ответы без сети. Норма считается тем же кодом, что и в боевом режиме
/// (серверная формула зеркалится в `calcNorm`), поэтому числа в демо совпадают с реальными.
class DemoAiRepository implements AiRepository {
  final DemoStore s;
  DemoAiRepository(this.s) {
    _seed();
  }

  static const _limit = 20;
  int _used = 3;
  int _nextId = 1000;
  int _recognized = 0;
  final _food = <int, List<FoodEntry>>{};
  final _plans = <int, List<AiPlan>>{};
  final _chat = <int, List<ChatMessage>>{};

  /// Демо-подборка блюд «как с фото»: порции и БЖУ близки к реальным.
  static const _dishes = <List<RecognizedFood>>[
    [RecognizedFood(name: 'Плов с говядиной', grams: 320, kcal: 560, protein: 24, fat: 24, carbs: 61, confidence: 0.86)],
    [
      RecognizedFood(name: 'Гречка отварная', grams: 180, kcal: 220, protein: 8, fat: 2, carbs: 42, confidence: 0.9),
      RecognizedFood(name: 'Куриная грудка запечённая', grams: 150, kcal: 240, protein: 45, fat: 5, carbs: 0, confidence: 0.82),
      RecognizedFood(name: 'Салат из огурцов и помидоров', grams: 120, kcal: 55, protein: 1.5, fat: 3.5, carbs: 5, confidence: 0.74),
    ],
    [RecognizedFood(name: 'Лагман', grams: 400, kcal: 520, protein: 26, fat: 18, carbs: 62, confidence: 0.79)],
    [
      RecognizedFood(name: 'Омлет из двух яиц', grams: 140, kcal: 230, protein: 15, fat: 17, carbs: 3, confidence: 0.88),
      RecognizedFood(name: 'Хлеб цельнозерновой', grams: 50, kcal: 120, protein: 5, fat: 1.5, carbs: 22, confidence: 0.7),
    ],
  ];

  void _seed() {
    final today = isoDate(almatyToday());
    _food[1] = [
      FoodEntry(id: 1, date: today, meal: 'breakfast', name: 'Овсянка с бананом и орехами', grams: 280, kcal: 410, protein: 13, fat: 12, carbs: 62, source: 'manual'),
      FoodEntry(id: 2, date: today, meal: 'lunch', name: 'Плов с говядиной', grams: 300, kcal: 525, protein: 22, fat: 23, carbs: 57, source: 'photo'),
      FoodEntry(id: 3, date: today, meal: 'snack', name: 'Творог 5% с мёдом', grams: 150, kcal: 215, protein: 21, fat: 8, carbs: 14, source: 'manual'),
    ];
    final y = isoDate(almatyToday().subtract(const Duration(days: 1)));
    _food[1]!.addAll([
      FoodEntry(id: 4, date: y, meal: 'breakfast', name: 'Яичница из 3 яиц', grams: 180, kcal: 290, protein: 19, fat: 22, carbs: 3),
      FoodEntry(id: 5, date: y, meal: 'lunch', name: 'Лагман', grams: 400, kcal: 520, protein: 26, fat: 18, carbs: 62, source: 'photo'),
      FoodEntry(id: 6, date: y, meal: 'dinner', name: 'Гречка с курицей', grams: 330, kcal: 470, protein: 52, fat: 8, carbs: 46),
    ]);
  }

  CalorieNorm _norm(int profileId) {
    final p = s.profile(profileId);
    final since = almatyToday().subtract(const Duration(days: 28));
    final n = (s.attendances[profileId] ?? const []).where((a) => !parseDate(a.date).isBefore(since)).length;
    return calcNorm(
      gender: p.gender,
      weightKg: p.weightKg,
      heightCm: p.heightCm?.toDouble(),
      age: p.birthDate == null ? null : ageYears(parseDate(p.birthDate!), almatyToday()),
      goal: p.goal,
      sessionsPerWeek: n / 4,
      isChild: p.isChild,
    );
  }

  /// Платный запрос: списывает лимит, как сервер.
  void _spend() {
    if (_used >= _limit) throw const ApiException(429, 'ai_limit', 'Дневной лимит ИИ-запросов исчерпан. Попробуйте завтра');
    _used++;
  }

  @override
  Future<AiStatus> status() => s.run(() => AiStatus(
        enabled: true,
        dailyLimit: _limit,
        usedToday: _used,
        remaining: _limit - _used,
        disclaimer: 'Советы ИИ носят справочный характер и не заменяют врача или тренера. При травмах, болях и хронических заболеваниях сначала обратитесь к врачу.',
      ));

  @override
  Future<CalorieNorm> norm(int profileId) => s.run(() => _norm(profileId));

  @override
  Future<RecognitionResult> recognize(int profileId, Uint8List bytes, String filename) async {
    _spend();
    await Future<void>.delayed(s.latency == Duration.zero ? Duration.zero : const Duration(milliseconds: 1900));
    final items = _dishes[_recognized++ % _dishes.length];
    return RecognitionResult(items: items, comment: items.length > 1 ? 'Похоже на обед с гарниром — проверьте порции.' : 'Порция оценена по размеру тарелки.');
  }

  @override
  Future<FoodDay> foodDay(int profileId, String date) => s.run(() {
        final items = (_food[profileId] ?? const []).where((e) => e.date == date).toList();
        return FoodDay(date: date, items: items, totals: MacroTotals.sum(items), norm: _norm(profileId));
      });

  @override
  Future<FoodEntry> addFood(int profileId, {required String date, required String meal, required String name, int grams = 0, required int kcal, double protein = 0, double fat = 0, double carbs = 0, String source = 'manual'}) => s.run(() {
        final e = FoodEntry(id: _nextId++, date: date, meal: meal, name: name, grams: grams, kcal: kcal, protein: protein, fat: fat, carbs: carbs, source: source);
        (_food[profileId] ??= []).add(e);
        return e;
      });

  @override
  Future<FoodEntry> updateFood(int id, {String? meal, String? name, int? grams, int? kcal, double? protein, double? fat, double? carbs}) => s.run(() {
        for (final list in _food.values) {
          final i = list.indexWhere((e) => e.id == id);
          if (i < 0) continue;
          final o = list[i];
          return list[i] = FoodEntry(
            id: o.id,
            date: o.date,
            meal: meal ?? o.meal,
            name: name ?? o.name,
            grams: grams ?? o.grams,
            kcal: kcal ?? o.kcal,
            protein: protein ?? o.protein,
            fat: fat ?? o.fat,
            carbs: carbs ?? o.carbs,
            source: o.source,
          );
        }
        throw const ApiException(404, 'food_not_found', 'Запись не найдена');
      });

  @override
  Future<void> deleteFood(int id) => s.run(() {
        for (final list in _food.values) {
          list.removeWhere((e) => e.id == id);
        }
      });

  @override
  Future<List<AiPlan>> plans(int profileId, {String? kind}) => s.run(() => (_plans[profileId] ?? const []).where((p) => kind == null || p.kind == kind).toList().reversed.take(1).toList());

  static const _homeWork = <List<String>>[
    ['Скакалка: 5 × 2 мин', 'Отжимания: 4 × 15', 'Приседания с прыжком: 4 × 12', 'Планка: 3 × 45 с', 'Растяжка: 10 мин'],
    ['Бег лёгкий: 30 мин', 'Бёрпи: 4 × 10', 'Подтягивания или тяга резины: 4 × 8', 'Скручивания: 3 × 20'],
    ['Бой с тенью: 6 × 2 мин', 'Выпады: 3 × 12 на ногу', 'Отжимания на кулаках: 3 × 10', 'Шея и мобильность: 10 мин'],
  ];

  @override
  Future<AiPlan> generateWorkout(int profileId, {int? perWeek, String notes = ''}) async {
    _spend();
    await Future<void>.delayed(s.latency == Duration.zero ? Duration.zero : const Duration(milliseconds: 2200));
    final today = almatyToday();
    final main = s.mainMembership(profileId);
    final secIds = (main?.sectionIds.isNotEmpty ?? false) ? main!.sectionIds : s.profile(profileId).sectionIds;
    var home = 0;
    final days = <WorkoutDay>[];
    for (var i = 0; i < 7; i++) {
      final d = today.add(Duration(days: i));
      final slots = DemoStore.slots.where((x) => x.wd == d.weekday - 1 && secIds.contains(x.section)).toList();
      if (slots.isNotEmpty) {
        final x = slots.first;
        final sec = DemoStore.sections.firstWhere((e) => e.id == x.section);
        final tr = DemoStore.trainers.firstWhere((e) => e.id == x.trainer);
        days.add(WorkoutDay(
          date: isoDate(d), weekday: d.weekday - 1, type: 'gym', title: sec.name, time: x.from, end: x.to, section: sec.name, trainer: tr.name, durationMin: 90,
          exercises: const ['Разминка и суставная гимнастика: 10 мин', 'Техника и работа в парах по заданию тренера', 'Заминка и растяжка: 10 мин'],
        ));
      } else if (i > 0 && home < 2 && (perWeek ?? 4) > days.where((e) => e.type == 'gym').length + home) {
        days.add(WorkoutDay(date: isoDate(d), weekday: d.weekday - 1, type: 'home', title: 'ОФП дома', durationMin: 35, exercises: _homeWork[home % _homeWork.length]));
        home++;
      } else {
        days.add(WorkoutDay(date: isoDate(d), weekday: d.weekday - 1, type: 'rest', title: 'Отдых и восстановление'));
      }
    }
    final plan = AiPlan(
      id: _nextId++,
      kind: 'workout',
      createdAt: DateTime.now().toUtc().toIso8601String(),
      summary: 'Неделя построена вокруг ваших занятий в зале: между ними — лёгкая домашняя работа и обязательные дни отдыха, чтобы тело успевало восстанавливаться.',
      tips: const ['Пейте воду в течение дня, а не только на тренировке.', 'Сон 7–9 часов — лучшее восстановление.', 'Если чувствуете боль в суставе — пропустите нагрузку и покажитесь врачу.'],
      workoutDays: days,
    );
    (_plans[profileId] ??= []).add(plan);
    return plan;
  }

  @override
  Future<AiPlan> generateNutrition(int profileId, {int days = 1, String preferences = ''}) async {
    final norm = _norm(profileId);
    if (!norm.ready) throw const ApiException(422, 'profile_incomplete', 'Для плана питания укажите пол, рост, вес и дату рождения в профиле');
    _spend();
    await Future<void>.delayed(s.latency == Duration.zero ? Duration.zero : const Duration(milliseconds: 2200));
    final k = norm.kcal;
    PlannedMeal meal(String m, String title, List<String> items, double share) {
      final kc = (k * share / 10).round() * 10;
      return PlannedMeal(meal: m, title: title, items: items, kcal: kc, protein: (norm.protein * share).round(), fat: (norm.fat * share).round(), carbs: (norm.carbs * share).round());
    }

    final menus = <List<PlannedMeal>>[
      [
        meal('breakfast', 'Овсянка с бананом и орехами', ['Овсяные хлопья — 80 г', 'Молоко 2,5% — 200 мл', 'Банан — 1 шт.', 'Грецкие орехи — 20 г'], 0.25),
        meal('lunch', 'Плов с говядиной и салат', ['Плов — 300 г', 'Салат из огурцов и помидоров — 150 г'], 0.35),
        meal('dinner', 'Курица с гречкой', ['Куриная грудка — 180 г', 'Гречка — 180 г (в готовом виде)', 'Овощи на пару — 150 г'], 0.28),
        meal('snack', 'Творог с мёдом и айран', ['Творог 5% — 150 г', 'Мёд — 1 ч. л.', 'Айран — 250 мл'], 0.12),
      ],
      [
        meal('breakfast', 'Омлет с овощами и хлеб', ['Яйца — 3 шт.', 'Помидор, болгарский перец — 120 г', 'Хлеб цельнозерновой — 50 г'], 0.25),
        meal('lunch', 'Лагман с говядиной', ['Лагман — 400 г', 'Свежие овощи — 100 г'], 0.35),
        meal('dinner', 'Запечённая рыба с рисом', ['Рыба белая — 200 г', 'Рис — 150 г (в готовом виде)', 'Салат из капусты — 100 г'], 0.28),
        meal('snack', 'Кефир и яблоко', ['Кефир 1% — 300 мл', 'Яблоко — 1 шт.', 'Горсть миндаля — 20 г'], 0.12),
      ],
    ];
    final out = [
      for (var d = 0; d < days.clamp(1, 7); d++)
        NutritionDay(day: d + 1, totalKcal: menus[d % 2].fold(0, (a, b) => a + b.kcal), meals: menus[d % 2]),
    ];
    final plan = AiPlan(
      id: _nextId++,
      kind: 'nutrition',
      createdAt: DateTime.now().toUtc().toIso8601String(),
      summary: 'Меню на ${norm.kcal} ккал с упором на белок для восстановления после тренировок. Привычные продукты: плов, гречка, творог, айран.',
      tips: const ['Основной приём углеводов — за 2–3 часа до тренировки.', 'После тренировки — белок и немного углеводов.'],
      nutritionDays: out,
    );
    (_plans[profileId] ??= []).add(plan);
    return plan;
  }

  @override
  Future<List<ChatMessage>> chat(int profileId) => s.run(() => List.of(_chat[profileId] ?? const []));

  String _answer(String q) {
    final t = q.toLowerCase();
    bool has(List<String> w) => w.any(t.contains);
    if (has(['сгон', 'быстро сбросить', 'за неделю', 'обезвож', 'сауна', 'голод'])) {
      return 'Резко сгонять вес опасно: обезвоживание и голодание снижают силу и выносливость и бьют по здоровью. Безопасный темп — 0,5–1 кг в неделю: небольшой дефицит калорий, достаточно белка и сон. Если впереди турнир, обсудите весовую категорию с тренером заранее.';
    }
    if (has(['сон', 'восстанов', 'болят', 'мышц', 'устал'])) {
      return 'Для восстановления: сон 7–9 часов, белок 1,6–2 г на кг веса, вода и лёгкая активность в день отдыха — прогулка, растяжка. Если боль острая или не проходит больше 3–4 дней, лучше показаться врачу.';
    }
    if (has(['ккал', 'калор', 'питан', 'еда', 'поесть', 'белок', 'ужин', 'завтрак'])) {
      return 'За 2–3 часа до тренировки — сложные углеводы и немного белка: гречка с курицей, овсянка, плов без лишнего жира. После — белок и углеводы: творог, яйца, айран с хлебом. Свою норму калорий смотрите в дневнике питания.';
    }
    if (has(['удар', 'техник', 'джеб', 'защит', 'борьб', 'бросок', 'стойк'])) {
      return 'Техника растёт от повторений на медленном темпе: бой с тенью 3 × 3 минуты, работа на лапах и разбор ошибок с тренером. Следите за стойкой, дыханием и возвратом руки — скорость придёт позже.';
    }
    return 'Хороший вопрос! Если коротко: регулярные тренировки, сон и нормальное питание дают больше любых «секретов». Уточните, что именно интересует — питание, восстановление или техника — и я подскажу подробнее.';
  }

  @override
  Future<ChatReply> sendChat(int profileId, String message) async {
    _spend();
    await Future<void>.delayed(s.latency == Duration.zero ? Duration.zero : const Duration(milliseconds: 1400));
    final list = _chat[profileId] ??= [];
    final now = DateTime.now().toUtc().toIso8601String();
    final u = ChatMessage(id: _nextId++, role: 'user', content: message, createdAt: now);
    final a = ChatMessage(id: _nextId++, role: 'assistant', content: _answer(message), createdAt: now);
    list.addAll([u, a]);
    return ChatReply(user: u, reply: a, remaining: _limit - _used);
  }

  @override
  Future<void> clearChat(int profileId) => s.run(() => _chat[profileId]?.clear());
}
