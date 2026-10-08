import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ai_models.dart';
import 'ai_widgets.dart';
import 'food_capture_sheet.dart';

/// Дневник питания: кольцо калорий, БЖУ, приёмы пищи (ТЗ 4.10).
class DiaryTab extends StatelessWidget {
  const DiaryTab({super.key});

  Future<void> _snap(BuildContext context) async {
    final res = await showFoodCapture(context);
    if (res == 'manual' && context.mounted) await showManualFood(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<AiController>();
    final s = S.of(context);
    final lang = context.watch<SessionController>().lang;
    final day = c.day;
    if (day == null) {
      if (c.error != null) return ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload);
      return const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Column(children: [Skeleton(height: 220), SizedBox(height: 12), Skeleton(height: 120)]));
    }
    final norm = day.norm;
    final eaten = day.totals.kcal;
    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.card,
      onRefresh: () => c.reload(silent: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 120),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _DateBar(c: c, lang: lang),
          const SizedBox(height: 12),
          if (!norm.ready)
            _IncompleteCard()
          else
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Row(children: [
                  CalorieRing(eaten: eaten, norm: norm.kcal),
                  const SizedBox(width: 18),
                  Expanded(child: _Remaining(eaten: eaten, norm: norm.kcal)),
                ]),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(child: MacroBar(label: s.aiProtein, value: day.totals.protein, target: norm.protein, color: AppColors.primary)),
                  const SizedBox(width: 14),
                  Expanded(child: MacroBar(label: s.aiFat, value: day.totals.fat, target: norm.fat, color: AppColors.gold)),
                  const SizedBox(width: 14),
                  Expanded(child: MacroBar(label: s.aiCarbs, value: day.totals.carbs, target: norm.carbs, color: AppColors.frozen)),
                ]),
                const SizedBox(height: 14),
                AiDisclaimer(text: s.aiNormInfo),
              ]),
            ),
          const SizedBox(height: 14),
          PrimaryButton(label: s.aiSnap, icon: Icons.photo_camera_rounded, onTap: c.limitReached ? null : () => _snap(context)),
          if (c.limitReached) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.aiLimitReached, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.warning, fontSize: 13))),
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              onPressed: () => showManualFood(context),
              icon: const Icon(Icons.edit_rounded, size: 18),
              label: Text(s.aiAddManual),
              style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 6),
          for (final m in kMeals) _MealSection(meal: m, entries: day.meal(m), c: c),
        ],
      ),
    );
  }
}

class _DateBar extends StatelessWidget {
  final AiController c;
  final String lang;
  const _DateBar({required this.c, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final d = parseDate(c.date);
    final label = c.isToday ? s.today : '${Fmt.weekdayShort(d, lang)}, ${Fmt.dayMonthShort(d, lang)}';
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      RoundButton(icon: Icons.chevron_left_rounded, size: 40, onTap: () => c.shiftDay(-1)),
      SizedBox(width: 150, child: Text(label, textAlign: TextAlign.center, style: AppTheme.head(17))),
      Opacity(opacity: c.isToday ? 0.3 : 1, child: RoundButton(icon: Icons.chevron_right_rounded, size: 40, onTap: c.isToday ? null : () => c.shiftDay(1))),
    ]);
  }
}

class _Remaining extends StatelessWidget {
  final int eaten;
  final int norm;
  const _Remaining({required this.eaten, required this.norm});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final left = norm - eaten;
    final over = left < 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(over ? s.aiOver(formatNum(-left)) : s.aiLeft(formatNum(left)), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: over ? AppColors.warning : AppColors.text, height: 1.25)),
      const SizedBox(height: 6),
      Text(s.aiKcalOf(formatNum(eaten), formatNum(norm)), style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
    ]);
  }
}

class _IncompleteCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.read<SessionController>();
    return AppCard(
      borderColor: AppColors.warning.withValues(alpha: 0.5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.person_search_rounded, color: AppColors.warning),
          const SizedBox(width: 10),
          Expanded(child: Text(s.aiProfileIncomplete, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35))),
        ]),
        const SizedBox(height: 14),
        PrimaryButton(label: s.aiFillProfile, height: 46, outlined: true, onTap: () => context.push('/edit-profile/${session.profileId}')),
      ]),
    );
  }
}

class _MealSection extends StatelessWidget {
  final String meal;
  final List<FoodEntry> entries;
  final AiController c;
  const _MealSection({required this.meal, required this.entries, required this.c});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final sum = entries.fold(0, (a, b) => a + b.kcal);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(mealIcon(meal), size: 20, color: AppColors.gold),
          const SizedBox(width: 8),
          Text(mealLabel(s, meal), style: AppTheme.head(16)),
          const Spacer(),
          if (entries.isNotEmpty) Text('${formatNum(sum)} ${s.aiKcalUnit}', style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        if (entries.isEmpty)
          Text(s.aiNoFood, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))
        else
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Dismissible(
                key: ValueKey('food${e.id}'),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 22),
                  decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(AppSizes.radiusSmall + 4)),
                  child: const Icon(Icons.delete_rounded, color: AppColors.danger),
                ),
                onDismissed: (_) => c.deleteFood(e).catchError((Object err) {
                  if (context.mounted) showError(context, err);
                }),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  radius: AppSizes.radiusSmall + 4,
                  onTap: () => showManualFood(context, edit: e),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text(
                          '${e.grams > 0 ? '${e.grams} ${s.gramsShort} · ' : ''}${s.aiProteinShort} ${e.protein.round()} · ${s.aiFatShort} ${e.fat.round()} · ${s.aiCarbsShort} ${e.carbs.round()}',
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                        ),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    if (e.source == 'photo') const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.auto_awesome_rounded, size: 15, color: AppColors.gold)),
                    Text(formatNum(e.kcal), style: AppTheme.head(17)),
                  ]),
                ),
              ),
            ),
      ]),
    );
  }
}
