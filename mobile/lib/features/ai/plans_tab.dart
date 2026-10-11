import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/ring.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ai_models.dart';
import 'ai_widgets.dart';

/// Планы на неделю: тренировки (по реальному расписанию) и питание (под норму калорий).
class PlansTab extends StatefulWidget {
  const PlansTab({super.key});

  @override
  State<PlansTab> createState() => _PlansTabState();
}

class _PlansTabState extends State<PlansTab> {
  int _perWeek = 4;
  int _nutritionDays = 1;
  int _nutritionDay = 0;
  bool _showForm = false; // форма генерации поверх уже существующего плана («Новый план»)
  final _prefs = TextEditingController();
  final _limits = TextEditingController();
  final _notes = TextEditingController();

  @override
  void dispose() {
    _prefs.dispose();
    _limits.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (mounted) showAiError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<AiController>();
    final s = S.of(context);
    final lang = context.watch<SessionController>().lang;
    return ListView(
      // таб-бар-остров плавает над контентом
      padding: EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, tabBarInset(context)),
      children: [
        _workout(c, s, lang),
        const SizedBox(height: 32),
        _nutrition(c, s, lang),
      ],
    );
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(text, style: AppTheme.title(20, w: FontWeight.w500)),
      );

  Widget _intro(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(text, style: AppTheme.caption.copyWith(fontSize: 14, height: 1.4)),
      );

  // ---------- тренировки ----------
  Future<void> _generateWorkout(AiController c) async {
    if (!c.hasAccess) return openPaywall(context);
    await _run(() async {
      await c.generateWorkout(perWeek: _perWeek, limitations: _limits.text.trim(), notes: _notes.text.trim());
      if (mounted) setState(() => _showForm = false);
    });
  }

  Future<void> _nextWeek(AiController c) async {
    if (!c.hasAccess) return openPaywall(context);
    await _run(c.nextWeek);
  }

  Widget _workout(AiController c, S s, String lang) {
    final plan = c.workoutPlan;
    final busy = c.generatingWorkout || c.advancing;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _heading(s.aiWorkoutPlan),
      if (busy)
        _Generating(text: s.aiGenerating)
      else if (plan != null && !_showForm) ...[
        _WeekHeader(plan: plan),
        const SizedBox(height: 12),
        _WorkoutView(plan: plan, lang: lang, onError: (e) => showAiError(context, e)),
        if (c.canAdvance()) ...[
          const SizedBox(height: 4),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.aiNextWeekHint, style: AppTheme.caption.copyWith(fontSize: 14, height: 1.4)),
              const SizedBox(height: 12),
              PrimaryButton(label: s.aiNextWeek, icon: Iconsax.arrow_right_3_copy, onTap: () => _nextWeek(c)),
            ]),
          ),
        ],
        const SizedBox(height: 12),
        AiDisclaimer(text: s.aiWorkoutDisclaimer),
        const SizedBox(height: 14),
        SecondaryButton(label: s.aiNewPlan, icon: Iconsax.magicpen_copy, onTap: () => c.hasAccess ? setState(() => _showForm = true) : openPaywall(context)),
      ] else if (!c.hasAccess)
        _LockedCard(text: s.aiPlansLocked, cta: s.aiUnlock, onTap: () => openPaywall(context))
      else ...[
        _intro(s.aiWorkoutIntro),
        if (c.equipment.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 14), child: AiDisclaimer(text: s.aiEquipmentCount(c.equipment.length))),
        NumberStepper(label: s.aiPerWeek, value: _perWeek, min: 1, max: 7, onChanged: (v) => setState(() => _perWeek = v.round())),
        const SizedBox(height: 12),
        AppField(label: s.aiLimitations, controller: _limits, hint: s.aiLimitationsHint, capitalization: TextCapitalization.sentences),
        const SizedBox(height: 12),
        AppField(label: s.aiWorkoutNotes, controller: _notes, hint: s.aiWorkoutNotesHint, capitalization: TextCapitalization.sentences),
        const SizedBox(height: 14),
        PrimaryButton(label: s.aiGenerate, icon: Iconsax.magicpen_copy, onTap: c.limitReached ? null : () => _generateWorkout(c)),
        if (plan != null) ...[
          const SizedBox(height: 10),
          SecondaryButton(label: s.cancel, height: 48, onTap: () => setState(() => _showForm = false)),
        ],
      ],
    ]);
  }

  // ---------- питание ----------
  Widget _nutrition(AiController c, S s, String lang) {
    final plan = c.nutritionPlan;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _heading(s.aiNutritionPlan),
      if (c.generatingNutrition)
        _Generating(text: s.aiGenerating)
      else ...[
        if (plan == null) _intro(s.aiNutritionIntro),
        if (plan != null) _NutritionView(plan: plan, lang: lang, day: plan.nutritionDays.isEmpty ? 0 : _nutritionDay.clamp(0, plan.nutritionDays.length - 1), onDay: (d) => setState(() => _nutritionDay = d)),
        const SizedBox(height: 14),
        SegmentSwitch<int>(options: [(1, s.aiOneDay), (7, s.aiWeek)], value: _nutritionDays, onChanged: (v) => setState(() => _nutritionDays = v)),
        const SizedBox(height: 12),
        AppField(label: s.aiPrefs, controller: _prefs, hint: s.aiPrefsHint, capitalization: TextCapitalization.sentences),
        const SizedBox(height: 12),
        SecondaryButton(
          label: plan == null ? s.aiGenerate : s.aiRegenerate,
          icon: c.hasAccess ? Iconsax.magicpen_copy : Iconsax.lock_copy,
          onTap: c.limitReached
              ? null
              : () => !c.hasAccess
                  ? openPaywall(context)
                  : _run(() async {
                      await c.generateNutrition(days: _nutritionDays, preferences: _prefs.text.trim());
                      if (mounted) setState(() => _nutritionDay = 0);
                    }),
        ),
      ],
    ]);
  }
}

