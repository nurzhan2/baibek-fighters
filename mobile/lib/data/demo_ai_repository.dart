import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/calorie_norm.dart';
import '../core/format.dart';
import '../models/ai_models.dart';
import 'ai_repository.dart';
import 'api_client.dart';
import 'demo_repositories.dart';
import 'demo_workout_planner.dart';
import 'iap_service.dart';

/// Демо ИИ-помощника: правдоподобные ответы без сети. Норма считается тем же кодом, что и в боевом режиме
/// (серверная формула зеркалится в `calcNorm`), поэтому числа в демо совпадают с реальными.
class DemoAiRepository implements AiRepository {
  final DemoStore s;

  /// Источник списка тренажёров: по умолчанию — asset `assets/demo/equipment.json`; в тестах подменяется.
  final Future<List<Equipment>> Function() equipmentLoader;
  DemoAiRepository(this.s, {Future<List<Equipment>> Function()? equipmentLoader}) : equipmentLoader = equipmentLoader ?? _loadEquipmentAsset;

  static Future<List<Equipment>> _loadEquipmentAsset() async {
    final j = jsonDecode(await rootBundle.loadString('assets/demo/equipment.json')) as Map<String, dynamic>;
    return ((j['items'] as List?) ?? const []).whereType<Map<String, dynamic>>().map(Equipment.fromJson).toList();
  }

  static const _freeKey = 'demo_ai_free_left';
  static const _freeTotal = 3;
  static const _limit = 20;
  final _params = <int, PlanParams>{};
  final _planStart = <int, DateTime>{};
  int _used = 0;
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

  /// Подписка хранится как «product|expires_iso» в shared_preferences — переживает перезапуск демо.
  Future<AiSubscription> _sub() async {
    final raw = (await SharedPreferences.getInstance()).getString(kDemoSubPrefKey);
    if (raw == null || !raw.contains('|')) return const AiSubscription();
    final parts = raw.split('|');
    final exp = DateTime.tryParse(parts[1]);
    final active = exp != null && exp.isAfter(DateTime.now());
    return AiSubscription(active: active, status: active ? 'active' : 'expired', productId: parts[0], platform: 'mock', expiresAt: exp, autoRenew: true);
  }

  Future<int> _freeLeft() async => (await SharedPreferences.getInstance()).getInt(_freeKey) ?? _freeTotal;

  Future<bool> _hasAccess() async => (await _sub()).active;

  /// Платное действие без подписки — как `402` на сервере.
  Future<void> _requireAccess() async {
    if (!await _hasAccess()) throw const ApiException(402, 'ai_subscription_required', 'Нужна подписка на ИИ');
  }

  @override
  Future<AiStatus> status() async {
    final sub = await _sub();
    final free = await _freeLeft();
    return s.run(() => AiStatus(
          enabled: true,
          dailyLimit: _limit,
          usedToday: _used,
          remaining: _limit - _used,
          disclaimer: 'Советы ИИ носят справочный характер и не заменяют врача или тренера. При травмах, болях и хронических заболеваниях сначала обратитесь к врачу.',
          access: sub.active,
          subscription: sub,
          free: AiFree(foodPhotosTotal: _freeTotal, foodPhotosLeft: free),
          products: const [
            AiProduct(id: kIapMonthly, period: 'month', price: 2490),
            AiProduct(id: kIapYearly, period: 'year', price: 19900, savePercent: 33),
          ],
        ));
  }

  @override
  Future<SubscriptionResult> verifySubscription(IapPurchase p) async {
    if (s.latency > Duration.zero) await Future<void>.delayed(s.latency); // нулевая задержка в виджет-тестах не создаёт таймер
    if (!kIapProducts.contains(p.productId)) throw const ApiException(400, 'iap_invalid', 'Покупка не найдена');
    final exp = DateTime.now().add(Duration(days: p.productId == kIapYearly ? 365 : 30));
    await (await SharedPreferences.getInstance()).setString(kDemoSubPrefKey, '${p.productId}|${exp.toIso8601String()}');
    final sub = await _sub();
    return SubscriptionResult(subscription: sub, access: sub.active);
  }

  @override
  Future<SubscriptionResult> restoreSubscription(List<IapPurchase> purchases) async {
    if (s.latency > Duration.zero) await Future<void>.delayed(s.latency); // нулевая задержка в виджет-тестах не создаёт таймер
    if (purchases.isEmpty) throw const ApiException(404, 'iap_nothing_to_restore', 'Нечего восстанавливать');
    // лучшая — годовая, если есть
    final best = purchases.firstWhere((p) => p.productId == kIapYearly, orElse: () => purchases.first);
    return verifySubscription(best);
  }

  @override
  Future<List<Equipment>> equipment() => equipmentLoader();

