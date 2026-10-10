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
                ? const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Column(children: [Skeleton(height: 300, radius: 24), SizedBox(height: 12), Skeleton(height: 300, radius: 24)]))
                : c.error != null && c.plans.isEmpty
                    ? ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload)
                    : ListView(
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
                              items: [(0, s.all), for (final sec in c.sections) (sec.id, sec.name)],
                              selected: c.sectionFilter ?? 0,
                              onChanged: (v) => c.setSectionFilter(v == 0 ? null : v),
                            ),
                          const SizedBox(height: 16),
                          for (final p in plans)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 16),
                              child: PlanCard(plan: p, c: c, onBuy: () => context.push('/checkout/${p.id}')),
                            ),
                        ],
                      ),
          ),
        ]),
      ),
    );
  }
}

class PlanCard extends StatelessWidget {
  final Plan plan;
  final MembershipController c;
  final VoidCallback onBuy;
  const PlanCard({super.key, required this.plan, required this.c, required this.onBuy});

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
      ]),
    );
  }
}
