import 'dart:typed_data';

import '../core/format.dart';
import '../data/ai_repository.dart';
import '../models/ai_models.dart';
import 'base.dart';

/// ИИ-помощник: дневник питания, распознавание по фото, планы, чат. Данные привязаны к выбранному профилю.
/// Ошибки платных действий (распознавание, генерация, чат) пробрасываются на экран — он показывает снэкбар.
class AiController extends ProfileScoped {
  final AiRepository repo;
  AiController(super.session, this.repo);

  AiStatus status = const AiStatus();
  late String date = isoDate(almatyToday());
  FoodDay? day;
  AiPlan? workoutPlan;
  AiPlan? nutritionPlan;
  List<ChatMessage> messages = [];

  bool recognizing = false;
  bool generatingWorkout = false;
  bool generatingNutrition = false;
  bool sending = false;
  bool _loaded = false;
  int _dayRequest = 0;

  /// Тренажёры зала (для подписи «план строится из N тренажёров»); пусто, если список не загрузился.
  List<Equipment> equipment = [];

  /// Локальные замены тренажёра на время сессии: ключ `планID|дата|индекс` → выбранная альтернатива.
  final Map<String, ExerciseAlt> _swaps = {};
  bool advancing = false;
  int _tempId = 0;

  bool get loaded => _loaded;
  bool get isToday => date == isoDate(almatyToday());
  /// Дневной лимит имеет смысл только у подписчика; без подписки платное закрывает пейволл, а не лимит.
  bool get limitReached => status.enabled && status.access && status.remaining <= 0;

  bool get hasAccess => status.access;
  int get freePhotosLeft => status.free.foodPhotosLeft;

  /// Фото еды доступно: по подписке либо пока не кончились пробные.
  bool get canSnap => hasAccess || freePhotosLeft > 0;

  /// Для карточки на главной: грузим один раз, дальше — по `reload`.
  Future<void> ensureLoaded() async {
    if (_loaded || loading) return;
    await reload();
  }

  @override
  Future<void> reload({bool silent = false}) async {
    await guard(() async {
      final pid = profileId;
      date = isoDate(almatyToday());
      final results = await Future.wait([
        repo.status(),
        repo.foodDay(pid, date),
        repo.plans(pid, kind: 'workout'),
        repo.plans(pid, kind: 'nutrition'),
        repo.chat(pid),
        repo.equipment().catchError((_) => <Equipment>[]),
      ]);
      status = results[0] as AiStatus;
      day = results[1] as FoodDay;
      workoutPlan = (results[2] as List<AiPlan>).firstOrNull;
      nutritionPlan = (results[3] as List<AiPlan>).firstOrNull;
      messages = results[4] as List<ChatMessage>;
      equipment = results[5] as List<Equipment>;
      _loaded = true;
      markLoaded();
    }, silent: silent && _loaded);
  }