  @override
  Future<CalorieNorm> norm(int profileId) => s.run(() => _norm(profileId));

  @override
  Future<RecognitionResult> recognize(int profileId, Uint8List bytes, String filename) async {
    // без подписки — пробные фото (3), потом 402; с подпиской — дневной лимит
    if (await _hasAccess()) {
      _spend();
    } else {
      final left = await _freeLeft();
      if (left <= 0) throw const ApiException(402, 'ai_subscription_required', 'Пробные анализы фото закончились — нужна подписка');
      await (await SharedPreferences.getInstance()).setInt(_freeKey, left - 1);
    }
    if (s.latency > Duration.zero) await Future<void>.delayed(const Duration(milliseconds: 1900));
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

  GymSlotInfo? _gymFor(int profileId, DateTime d) {
    final main = s.mainMembership(profileId);
    final secIds = (main?.sectionIds.isNotEmpty ?? false) ? main!.sectionIds : s.profile(profileId).sectionIds;
    final slots = DemoStore.slots.where((x) => x.wd == d.weekday - 1 && secIds.contains(x.section)).toList();
    if (slots.isEmpty) return null;
    final x = slots.first;
    final sec = DemoStore.sections.firstWhere((e) => e.id == x.section);
    final tr = DemoStore.trainers.firstWhere((e) => e.id == x.trainer);
    return GymSlotInfo(time: x.from, end: x.to, section: sec.name, trainer: tr.name);
  }

  Future<AiPlan> _buildWorkout(int profileId, PlanParams params, {required DateTime start, int week = 1, AiPlan? prev}) async {
    final eq = await equipmentLoader();
    if (eq.isEmpty) throw const ApiException(422, 'no_equipment', 'В зале нет тренажёров — тренер должен добавить их в админке');
    final built = DemoWorkoutPlanner(eq).build(
      start: start,
      params: params,
      gymFor: (d) => _gymFor(profileId, d),
      week: week,
      prev: prev,
      prevPercent: prev?.donePercent ?? 0,
    );
    final plan = AiPlan(
      id: _nextId++,
      kind: 'workout',
      createdAt: DateTime.now().toUtc().toIso8601String(),
      summary: built.summary,
      tips: built.tips,
      workoutDays: built.days,
      week: week,
    );
    _params[plan.id] = params;
    _planStart[plan.id] = start;
    (_plans[profileId] ??= []).add(plan);
    return plan;
  }

  @override
  Future<AiPlan> generateWorkout(int profileId, {int? perWeek, String notes = '', String limitations = ''}) async {
    await _requireAccess();
    _spend();
    if (s.latency > Duration.zero) await Future<void>.delayed(const Duration(milliseconds: 2200));
    final p = s.profile(profileId);
    return _buildWorkout(
      profileId,
      PlanParams(perWeek: perWeek ?? 4, limitations: limitations, goal: p.goal ?? '', experience: p.experience ?? ''),
      start: almatyToday(),
    );
  }

  @override
  Future<AiPlan> nextWeek(int planId, {String notes = ''}) async {
    await _requireAccess();
    _spend();
    if (s.latency > Duration.zero) await Future<void>.delayed(const Duration(milliseconds: 1800));
    for (final e in _plans.entries) {
      final prev = e.value.where((x) => x.id == planId).firstOrNull;
      if (prev == null) continue;
      final today = almatyToday();
      final nextStart = (_planStart[planId] ?? today).add(const Duration(days: 7));
      return _buildWorkout(e.key, _params[planId] ?? const PlanParams(perWeek: 4), start: nextStart.isBefore(today) ? today : nextStart, week: prev.week + 1, prev: prev);
    }
    throw const ApiException(404, 'plan_not_found', 'План не найден');
  }

  @override
  Future<AiPlan> setProgress(int planId, {required String date, required int exercise, required bool done}) => s.run(() {
        for (final list in _plans.values) {
          final i = list.indexWhere((x) => x.id == planId);
          if (i >= 0) return list[i] = list[i].withMark(date, exercise, done);
        }
        throw const ApiException(404, 'plan_not_found', 'План не найден');
      });

  @override
  Future<AiPlan> generateNutrition(int profileId, {int days = 1, String preferences = ''}) async {
    final norm = _norm(profileId);
    if (!norm.ready) throw const ApiException(422, 'profile_incomplete', 'Для плана питания укажите пол, рост, вес и дату рождения в профиле');
    await _requireAccess();
    _spend();
    if (s.latency > Duration.zero) await Future<void>.delayed(const Duration(milliseconds: 2200));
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
    await _requireAccess();
    _spend();
    if (s.latency > Duration.zero) await Future<void>.delayed(const Duration(milliseconds: 1400));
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
