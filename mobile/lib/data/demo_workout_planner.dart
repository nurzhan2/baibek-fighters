import '../core/format.dart';
import '../models/ai_models.dart';

/// Занятие зала по расписанию (его подставляет демо-репозиторий из расписания секций клиента).
class GymSlotInfo {
  final String time;
  final String end;
  final String section;
  final String trainer;
  const GymSlotInfo({required this.time, required this.end, required this.section, required this.trainer});
}

/// Параметры генерации — хранятся вместе с планом, чтобы «следующая неделя» продолжала ту же линию.
class PlanParams {
  final int perWeek;
  final String limitations;
  final String goal;
  final String experience;
  const PlanParams({required this.perWeek, this.limitations = '', this.goal = '', this.experience = ''});
}

class PlannedWeek {
  final List<WorkoutDay> days;
  final String summary;
  final List<String> tips;
  const PlannedWeek(this.days, this.summary, this.tips);
}

/// Локальный генератор плана для демо. Детерминированный: без случайности, чтобы тесты и скриншоты были стабильны.
/// Правило: упражнения и замены берутся ТОЛЬКО из переданного списка тренажёров зала (как на сервере).
class DemoWorkoutPlanner {
  final List<Equipment> equipment;
  const DemoWorkoutPlanner(this.equipment);

  /// Дни недели ударной группы мышц для самостоятельных тренировок: чередуем, чтобы нагрузка не повторялась.
  static const _templates = <(String, List<String>)>[
    ('Грудь, спина и плечи', ['chest', 'back', 'shoulders']),
    ('Ноги и кор', ['legs', 'core']),
    ('Спина, руки и кардио', ['back', 'arms', 'cardio']),
    ('Плечи, грудь и кор', ['shoulders', 'chest', 'core']),
    ('Ноги и кардио', ['legs', 'cardio']),
  ];

  /// Упражнения с собственным весом — не привязаны к тренажёру (equipment_id = null).
  static const _bodyweight = <(String, int, String, String)>[
    ('Планка', 3, '40 сек', 'Спина прямая, живот втянут'),
    ('Отжимания', 3, '12-15', 'Корпус — ровная линия'),
    ('Скакалка', 4, '2 мин', 'Лёгкий темп, дыхание ровное'),
  ];

  /// Ограничения клиента → какие движения исключаем. Ключевые слова — по-русски, как их вводит пользователь.
  static bool _blocked(String limitations, Equipment e) {
    final l = limitations.toLowerCase();
    if (l.trim().isEmpty) return false;
    final n = '${e.name} ${e.exercise}'.toLowerCase();
    if (l.contains('колен') && e.group == 'legs' && (n.contains('присед') || n.contains('жим ногами') || n.contains('разгиб') || n.contains('смита'))) return true;
    if ((l.contains('спин') || l.contains('поясн')) && (n.contains('гиперэкст') || n.contains('присед') || n.contains('римск'))) return true;
    if (l.contains('плеч') && e.group == 'shoulders') return true;
    return false;
  }

  bool get hasEquipment => equipment.isNotEmpty;

  (int sets, String reps, int rest) _scheme(PlanParams p) {
    final newbie = p.experience == 'newbie' || p.experience.isEmpty;
    final sets = newbie ? 2 : (p.experience == 'pro' ? 4 : 3);
    return switch (p.goal) {
      'lose_weight' => (sets, '12-15', 60),
      'compete' => (sets + 1 > 4 ? 4 : sets + 1, '8-10', 120),
      'learn' => (sets, '10-12', 75),
      _ => (sets, '10-12', 90),
    };
  }

  /// Сколько раз уже брали тренажёр группы — для ротации между днями (детерминированно).
  Exercise? _pick(String group, PlanParams p, int rotate, Set<int> used) {
    final pool = equipment.where((e) => e.group == group && !_blocked(p.limitations, e)).toList();
    if (pool.isEmpty) return null;
    final free = pool.where((e) => !used.contains(e.id)).toList();
    final list = free.isEmpty ? pool : free;
    final e = list[rotate % list.length];
    used.add(e.id);
    final alts = pool.where((x) => x.id != e.id).take(2).map((x) => ExerciseAlt(equipmentId: x.id, name: x.name)).toList();
    final isCardio = group == 'cardio';
    final (sets, reps, rest) = _scheme(p);
    return Exercise(
      name: e.exercise.isEmpty ? e.name : e.exercise,
      equipmentId: e.id,
      equipmentName: e.name,
      sets: isCardio ? 1 : sets,
      reps: isCardio ? '15 мин' : reps,
      restSec: isCardio ? null : rest,
      alternatives: alts,
    );
  }