  Future<void> loadDay(String newDate) async {
    final prev = date;
    date = newDate;
    final req = ++_dayRequest;
    notifyListeners();
    try {
      final d = await repo.foodDay(profileId, newDate);
      if (req != _dayRequest || disposed) return; // пока грузили, выбрали другой день
      day = d;
    } catch (_) {
      // не загрузился новый день — остаёмся на прежнем, а не показываем еду одного дня под датой другого
      if (req == _dayRequest) date = prev;
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> shiftDay(int delta) async {
    final cur = parseDate(date);
    final next = DateTime(cur.year, cur.month, cur.day + delta);
    if (next.isAfter(almatyToday())) return;
    try {
      await loadDay(isoDate(next));
    } catch (_) {} // вызывается из onTap без await; контроллер уже откатил день
  }

  Future<void> _refreshStatus() async {
    try {
      status = await repo.status();
    } catch (_) {
      // счётчик лимита — не критично
    }
  }

  /// Обновить статус подписки (после покупки/восстановления) и сообщить экранам.
  Future<void> refreshStatus() async {
    await _refreshStatus();
    notifyListeners();
  }

  // ---------- еда ----------
  Future<RecognitionResult> recognize(Uint8List bytes, String filename) async {
    if (recognizing) throw StateError('busy'); // повторное нажатие тратило бы второй запрос из дневного лимита
    recognizing = true;
    notifyListeners();
    try {
      return await repo.recognize(profileId, bytes, filename);
    } finally {
      recognizing = false;
      await _refreshStatus();
      notifyListeners();
    }
  }

  /// Сохраняет блюда в дневник на выбранный день (клиент мог поправить значения).
  Future<void> saveFood(List<RecognizedFood> items, String meal, {String source = 'photo'}) async {
    // если упало посреди списка, уже сохранённые блюда не должны сохраниться повторно при повторе — обновляем день в finally
    try {
      for (final it in items) {
        await repo.addFood(profileId, date: date, meal: meal, name: it.name, grams: it.grams, kcal: it.kcal, protein: it.protein, fat: it.fat, carbs: it.carbs, source: source);
      }
    } finally {
      try {
        await loadDay(date);
      } catch (_) {}
    }
  }

  Future<void> editFood(FoodEntry e, {String? meal, String? name, int? grams, int? kcal}) async {
    await repo.updateFood(e.id, meal: meal, name: name, grams: grams, kcal: kcal);
    await loadDay(date);
  }

  Future<void> deleteFood(FoodEntry e) async {
    try {
      await repo.deleteFood(e.id);
    } finally {
      await loadDay(date).catchError((_) {}); // и при ошибке вернуть строку на место
    }
  }

  // ---------- планы ----------
  Future<void> generateWorkout({int? perWeek, String notes = '', String limitations = ''}) async {
    if (generatingWorkout) return;
    generatingWorkout = true;
    notifyListeners();
    try {
      workoutPlan = await repo.generateWorkout(profileId, perWeek: perWeek, notes: notes, limitations: limitations);
      _swaps.clear();
    } finally {
      generatingWorkout = false;
      await _refreshStatus();
      notifyListeners();
    }
  }

  /// Следующая неделя: прогрессия на основе выполнения прошлой.
  Future<void> nextWeek({String notes = ''}) async {
    final plan = workoutPlan;
    if (plan == null || advancing) return;
    advancing = true;
    notifyListeners();
    try {
      workoutPlan = await repo.nextWeek(plan.id, notes: notes);
      _swaps.clear();
    } finally {
      advancing = false;
      await _refreshStatus();
      notifyListeners();
    }
  }

  bool canAdvance() => workoutPlan?.canAdvance(almatyToday()) ?? false;

  /// Отметка упражнения: сначала меняем локально (мгновенный отклик), потом сервер; ошибка — откат.
  Future<void> toggleExercise(String date, int index) async {
    final plan = workoutPlan;
    if (plan == null) return;
    final done = !plan.isDone(date, index);
    workoutPlan = plan.withMark(date, index, done);
    notifyListeners();
    try {
      final fresh = await repo.setProgress(plan.id, date: date, exercise: index, done: done);
      if (workoutPlan?.id == plan.id) workoutPlan = fresh;
    } catch (_) {
      if (workoutPlan?.id == plan.id) workoutPlan = workoutPlan!.withMark(date, index, !done);
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  String _swapKey(AiPlan plan, String date, int index) => '${plan.id}|$date|$index';

  /// Упражнение так, как его показываем: с учётом локальной замены тренажёра.
  Exercise exerciseView(AiPlan plan, WorkoutDay day, int index) {
    final e = day.exercises[index];
    final alt = _swaps[_swapKey(plan, day.date, index)];
    return alt == null ? e : e.swapped(alt);
  }

  bool isSwapped(AiPlan plan, String date, int index) => _swaps.containsKey(_swapKey(plan, date, index));

  /// Замена только для текущей сессии: на сервер не уходит (тренажёр занят сегодня, а не навсегда).
  void swapExercise(AiPlan plan, String date, int index, ExerciseAlt? alt) {
    final k = _swapKey(plan, date, index);
    alt == null ? _swaps.remove(k) : _swaps[k] = alt;
    notifyListeners();
  }

  Future<void> generateNutrition({int days = 1, String preferences = ''}) async {
    if (generatingNutrition) return;
    generatingNutrition = true;
    notifyListeners();
    try {
      nutritionPlan = await repo.generateNutrition(profileId, days: days, preferences: preferences);
    } finally {
      generatingNutrition = false;
      await _refreshStatus();
      notifyListeners();
    }
  }

  // ---------- чат ----------
  Future<void> sendChat(String text) async {
    if (sending) return;
    final temp = ChatMessage(id: --_tempId, role: 'user', content: text);
    messages = [...messages, temp];
    sending = true;
    notifyListeners();
    try {
      final r = await repo.sendChat(profileId, text);
      messages = [...messages.where((m) => m.id != temp.id), r.user, r.reply];
      status = status.withRemaining(r.remaining);
    } catch (_) {
      messages = messages.where((m) => m.id != temp.id).toList(); // сообщение не ушло — убираем «пузырь»
      rethrow;
    } finally {
      sending = false;
      notifyListeners();
    }
  }

  Future<void> clearChat() async {
    await repo.clearChat(profileId);
    messages = [];
    notifyListeners();
  }

  @override
  void onLoggedOut() {
    _loaded = false;
    day = null;
    workoutPlan = null;
    nutritionPlan = null;
    messages = [];
    equipment = [];
    _swaps.clear();
    status = const AiStatus();
    notifyListeners();
  }
}