class _Generating extends StatelessWidget {
  final String text;
  const _Generating({required this.text});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
      child: Column(children: [
        SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.lime)),
        const SizedBox(height: 14),
        Text(text, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 14, height: 1.4)),
      ]),
    );
  }
}

IconData _typeIcon(String type) => switch (type) {
      'gym' => Iconsax.weight_1_copy,
      'workout' => Iconsax.activity_copy,
      _ => Iconsax.moon_copy,
    };

String _typeLabel(S s, String type) => switch (type) {
      'gym' => s.aiPlanGym,
      'workout' => s.aiPlanWorkout,
      _ => s.aiPlanRest,
    };

/// Плашка «нужна подписка» вместо формы генерации.
class _LockedCard extends StatelessWidget {
  final String text;
  final String cta;
  final VoidCallback onTap;
  const _LockedCard({required this.text, required this.cta, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconBadge(Iconsax.lock_copy, size: 44, color: AppColors.lime),
          const SizedBox(width: 14),
          Expanded(child: Text(text, style: AppTheme.title(15, w: FontWeight.w400).copyWith(height: 1.35))),
        ]),
        const SizedBox(height: 14),
        PrimaryButton(label: cta, icon: Iconsax.magicpen_copy, onTap: onTap),
      ]),
    );
  }
}

/// Шапка недели: номер, процент выполнения, полоска, метка «Скорректировано тренером».
class _WeekHeader extends StatelessWidget {
  final AiPlan plan;
  const _WeekHeader({required this.plan});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final pct = plan.donePercent;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(child: Text(s.aiWeekN('${plan.week}').toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.display(26))),
          const SizedBox(width: 10),
          Flexible(child: Text(s.aiDonePercent('$pct'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(15, color: AppColors.lime, w: FontWeight.w500))),
        ]),
        const SizedBox(height: 12),
        ThinProgress(value: pct / 100, color: AppColors.lime, height: 8),
        if (plan.trainerEdited) ...[
          const SizedBox(height: 12),
          _TypePill(s.aiTrainerEdited, icon: Iconsax.user_tick_copy),
        ],
      ]),
    );
  }
}

class _WorkoutView extends StatelessWidget {
  final AiPlan plan;
  final String lang;
  final void Function(Object) onError;
  const _WorkoutView({required this.plan, required this.lang, required this.onError});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (plan.summary.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(plan.summary, style: AppTheme.title(15, w: FontWeight.w400).copyWith(height: 1.4))),
      for (final d in plan.workoutDays) Padding(padding: const EdgeInsets.only(bottom: 10), child: _WorkoutDayTile(plan: plan, day: d, lang: lang, onError: onError)),
      if (plan.tips.isNotEmpty) _Tips(tips: plan.tips, title: s.aiTips),
    ]);
  }
}

/// Мелкая пилюля surface3 (тип дня) — без цветных заливок.
class _TypePill extends StatelessWidget {
  final String text;
  final IconData? icon;
  const _TypePill(this.text, {this.icon});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: AppColors.lime), const SizedBox(width: 6)],
          Flexible(child: Text(text, style: AppTheme.caption.copyWith(fontSize: 12, color: icon != null ? AppColors.lime : null))),
        ]),
      );
}

