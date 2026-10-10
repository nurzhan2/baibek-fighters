import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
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
      // нижний отступ >= 120: таб-бар плавает над контентом
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 130),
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
  Widget _workout(AiController c, S s, String lang) {
    final plan = c.workoutPlan;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _heading(s.aiWorkoutPlan),
      if (c.generatingWorkout)
        _Generating(text: s.aiGenerating)
      else ...[
        if (plan == null) _intro(s.aiWorkoutIntro),
        if (plan != null) _WorkoutView(plan: plan, lang: lang),
        const SizedBox(height: 14),
        NumberStepper(label: s.aiPerWeek, value: _perWeek, min: 1, max: 7, onChanged: (v) => setState(() => _perWeek = v.round())),
        const SizedBox(height: 12),
        SecondaryButton(
          label: plan == null ? s.aiGenerate : s.aiRegenerate,
          icon: Iconsax.magicpen_copy,
          onTap: c.limitReached ? null : () => _run(() => c.generateWorkout(perWeek: _perWeek)),
        ),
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
          icon: Iconsax.magicpen_copy,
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
        const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.lime)),
        const SizedBox(height: 14),
        Text(text, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 14, height: 1.4)),
      ]),
    );
  }
}

IconData _typeIcon(String type) => switch (type) {
      'gym' => Iconsax.weight_1_copy,
      'home' => Iconsax.home_2_copy,
      _ => Iconsax.moon_copy,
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
      if (plan.summary.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(plan.summary, style: AppTheme.title(15, w: FontWeight.w400).copyWith(height: 1.4))),
      for (final d in plan.workoutDays) Padding(padding: const EdgeInsets.only(bottom: 10), child: _WorkoutDayTile(day: d, lang: lang)),
      if (plan.tips.isNotEmpty) _Tips(tips: plan.tips, title: s.aiTips),
    ]);
  }
}

/// Мелкая пилюля surface3 (тип дня) — без цветных заливок.
class _TypePill extends StatelessWidget {
  final String text;
  const _TypePill(this.text);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: AppTheme.caption.copyWith(fontSize: 12)),
      );
}

class _WorkoutDayTile extends StatelessWidget {
  final WorkoutDay day;
  final String lang;
  const _WorkoutDayTile({required this.day, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final date = parseDate(day.date);
    final isToday = date == almatyToday();
    final subtitle = [
      if (day.time != null) '${day.time}–${day.end ?? ''}',
      if (day.trainer != null) day.trainer!,
      if (day.type == 'home' && day.durationMin > 0) '${day.durationMin} ${s.minShort}',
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
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: AppColors.text2,
          collapsedIconColor: AppColors.text3,
          enabled: day.exercises.isNotEmpty,
          trailing: day.exercises.isEmpty ? const SizedBox.shrink() : null,
          leading: IconBadge(_typeIcon(day.type), size: 48),
          title: Row(children: [
            Flexible(child: Text('${Fmt.weekdayShort(date, lang)}, ${Fmt.dayMonthShort(date, lang)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 13))),
            const SizedBox(width: 8),
            _TypePill(_typeLabel(s, day.type)),
          ]),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(day.title, style: AppTheme.title(17)),
              if (subtitle.isNotEmpty) Text(subtitle, style: AppTheme.caption.copyWith(fontSize: 14)),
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
                      Padding(padding: const EdgeInsets.only(top: 8, right: 10), child: Container(width: 5, height: 5, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.lime))),
                      Expanded(child: Text(e, style: AppTheme.title(15, w: FontWeight.w400).copyWith(height: 1.35))),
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
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Iconsax.lamp_on_copy, size: 20, color: AppColors.lime),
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
              Text('${s.aiProteinShort} ${m.protein} · ${s.aiFatShort} ${m.fat} · ${s.aiCarbsShort} ${m.carbs}', style: AppTheme.caption.copyWith(fontSize: 13, color: AppColors.text3)),
            ]),
          ),
        ),
      if (plan.tips.isNotEmpty) _Tips(tips: plan.tips, title: s.aiTips),
    ]);
  }
}
