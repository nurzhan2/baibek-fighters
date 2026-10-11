import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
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
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ai_models.dart';
import '../common/state_views.dart';
import 'ai_widgets.dart';
import 'food_capture_sheet.dart';

/// Дневник питания: плитки «ккал сегодня» / «белки», приёмы пищи строками (ТЗ 4.10).
class DiaryTab extends StatelessWidget {
  const DiaryTab({super.key});

  Future<void> _snap(BuildContext context) async {
    final c = context.read<AiController>();
    // без подписки и без пробных — сразу пейволл; пока пробные есть, фото работает как обычно
    if (!c.canSnap) {
      openPaywall(context);
      return;
    }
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
      return const _DiarySkeleton();
    }
    final norm = day.norm;
    final eaten = day.totals.kcal;
    return RefreshIndicator(
      color: AppColors.lime,
      backgroundColor: AppColors.surface2,
      onRefresh: () => refreshKeepingData(context, () => c.reload(silent: true), error: () => c.error),
      child: ListView(
        // таб-бар-остров плавает над контентом
        padding: EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, tabBarInset(context)),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _DateBar(c: c, lang: lang),
          const SizedBox(height: 16),
          if (!norm.ready)
            const _IncompleteCard()
          else ...[
            Row(children: [
              Expanded(
                child: StatTile(
                  color: AppColors.warm,
                  icon: Iconsax.flash_1_copy,
                  label: '${s.aiKcalUnit} ${s.today.toLowerCase()}',
                  value: formatNum(eaten),
                  sub: norm.kcal - eaten < 0 ? s.aiOver(formatNum(eaten - norm.kcal)) : s.aiLeft(formatNum(norm.kcal - eaten)),
                  height: 160,
                ),
              ),
              const SizedBox(width: AppSizes.gap),
              Expanded(
                child: StatTile(
                  color: AppColors.hot,
                  icon: Iconsax.weight_1_copy,
                  label: s.aiProtein,
                  value: '${day.totals.protein.round()}',
                  sub: norm.protein > 0 ? '/ ${norm.protein} ${s.gramsShort}' : s.gramsShort,
                  height: 160,
                ),
              ),
            ]),
            const SizedBox(height: AppSizes.gap),
            Row(children: [
              Expanded(child: MacroMini(label: s.aiFat, value: day.totals.fat, target: norm.fat, unit: s.gramsShort)),
              const SizedBox(width: AppSizes.gap),
              Expanded(child: MacroMini(label: s.aiCarbs, value: day.totals.carbs, target: norm.carbs, unit: s.gramsShort)),
            ]),
            const SizedBox(height: 10),
            AiDisclaimer(text: s.aiNormInfo),
          ],
          const SizedBox(height: 20),
          PrimaryButton(label: s.aiSnap, icon: c.canSnap ? Iconsax.camera_copy : Iconsax.lock_copy, onTap: c.limitReached ? null : () => _snap(context)),
          if (c.limitReached)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(s.aiLimitReached, textAlign: TextAlign.center, style: AppTheme.title(13, color: AppColors.warm, w: FontWeight.w400)),
            ),
          if (!c.hasAccess)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: c.freePhotosLeft > 0
                  ? Center(child: _FreeChip(text: s.aiFreeChip('${c.freePhotosLeft}')))
                  : Text(s.aiSnapLockedHint, textAlign: TextAlign.center, style: AppTheme.title(13, color: AppColors.warm, w: FontWeight.w400)),
            ),
          const SizedBox(height: 10),
          SecondaryButton(label: s.aiAddManual, icon: Iconsax.edit_2_copy, height: 48, onTap: () => showManualFood(context)),
          for (final m in kMeals) _MealSection(meal: m, entries: day.meal(m), c: c),
        ],
      ),
    );
  }
}

/// Скелетон в форме реального экрана: навигация по дням, две плитки, CTA, строки.
class _DiarySkeleton extends StatelessWidget {
  const _DiarySkeleton();

  @override
  Widget build(BuildContext context) {
    // скелетон выше экрана на низких телефонах/крупном шрифте — не прокручивается, но и не переполняется
    return const SingleChildScrollView(
      physics: NeverScrollableScrollPhysics(),
      padding: EdgeInsets.all(AppSizes.pad),
      child: Column(children: [
        Skeleton(height: 40, radius: 20),
        SizedBox(height: 16),
        Row(children: [
          Expanded(child: Skeleton(height: 160, radius: AppSizes.rTile)),
          SizedBox(width: AppSizes.gap),
          Expanded(child: Skeleton(height: 160, radius: AppSizes.rTile)),
        ]),
        SizedBox(height: 20),
        Skeleton(height: AppSizes.cta, radius: AppSizes.rField),
        SizedBox(height: 20),
        Skeleton(height: 84),
        SizedBox(height: 10),
        Skeleton(height: 84),
      ]),
    );
  }
}

