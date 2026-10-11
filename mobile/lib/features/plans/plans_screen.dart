import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../controllers/membership_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/app_text.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/sport.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../common/state_views.dart';

/// Каталог тарифов (ТЗ 4.4): featured-карточка с фото секции на каждый тариф.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  @override
  void initState() {
    super.initState();
    final c = context.read<MembershipController>();
    if (c.plans.isEmpty) c.reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<MembershipController>();
    final session = context.watch<SessionController>();
    final s = S.of(context);
    final plans = c.visiblePlans;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          AppHeader(tx(context, 'plansTitle', s.plansTitle)),
          Expanded(
            child: c.loading && c.plans.isEmpty
                ? const _PlansSkeleton()
                : RefreshIndicator(
                    color: AppColors.lime,
                    backgroundColor: AppColors.surface2,
                    onRefresh: () => refreshKeepingData(context, () => c.reload(silent: true), error: () => c.error, hasData: () => c.plans.isNotEmpty),
                    child: c.error != null && c.plans.isEmpty
                    ? ScrollableFill(child: ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload))
                    : c.plans.isEmpty
                    ? ScrollableFill(child: EmptyState(icon: Iconsax.ticket_copy, text: s.s14NoPlans, sub: s.s14NoPlansSub))
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 40),
                        children: [
                          if (session.discountPercent > 0)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 12),
                              child: AppCard(
                                padding: const EdgeInsets.all(14),
                                child: Row(children: [
                                  const Icon(Iconsax.discount_shape_copy, color: AppColors.warm),
                                  const SizedBox(width: 12),
                                  Expanded(child: Text(s.discountApplied(session.discountPercent.toString()), style: AppTheme.title(15, color: AppColors.warm, w: FontWeight.w500))),
                                ]),
                              ),
                            ),
                          // Фильтр по секции (тип тарифа); 0 = «Все»
                          if (c.sections.isNotEmpty)
                            FilterChips<int>(
                              items: [(0, s.all), for (final sec in c.sections) (sec.id, sec.nameFor(session.lang))],
                              selected: c.sectionFilter ?? 0,
                              onChanged: (v) => c.setSectionFilter(v == 0 ? null : v),
                            ),
                          const SizedBox(height: 16),
                          // s18: подарочный абонемент — активировать код с открытки
                          Padding(
                            padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 16),
                            child: ListRow(
                              icon: Iconsax.gift_copy,
                              title: s.s18RedeemGift,
                              subtitle: s.s18MyGifts,
                              height: 72,
                              trailing: const Icon(Iconsax.arrow_right_3_copy, size: 20, color: AppColors.text2),
                              onTap: () => context.push('/gifts?redeem=1'),
                            ),
                          ),
                          if (plans.isEmpty) SizedBox(height: 260, child: EmptyState(icon: Iconsax.ticket_copy, text: s.s14NoPlansSection)),
                          for (final p in plans)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 16),
                              child: PlanCard(plan: p, c: c, onBuy: () => context.push('/checkout/${p.id}'), onGift: () => context.push('/gift/buy/${p.id}')),
                            ),
                        ],
                      ),
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Скелетон в форме featured-карточки тарифа: фото r18, заголовок, цена Display и CTA.
class _PlansSkeleton extends StatelessWidget {
  const _PlansSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget card() => Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(22)),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Skeleton(height: 200, radius: 18),
            Padding(
              padding: EdgeInsets.fromLTRB(10, 14, 10, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FractionallySizedBox(widthFactor: 0.6, child: Skeleton(height: 20, radius: 6)),
                SizedBox(height: 12),
                FractionallySizedBox(widthFactor: 0.4, child: Skeleton(height: 36, radius: 8)),
                SizedBox(height: 14),
                Skeleton(height: AppSizes.cta, radius: AppSizes.rField),
              ]),
            ),
          ]),
        );
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 0),
      child: Column(children: [
        const Row(children: [Skeleton(height: 38, width: 70, radius: 10), SizedBox(width: 8), Skeleton(height: 38, width: 90, radius: 10), SizedBox(width: 8), Skeleton(height: 38, width: 80, radius: 10)]),
        const SizedBox(height: 16),
        card(),
        const SizedBox(height: 16),
        card(),
      ]),
    );
  }
}

class PlanCard extends StatelessWidget {
  final Plan plan;
  final MembershipController c;
  final VoidCallback onBuy;
  final VoidCallback? onGift;
  const PlanCard({super.key, required this.plan, required this.c, required this.onBuy, this.onGift});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final secs = plan.sectionIds.map(c.sectionById).whereType<Section>().toList();
    final first = secs.firstOrNull;
    final combo = plan.sectionIds.length > 1;
    final hit = plan.unlimited;
    return FeaturedCard(
      // фото — по первой секции тарифа (у комбо-тарифов тоже первая)
      photo: first == null ? 'sec_mma' : sectionPhotoName(first.name, isKids: first.isKids),
      photoUrl: first?.photoUrl,
      photoIcon: iconByName(first?.icon),
      photoHeight: 200,
      // акция из админки важнее «срока» в левом ярлыке
      tagLeft: plan.onPromo && plan.promoFor(lang).isNotEmpty ? plan.promoFor(lang) : s.daysN(plan.durationDays),
      tagRight: hit ? s.unlimitedBadge : (combo ? s.comboBadge : (plan.audience == 'kids' ? s.planForKids : (plan.audience == 'adults' ? s.planForAdults : null))),
      metrics: [
        (Iconsax.weight_1_copy, plan.unlimited ? s.unlimited : s.visitsN(plan.visits!)),
        (Iconsax.calendar_1_copy, s.daysN(plan.durationDays)),
      ],
      title: plan.nameFor(lang),
      subtitle: plan.descriptionFor(lang).isNotEmpty ? plan.descriptionFor(lang) : (secs.isEmpty ? null : secs.map((e) => e.nameFor(lang)).join(' · ')),
      action: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // цена — главное число карточки
        Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 10, children: [
          Text(formatMoney(plan.price), style: AppTheme.display(40)),
          if (plan.onPromo)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(formatMoney(plan.oldPrice!), style: AppTheme.title(18, color: AppColors.text3, w: FontWeight.w400).copyWith(decoration: TextDecoration.lineThrough, decorationColor: AppColors.text3)),
            ),
        ]),
        const SizedBox(height: 14),
        PrimaryButton(label: s.buyNow, onTap: onBuy),
        if (onGift != null) ...[
          const SizedBox(height: 8),
          SecondaryButton(label: s.s18GiftThis, icon: Iconsax.gift_copy, height: 44, radius: 10, onTap: onGift),
        ],
      ]),
    );
  }
}