class _WorkoutDayTile extends StatelessWidget {
  final AiPlan plan;
  final WorkoutDay day;
  final String lang;
  final void Function(Object) onError;
  const _WorkoutDayTile({required this.plan, required this.day, required this.lang, required this.onError});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = context.watch<AiController>();
    final date = parseDate(day.date);
    final isToday = date == almatyToday();
    final total = day.exercises.length;
    final done = plan.doneInDay(day.date, total);
    final subtitle = [
      if (day.time != null) '${day.time}–${day.end ?? ''}',
      if (day.trainer != null) day.trainer!,
      if (day.type == 'workout' && day.durationMin > 0) '${day.durationMin} ${s.minShort}',
    ].join(' · ');
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(AppSizes.rCard),
        // сегодняшний день выделяем лаймовой обводкой, как выбранную строку списка
        border: Border.all(color: isToday ? AppColors.lime : Colors.transparent, width: 1.5),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          // сегодняшний день раскрыт сразу — к упражнениям один тап
          key: PageStorageKey('${plan.id}|${day.date}'),
          initiallyExpanded: isToday && total > 0 && day.type == 'workout',
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: AppColors.text2,
          collapsedIconColor: AppColors.text3,
          enabled: total > 0,
          trailing: total == 0 ? const SizedBox.shrink() : null,
          leading: IconBadge(_typeIcon(day.type), size: 48),
          title: Row(children: [
            Flexible(child: Text('${Fmt.weekdayShort(date, lang)}, ${Fmt.dayMonthShort(date, lang)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 13))),
            const SizedBox(width: 8),
            Flexible(child: _TypePill(_typeLabel(s, day.type))),
          ]),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(day.title, style: AppTheme.title(17)),
              if (subtitle.isNotEmpty) Text(subtitle, style: AppTheme.caption.copyWith(fontSize: 14)),
              if (total > 0) ...[
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: ThinProgress(value: done / total, color: AppColors.lime, height: 4)),
                  const SizedBox(width: 10),
                  Text(s.aiDoneOf('$done', '$total'), style: AppTheme.caption.copyWith(fontSize: 12)),
                ]),
              ],
            ]),
          ),
          children: [
            for (var i = 0; i < total; i++)
              _ExerciseRow(
                exercise: c.exerciseView(plan, day, i),
                original: day.exercises[i],
                swapped: c.isSwapped(plan, day.date, i),
                done: plan.isDone(day.date, i),
                onToggle: () async {
                  try {
                    await c.toggleExercise(day.date, i);
                  } catch (e) {
                    onError(e);
                  }
                },
                onSwap: (alt) => c.swapExercise(plan, day.date, i, alt),
              ),
          ],
        ),
      ),
    );
  }
}