  /// Неделя от [start]. [gymFor] — занятие зала на дату или null. [prev]/[prevPercent] — прошлая неделя (прогрессия).
  PlannedWeek build({
    required DateTime start,
    required PlanParams params,
    required GymSlotInfo? Function(DateTime day) gymFor,
    required int week,
    AiPlan? prev,
    int prevPercent = 0,
  }) {
    final dates = [for (var i = 0; i < 7; i++) DateTime(start.year, start.month, start.day + i)];
    final gym = [for (final d in dates) gymFor(d)];
    final gymCount = gym.where((g) => g != null).length;
    // минимум один день отдыха в неделю: больше 6 тренировок не планируем, как и на сервере
    final need = (params.perWeek.clamp(1, 6) - gymCount).clamp(0, 5);

    // Самостоятельные тренировки ставим на дни без зала и, по возможности, не подряд.
    final free = [for (var i = 0; i < 7; i++) if (gym[i] == null) i];
    final chosen = <int>[];
    final training = {for (var i = 0; i < 7; i++) i: gym[i] != null};
    for (final i in free) {
      if (chosen.length >= need) break;
      if (i > 0 && training[i - 1] == true) continue;
      chosen.add(i);
      training[i] = true;
    }
    for (final i in free) {
      if (chosen.length >= need) break;
      if (!chosen.contains(i)) chosen.add(i);
    }

    final days = <WorkoutDay>[];
    var tpl = week - 1; // со сменой недели шаблоны сдвигаются
    for (var i = 0; i < 7; i++) {
      final d = dates[i];
      final g = gym[i];
      if (g != null) {
        days.add(WorkoutDay(
          date: isoDate(d), weekday: d.weekday - 1, type: 'gym', title: g.section, time: g.time, end: g.end, section: g.section, trainer: g.trainer, durationMin: 90,
          exercises: const [
            Exercise(name: 'Разминка и суставная гимнастика', reps: '10 мин', note: 'Перед занятием'),
            Exercise(name: 'Растяжка и заминка', reps: '10 мин', note: 'После занятия'),
          ],
        ));
      } else if (chosen.contains(i) && hasEquipment) {
        final (title, groups) = _templates[tpl % _templates.length];
        final used = <int>{};
        final ex = <Exercise>[];
        for (var k = 0; k < groups.length; k++) {
          final first = _pick(groups[k], params, tpl + k, used);
          if (first != null) ex.add(first);
          // для крупных групп берём второе упражнение — в зале обычно несколько тренажёров на группу
          if (first != null && groups[k] != 'cardio' && groups[k] != 'core' && params.experience != 'newbie') {
            final second = _pick(groups[k], params, tpl + k + 1, used);
            if (second != null && second.equipmentId != first.equipmentId) ex.add(second);
          }
        }
        final bw = _bodyweight[tpl % _bodyweight.length];
        ex.add(Exercise(name: bw.$1, sets: bw.$2, reps: bw.$3, restSec: 45, note: bw.$4));
        days.add(WorkoutDay(date: isoDate(d), weekday: d.weekday - 1, type: 'workout', title: title, durationMin: 55, exercises: _progress(ex, prev, prevPercent)));
        tpl++;
      } else {
        days.add(WorkoutDay(date: isoDate(d), weekday: d.weekday - 1, type: 'rest', title: 'Отдых и восстановление'));
      }
    }

    final limNote = params.limitations.trim().isEmpty ? '' : ' Учтено ограничение: «${params.limitations.trim()}» — нагрузка на проблемную зону исключена.';
    final progNote = week > 1
        ? (prevPercent >= 80 ? ' Прошлая неделя выполнена на $prevPercent % — нагрузка выросла.' : prevPercent < 50 ? ' Прошлая неделя далась тяжело ($prevPercent %) — нагрузку немного снизили.' : ' Нагрузка осталась на прежнем уровне.')
        : '';
    final total = chosen.length + gymCount;
    final word = total % 10 == 1 && total % 100 != 11 ? 'тренировка' : (total % 10 >= 2 && total % 10 <= 4 && (total % 100 < 10 || total % 100 >= 20) ? 'тренировки' : 'тренировок');
    final summary = 'Неделя $week: $total $word. Упражнения подобраны только из тренажёров вашего зала.$limNote$progNote';
    return PlannedWeek(days, summary, const [
      'Если тренажёр занят — нажмите «Заменить»: предложим аналог на ту же группу мышц.',
      'Между тяжёлыми днями — отдых; сон 7–9 часов — лучшее восстановление.',
      'Рабочий вес подбирайте так, чтобы последние 2 повторения давались с усилием, но с чистой техникой.',
    ]);
  }

  /// Прогрессия: ≥ 80 % — добавляем подход/повторы, < 50 % — облегчаем (docs/API.md §9b).
  /// Базой берём упражнение с прошлой недели (если оно там было), иначе прогрессия не накапливалась бы от недели к неделе.
  List<Exercise> _progress(List<Exercise> ex, AiPlan? prev, int percent) {
    if (prev == null) return ex;
    final delta = percent >= 80 ? 1 : (percent < 50 ? -1 : 0);
    final before = {for (final d in prev.workoutDays) for (final e in d.exercises) e.name: e};
    return [
      for (final e in ex)
        () {
          final base = before[e.name] ?? e;
          // кардио и упражнения с собственным весом не усложняем — только тренажёрные подходы
          if (base.sets == null || base.sets! <= 1 || base.equipmentId == null) return e;
          final sets = base.sets!;
          final grow = delta > 0 && sets >= 4; // подходов уже много — растим повторы
          return Exercise(
            name: e.name, equipmentId: e.equipmentId, equipmentName: e.equipmentName,
            sets: grow ? sets : (sets + delta).clamp(2, 5),
            reps: grow ? bumpReps(base.reps, 2) : base.reps,
            restSec: e.restSec, note: e.note, alternatives: e.alternatives,
          );
        }(),
    ];
  }

  /// «10-12» + 2 → «12-14»; «40 сек» + 2 → «42 сек».
  static String bumpReps(String reps, int by) => reps.replaceAllMapped(RegExp(r'\d+'), (m) => '${int.parse(m[0]!) + by}');
}
