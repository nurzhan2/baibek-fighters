import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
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
  final _prefs = TextEditingController();

  @override
  void dispose() {
    _prefs.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<AiController>();
    final s = S.of(context);
    final lang = context.watch<SessionController>().lang;
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 120),
      children: [
        _workout(c, s, lang),
        const SizedBox(height: 22),
        _nutrition(c, s, lang),
      ],
    );
  }

  // ---------- тренировки ----------
  Widget _workout(AiController c, S s, String lang) {
    final plan = c.workoutPlan;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.aiWorkoutPlan, style: AppTheme.head(20)),
      const SizedBox(height: 12),
      if (c.generatingWorkout)
        _Generating(text: s.aiGenerating)
      else ...[
        if (plan == null) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(s.aiWorkoutIntro, style: const TextStyle(color: AppColors.textSecondary, height: 1.4))),
        if (plan != null) _WorkoutView(plan: plan, lang: lang),
        const SizedBox(height: 14),
        NumberStepper(label: s.aiPerWeek, value: _perWeek, min: 1, max: 7, onChanged: (v) => setState(() => _perWeek = v.round())),
        const SizedBox(height: 12),
        PrimaryButton(
          label: plan == null ? s.aiGenerate : s.aiRegenerate,
          icon: Icons.auto_awesome_rounded,
          onTap: c.limitReached ? null : () => _run(() => c.generateWorkout(perWeek: _perWeek)),
        ),
      ],
    ]);
  }

  // ---------- питание ----------
  Widget _nutrition(AiController c, S s, String lang) {
    final plan = c.nutritionPlan;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.aiNutritionPlan, style: AppTheme.head(20)),
      const SizedBox(height: 12),
      if (c.generatingNutrition)
        _Generating(text: s.aiGenerating)
      else ...[
        if (plan == null) Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(s.aiNutritionIntro, style: const TextStyle(color: AppColors.textSecondary, height: 1.4))),
        if (plan != null) _NutritionView(plan: plan, lang: lang, day: _nutritionDay.clamp(0, plan.nutritionDays.length - 1), onDay: (d) => setState(() => _nutritionDay = d)),
        const SizedBox(height: 14),
        SegmentSwitch<int>(options: [(1, s.aiOneDay), (7, s.aiWeek)], value: _nutritionDays, onChanged: (v) => setState(() => _nutritionDays = v)),
        const SizedBox(height: 12),
        LabeledField(label: s.aiPrefs, controller: _prefs, hint: s.aiPrefsHint, capitalization: TextCapitalization.sentences),
        const SizedBox(height: 12),
        PrimaryButton(
          label: plan == null ? s.aiGenerate : s.aiRegenerate,
          icon: Icons.auto_awesome_rounded,
          onTap: c.limitReached
              ? null
              : () => _run(() async {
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
        const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.primary)),
        const SizedBox(height: 14),
        Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, height: 1.4)),
      ]),
    );
  }
}

Color _typeColor(String type) => switch (type) {
      'gym' => AppColors.primary,
      'home' => AppColors.gold,
      _ => AppColors.frozen,
    };

IconData _typeIcon(String type) => switch (type) {
      'gym' => Icons.sports_mma_rounded,
      'home' => Icons.home_rounded,
      _ => Icons.self_improvement_rounded,
    };

String _typeLabel(S s, String type) => switch (type) {
      'gym' => s.aiPlanGym,
      'home' => s.aiPlanHome,
      _ => s.aiPlanRest,
    };

class _WorkoutView extends StatelessWidget {
  final AiPlan plan;
  final String lang;
  const _WorkoutView({required this.plan, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (plan.summary.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(plan.summary, style: const TextStyle(height: 1.4))),
      for (final d in plan.workoutDays) Padding(padding: const EdgeInsets.only(bottom: 8), child: _WorkoutDayTile(day: d, lang: lang)),
      if (plan.tips.isNotEmpty) _Tips(tips: plan.tips, title: s.aiTips),
    ]);
  }
}

class _WorkoutDayTile extends StatelessWidget {
  final WorkoutDay day;
  final String lang;
  const _WorkoutDayTile({required this.day, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final date = parseDate(day.date);
    final color = _typeColor(day.type);
    final isToday = date == almatyToday();
    final subtitle = [
      if (day.time != null) '${day.time}–${day.end ?? ''}',
      if (day.trainer != null) day.trainer!,
      if (day.type == 'home' && day.durationMin > 0) '${day.durationMin} ${s.minShort}',
    ].join(' · ');
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppSizes.radiusSmall + 4),
        border: Border.all(color: isToday ? color : AppColors.border.withValues(alpha: 0.6), width: isToday ? 1.6 : 1),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          shape: const Border(),
          collapsedShape: const Border(),
          enabled: day.exercises.isNotEmpty,
          trailing: day.exercises.isEmpty ? const SizedBox.shrink() : null,
          leading: Container(width: 40, height: 40, decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.16)), child: Icon(_typeIcon(day.type), color: color, size: 20)),
          title: Row(children: [
            Text('${Fmt.weekdayShort(date, lang)}, ${Fmt.dayMonthShort(date, lang)}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5, fontWeight: FontWeight.w600)),
            const SizedBox(width: 8),
            StatusPill(_typeLabel(s, day.type), color: color),
          ]),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(day.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: AppColors.text)),
              if (subtitle.isNotEmpty) Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
            ]),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final e in day.exercises)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(padding: const EdgeInsets.only(top: 7, right: 10), child: Container(width: 5, height: 5, decoration: BoxDecoration(shape: BoxShape.circle, color: color))),
                      Expanded(child: Text(e, style: const TextStyle(height: 1.35))),
                    ]),
                  ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tips extends StatelessWidget {
  final List<String> tips;
  final String title;
  const _Tips({required this.tips, required this.title});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.cardHigh,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Icon(Icons.lightbulb_rounded, size: 18, color: AppColors.gold), const SizedBox(width: 8), Text(title, style: AppTheme.head(15))]),
        const SizedBox(height: 8),
        for (final t in tips) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $t', style: const TextStyle(color: AppColors.textSecondary, height: 1.4))),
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
      if (plan.summary.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(plan.summary, style: const TextStyle(height: 1.4))),
      if (plan.nutritionDays.length > 1)
        SizedBox(
          height: 44,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 0; i < plan.nutritionDays.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: PickChip(label: s.aiDayN('${i + 1}'), selected: i == day, onTap: () => onDay(i)),
              ),
          ]),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        child: Text('${s.aiTotal}: ${formatNum(d.totalKcal)} ${s.aiKcalUnit}', style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
      ),
      for (final m in d.meals)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: const EdgeInsets.all(14),
            radius: AppSizes.radiusSmall + 4,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(mealIcon(m.meal), size: 18, color: AppColors.gold),
                const SizedBox(width: 8),
                Text(mealLabel(s, m.meal), style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('${formatNum(m.kcal)} ${s.aiKcalUnit}', style: AppTheme.head(15)),
              ]),
              const SizedBox(height: 6),
              Text(m.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              const SizedBox(height: 4),
              for (final it in m.items) Text('• $it', style: const TextStyle(color: AppColors.textSecondary, height: 1.4)),
              const SizedBox(height: 6),
              Text('${s.aiProteinShort} ${m.protein} · ${s.aiFatShort} ${m.fat} · ${s.aiCarbsShort} ${m.carbs}', style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            ]),
          ),
        ),
      if (plan.tips.isNotEmpty) _Tips(tips: plan.tips, title: s.aiTips),
    ]);
  }
}