/// Строка упражнения: круг-отметка, название, тренажёр, «3 × 10-12 · отдых 90 с», замена.
class _ExerciseRow extends StatelessWidget {
  final Exercise exercise; // с учётом локальной замены
  final Exercise original;
  final bool swapped;
  final bool done;
  final VoidCallback onToggle;
  final ValueChanged<ExerciseAlt?> onSwap;
  const _ExerciseRow({required this.exercise, required this.original, required this.swapped, required this.done, required this.onToggle, required this.onSwap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = [
      if (exercise.scheme.isNotEmpty) exercise.scheme,
      if (exercise.restSec != null) s.aiRestSec('${exercise.restSec}'),
    ].join(' · ');
    // без тренажёра, но с подходами/повторами — упражнение с собственным весом; старый план (просто строка) подписи не получает
    final equipment = exercise.equipmentName.isNotEmpty ? exercise.equipmentName : (exercise.scheme.isNotEmpty ? s.aiBodyweight : '');
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          label: s.aiMarkDone,
          checked: done,
          child: Pressable(
            onTap: onToggle,
            scale: 0.9,
            child: SizedBox(
              width: 44,
              height: 44, // зона нажатия 44, сам круг меньше
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: done ? AppColors.limeGrad : null,
                    border: done ? null : Border.all(color: AppColors.text3, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: done ? Icon(Icons.check_rounded, size: 18, color: AppColors.onLime) : null,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(exercise.name, style: AppTheme.title(16, color: done ? AppColors.text2 : AppColors.text, w: FontWeight.w500).copyWith(decoration: done ? TextDecoration.lineThrough : null, decorationColor: AppColors.text3)),
              if (equipment.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(swapped ? '$equipment · ${s.aiSwapped}' : equipment, style: AppTheme.caption.copyWith(fontSize: 13, color: swapped ? AppColors.lime : AppColors.text2)),
                ),
              if (scheme.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(scheme, style: AppTheme.title(14, color: AppColors.text2, w: FontWeight.w400))),
              if (exercise.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(exercise.note, style: AppTheme.caption.copyWith(fontSize: 12, color: AppColors.text2))),
              if (original.alternatives.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Pressable(
                    onTap: () => showSwapSheet(context, original: original, swapped: swapped, onPick: onSwap),
                    scale: 0.96,
                    // пилюля 36 по высоте, зона нажатия 44 (невидимые поля сверху/снизу)
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Container(
                      constraints: const BoxConstraints(minHeight: 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(8)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Iconsax.repeat_copy, size: 15, color: AppColors.text2),
                        const SizedBox(width: 8),
                        Flexible(child: Text(s.aiSwapBusy, style: AppTheme.title(13, color: AppColors.text2, w: FontWeight.w400))),
                      ]),
                    ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Лист «Тренажёр занят?»: аналоги на ту же группу мышц из списка зала. Замена — только локально, на время сессии.
Future<void> showSwapSheet(BuildContext context, {required Exercise original, required bool swapped, required ValueChanged<ExerciseAlt?> onPick}) {
  return showAppSheet<void>(
    context,
    builder: (ctx) {
      final s = S.of(ctx);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.aiSwapTitle, style: AppTheme.title(22, w: FontWeight.w500)),
          const SizedBox(height: 6),
          Text(original.name, style: AppTheme.title(16, color: AppColors.lime)),
          const SizedBox(height: 6),
          Text(s.aiSwapHint, style: AppTheme.caption.copyWith(fontSize: 13, height: 1.4)),
          const SizedBox(height: 14),
          for (final a in original.alternatives)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Pressable(
                onTap: () {
                  onPick(a);
                  Navigator.pop(ctx);
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),
                  child: Row(children: [
                    IconBadge(Iconsax.weight_1_copy, size: 40, color: AppColors.lime),
                    const SizedBox(width: 12),
                    Expanded(child: Text(a.name, style: AppTheme.title(16, w: FontWeight.w500))),
                    const Icon(Iconsax.arrow_right_3_copy, size: 18, color: AppColors.text2),
                  ]),
                ),
              ),
            ),
          if (swapped) SecondaryButton(label: s.aiSwapRestore, height: 48, onTap: () {
            onPick(null);
            Navigator.pop(ctx);
          }),
        ]),
      );
    },
  );
}

class _Tips extends StatelessWidget {
  final List<String> tips;
  final String title;
  const _Tips({required this.tips, required this.title});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Iconsax.lamp_on_copy, size: 20, color: AppColors.lime),
          const SizedBox(width: 8),
          Text(title, style: AppTheme.title(16, w: FontWeight.w500)),
        ]),
        const SizedBox(height: 10),
        for (final t in tips) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $t', style: AppTheme.caption.copyWith(fontSize: 14, height: 1.4))),
      ]),
    );
  }
}

class _NutritionView extends StatelessWidget {
  final AiPlan plan;
  final String lang;
  final int day;
  final ValueChanged<int> onDay;
  const _NutritionView({required this.plan, required this.lang, required this.day, required this.onDay});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    if (plan.nutritionDays.isEmpty) return const SizedBox.shrink();
    final d = plan.nutritionDays[day];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (plan.summary.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(plan.summary, style: AppTheme.title(15, w: FontWeight.w400).copyWith(height: 1.4))),
      if (plan.nutritionDays.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FilterChips<int>(
            padding: EdgeInsets.zero,
            items: [for (var i = 0; i < plan.nutritionDays.length; i++) (i, s.aiDayN('${i + 1}'))],
            selected: day,
            onChanged: onDay,
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 12),
        child: Row(children: [
          Text(s.aiTotal, style: AppTheme.caption.copyWith(fontSize: 14)),
          const Spacer(),
          Text('${formatNum(d.totalKcal)} ${s.aiKcalUnit}', style: AppTheme.display(24)),
        ]),
      ),
      for (final m in d.meals)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                IconBadge(mealIcon(m.meal), size: 40),
                const SizedBox(width: 12),
                Expanded(child: Text(mealLabel(s, m.meal), style: AppTheme.title(15, color: AppColors.text2, w: FontWeight.w400))),
                _TypePill('${formatNum(m.kcal)} ${s.aiKcalUnit}'),
              ]),
              const SizedBox(height: 10),
              Text(m.title, style: AppTheme.title(17)),
              const SizedBox(height: 4),
              for (final it in m.items) Text('• $it', style: AppTheme.caption.copyWith(fontSize: 14, height: 1.4)),
              const SizedBox(height: 8),
              Text('${s.aiProteinShort} ${m.protein} · ${s.aiFatShort} ${m.fat} · ${s.aiCarbsShort} ${m.carbs}', style: AppTheme.caption.copyWith(fontSize: 13, color: AppColors.text2)),
            ]),
          ),
        ),
      if (plan.tips.isNotEmpty) _Tips(tips: plan.tips, title: s.aiTips),
    ]);
  }
}
