import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/ring.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import 'ui_helpers.dart';

/// Цифровая карта абонемента с кольцом (ТЗ 4.2).
class MembershipCardView extends StatelessWidget {
  final Membership membership;
  final String lang;
  final VoidCallback? onQr;
  final VoidCallback? onRenew;
  final VoidCallback? onTap;
  final double ringSize;

  const MembershipCardView({super.key, required this.membership, required this.lang, this.onQr, this.onRenew, this.onTap, this.ringSize = 128});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final m = membership;
    final ends = m.endsOn == null ? null : Fmt.dayMonthShort(parseDate(m.endsOn!), lang);
    final needRenew = m.status != 'active' && m.status != 'frozen' || (!m.unlimited && (m.visitsLeft ?? 0) <= 2);
    final color = statusColor(m);

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(20),
      gradient: const LinearGradient(colors: [Color(0xFF2A1013), AppColors.card], begin: Alignment.topLeft, end: Alignment.bottomRight),
      borderColor: AppColors.primary.withValues(alpha: 0.25),
      radius: 26,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MembershipRing(
                used: m.visitsUsed,
                total: m.visitsTotal,
                size: ringSize,
                stroke: 11,
                color: m.status == 'frozen' ? AppColors.frozen : AppColors.primary,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (m.unlimited)
                      Text('∞', style: AppTheme.head(46))
                    else
                      TweenAnimationBuilder<int>(
                        tween: IntTween(begin: 0, end: m.visitsUsed),
                        duration: const Duration(milliseconds: 1000),
                        builder: (_, v, _) => Text('$v', style: AppTheme.head(40)),
                      ),
                    Text(m.unlimited ? s.unlimited : s.visitsOfTotal(m.visitsTotal.toString()), style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600, fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.membershipCard.toUpperCase(), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(m.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.head(17)),
                    const SizedBox(height: 10),
                    StatusPill(statusLabel(s, m), color: color),
                    const SizedBox(height: 10),
                    if (m.status == 'frozen' && m.frozenUntil != null)
                      Text(s.frozenUntilDate(Fmt.dayMonthShort(parseDate(m.frozenUntil!), lang)), style: const TextStyle(color: AppColors.frozen, fontWeight: FontWeight.w600))
                    else if (ends != null)
                      Text(
                        '${s.validUntil(ends)}${m.daysLeft != null && m.isActive ? ' · ${s.daysLeftN(m.daysLeft!)}' : ''}',
                        style: const TextStyle(color: AppColors.textSecondary, height: 1.35),
                      )
                    else
                      Text(s.afterFirstVisit, style: const TextStyle(color: AppColors.textSecondary)),
                    if (!m.unlimited && m.isActive) ...[
                      const SizedBox(height: 4),
                      Text(s.visitsLeftN(m.visitsLeft ?? 0), style: TextStyle(color: (m.visitsLeft ?? 0) <= 2 ? AppColors.warning : AppColors.textSecondary, fontWeight: FontWeight.w600)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (onQr != null || onRenew != null) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                if (onQr != null)
                  Expanded(
                    child: Pressable(
                      onTap: onQr,
                      scale: 0.96,
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
                          borderRadius: BorderRadius.circular(26),
                          boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.4), blurRadius: 18, offset: const Offset(0, 6))],
                        ),
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.qr_code_2_rounded, size: 24),
                          const SizedBox(width: 8),
                          Text(s.myQr, style: AppTheme.head(15, w: FontWeight.w700)),
                        ]),
                      ),
                    ),
                  ),
                if (onQr != null && onRenew != null && needRenew) const SizedBox(width: 10),
                if (onRenew != null && needRenew)
                  Expanded(
                    child: Pressable(
                      onTap: onRenew,
                      scale: 0.96,
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), border: Border.all(color: AppColors.gold, width: 1.5)),
                        alignment: Alignment.center,
                        child: Text(s.renew, style: AppTheme.head(15, color: AppColors.gold, w: FontWeight.w700)),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Пустая карточка, когда абонемента ещё нет.
class NoMembershipCard extends StatelessWidget {
  final VoidCallback onBuy;
  const NoMembershipCard({super.key, required this.onBuy});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AppCard(
      padding: const EdgeInsets.all(24),
      radius: 26,
      gradient: const LinearGradient(colors: [Color(0xFF2A1013), AppColors.card], begin: Alignment.topLeft, end: Alignment.bottomRight),
      child: Column(children: [
        const MembershipRing(used: 0, total: 12, size: 110, stroke: 10, child: Icon(Icons.confirmation_number_rounded, size: 36, color: AppColors.textSecondary)),
        const SizedBox(height: 16),
        Text(s.noMembership, style: AppTheme.head(20)),
        const SizedBox(height: 6),
        Text(s.noMembershipSub, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 18),
        PrimaryButton(label: s.buyMembership, onTap: onBuy, icon: Icons.shopping_bag_rounded),
      ]),
    );
  }
}

/// Отступы страницы по умолчанию.
const kPagePadding = EdgeInsets.symmetric(horizontal: AppSizes.pad);