/// Навигация по дням: шевроны-RoundButton по бокам, дата по центру.
class _DateBar extends StatelessWidget {
  final AiController c;
  final String lang;
  const _DateBar({required this.c, required this.lang});

  /// Смена дня: при сбое сети контроллер остаётся на прежнем дне — сообщаем, а не молчим.
  Future<void> _shift(BuildContext context, int delta) async {
    final cur = parseDate(c.date);
    final next = DateTime(cur.year, cur.month, cur.day + delta);
    if (next.isAfter(almatyToday())) return;
    try {
      await c.loadDay(isoDate(next));
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final d = parseDate(c.date);
    final label = c.isToday ? s.today : '${Fmt.weekdayShort(d, lang)}, ${Fmt.dayMonthShort(d, lang)}';
    return Row(children: [
      IconTapTarget(icon: Iconsax.arrow_left_2_copy, label: s.s14PrevDay, size: 40, onTap: () => _shift(context, -1)),
      Expanded(child: Text(label, textAlign: TextAlign.center, style: AppTheme.title(18, w: FontWeight.w500))),
      Opacity(opacity: c.isToday ? 0.3 : 1, child: IconTapTarget(icon: Iconsax.arrow_right_3_copy, label: s.s14NextDay, size: 40, onTap: c.isToday ? null : () => _shift(context, 1))),
    ]);
  }
}

class _IncompleteCard extends StatelessWidget {
  const _IncompleteCard();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.read<SessionController>();
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const IconBadge(Iconsax.user_search_copy, size: 48),
          const SizedBox(width: 14),
          Expanded(child: Text(s.aiProfileIncomplete, style: AppTheme.title(15, w: FontWeight.w400).copyWith(height: 1.35))),
        ]),
        const SizedBox(height: 16),
        SecondaryButton(label: s.aiFillProfile, height: 48, onTap: () => context.push('/edit-profile/${session.profileId}')),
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
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(top: AppSizes.section, bottom: 12),
        child: Row(children: [
          Expanded(child: Text(mealLabel(s, meal), style: AppTheme.title(18, w: FontWeight.w500))),
          if (entries.isNotEmpty) Text('${formatNum(sum)} ${s.aiKcalUnit}', style: AppTheme.title(14, color: AppColors.text2, w: FontWeight.w400)),
        ]),
      ),
      if (entries.isEmpty)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),
          child: Row(children: [
            Icon(mealIcon(meal), size: 20, color: AppColors.text3),
            const SizedBox(width: 12),
            Expanded(child: Text(s.aiNoFood, style: AppTheme.caption.copyWith(fontSize: 14))),
          ]),
        )
      else
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Dismissible(
              key: ValueKey('food${e.id}'),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 22),
                decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(AppSizes.rCard)),
                child: const Icon(Iconsax.trash_copy, color: AppColors.danger),
              ),
              onDismissed: (_) => c.deleteFood(e).catchError((Object err) {
                if (context.mounted) showError(context, err);
              }),
              child: ListRow(
                icon: mealIcon(meal),
                title: e.name,
                subtitle: '${e.grams > 0 ? '${e.grams} ${s.gramsShort} · ' : ''}${s.aiProteinShort} ${e.protein.round()} · ${s.aiFatShort} ${e.fat.round()} · ${s.aiCarbsShort} ${e.carbs.round()}',
                pill: '${formatNum(e.kcal)} ${s.aiKcalUnit}',
                onTap: () => showManualFood(context, edit: e),
                // значок ИИ в углу круга: запись распознана по фото
                badge: e.source == 'photo'
                    ? Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.warmGrad),
                        child: const Icon(Iconsax.magicpen_copy, size: 12, color: Colors.white),
                      )
                    : null,
              ),
            ),
          ),
    ]);
  }
}

/// Счётчик пробных анализов фото без подписки.
class _FreeChip extends StatelessWidget {
  final String text;
  const _FreeChip({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(8)),
        child: Text(text, textAlign: TextAlign.center, style: AppTheme.title(13, color: AppColors.lime, w: FontWeight.w400)),
      );
}
