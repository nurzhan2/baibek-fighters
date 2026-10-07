import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../controllers/membership_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

/// Каталог тарифов (ТЗ 4.4).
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
      appBar: AppBar(title: Text(s.plansTitle)),
      body: c.loading && c.plans.isEmpty
          ? const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Column(children: [Skeleton(height: 190), SizedBox(height: 12), Skeleton(height: 190)]))
          : c.error != null && c.plans.isEmpty
              ? ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload)
              : ListView(
                  padding: const EdgeInsets.only(bottom: 40),
                  children: [
                    if (session.discountPercent > 0)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 12),
                        child: AppCard(
                          color: AppColors.gold.withValues(alpha: 0.12),
                          borderColor: AppColors.gold.withValues(alpha: 0.5),
                          padding: const EdgeInsets.all(14),
                          child: Row(children: [
                            const Icon(Icons.local_offer_rounded, color: AppColors.gold),
                            const SizedBox(width: 12),
                            Expanded(child: Text(s.discountApplied(session.discountPercent.toString()), style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800))),
                          ]),
                        ),
                      ),
                    SizedBox(
                      height: 40,
                      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad), children: [
                        _chip(s.all, c.sectionFilter == null, () => c.setSectionFilter(null), AppColors.primary),
                        for (final sec in c.sections) ...[const SizedBox(width: 8), _chip(sec.name, c.sectionFilter == sec.id, () => c.setSectionFilter(sec.id), AppColors.parse(sec.color))],
                      ]),
                    ),
                    const SizedBox(height: 12),
                    for (final p in plans) Padding(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 6, AppSizes.pad, 6), child: PlanCard(plan: p, c: c, onBuy: () => context.push('/checkout/${p.id}'))),
                  ],
                ),
    );
  }

  Widget _chip(String label, bool sel, VoidCallback onTap, Color color) => Pressable(
        onTap: onTap,
        scale: 0.94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(color: sel ? color : AppColors.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: sel ? color : AppColors.border)),
          child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: sel ? Colors.white : AppColors.textSecondary)),
        ),
      );
}

class PlanCard extends StatelessWidget {
  final Plan plan;
  final MembershipController c;
  final VoidCallback onBuy;
  const PlanCard({super.key, required this.plan, required this.c, required this.onBuy});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final secs = plan.sectionIds.map(c.sectionById).whereType<Section>().toList();
    final combo = plan.sectionIds.length > 1;
    final hot = plan.unlimited;
    return AppCard(
      padding: const EdgeInsets.all(20),
      radius: 24,
      borderColor: hot ? AppColors.gold.withValues(alpha: 0.6) : null,
      gradient: hot ? const LinearGradient(colors: [Color(0xFF2B2306), AppColors.card], begin: Alignment.topLeft, end: Alignment.bottomRight) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(plan.name, style: AppTheme.head(18))),
          if (combo) StatusPill(s.comboBadge, color: AppColors.primary),
          if (hot) ...[const SizedBox(width: 6), StatusPill(s.unlimitedBadge, color: AppColors.gold, icon: Icons.all_inclusive_rounded)],
        ]),
        if (secs.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final sec in secs)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: AppColors.parse(sec.color).withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
                child: Text(sec.name, style: TextStyle(color: AppColors.parse(sec.color), fontSize: 12, fontWeight: FontWeight.w700)),
              ),
          ]),
        ],
        const SizedBox(height: 16),
        Text(formatMoney(plan.price), style: AppTheme.head(32, color: hot ? AppColors.gold : AppColors.text)),
        const SizedBox(height: 12),
        Wrap(spacing: 14, runSpacing: 6, children: [
          _info(Icons.fitness_center_rounded, plan.unlimited ? s.unlimited : s.visitsN(plan.visits!)),
          _info(Icons.calendar_today_rounded, s.daysN(plan.durationDays)),
          if (plan.freezeLimit > 0) _info(Icons.ac_unit_rounded, s.freezeUpTo(plan.freezeLimit.toString(), plan.freezeMaxDays.toString())),
        ]),
        if (plan.description.isNotEmpty) ...[const SizedBox(height: 10), Text(plan.description, style: const TextStyle(color: AppColors.textSecondary, height: 1.4))],
        const SizedBox(height: 18),
        PrimaryButton(label: s.buyNow, onTap: onBuy, color: hot ? const Color(0xFFB88700) : null),
      ]),
    );
  }

  Widget _info(IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      ]);
}
