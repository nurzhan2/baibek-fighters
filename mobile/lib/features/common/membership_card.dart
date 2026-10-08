import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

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

/// Цифровая карта абонемента с кольцом (ТЗ 4.2). По стайлгайду v2 — плотная плитка surface2 без градиента:
/// кольцо лайм (заморожен — голубой), статус — пилюля.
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
      padding: const EdgeInsets.all(18),
      radius: AppSizes.rPhoto,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MembershipRing(
                used: m.visitsUsed,
                total: m.visitsTotal,
                size: ringSize,
                stroke: 10,
                color: m.status == 'frozen' ? AppColors.frozen : AppColors.lime,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (m.unlimited)
                      Text('∞', style: AppTheme.display(44))
                    else
                      TweenAnimationBuilder<int>(
                        tween: IntTween(begin: 0, end: m.visitsUsed),
                        duration: const Duration(milliseconds: 1000),
                        builder: (_, v, _) => Text('$v', style: AppTheme.display(38)),
                      ),
                    Text(m.unlimited ? s.unlimited : s.visitsOfTotal(m.visitsTotal.toString()), style: AppTheme.caption.copyWith(fontSize: 13)),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.membershipCard, style: AppTheme.caption.copyWith(fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(m.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(18)),
                    const SizedBox(height: 10),
                    StatusPill(statusLabel(s, m), color: color),
                    const SizedBox(height: 10),
                    if (m.status == 'frozen' && m.frozenUntil != null)
                      Text(s.frozenUntilDate(Fmt.dayMonthShort(parseDate(m.frozenUntil!), lang)), style: AppTheme.title(14, color: AppColors.frozen))
                    else if (ends != null)
                      Text(
                        '${s.validUntil(ends)}${m.daysLeft != null && m.isActive ? ' · ${s.daysLeftN(m.daysLeft!)}' : ''}',
                        style: AppTheme.caption.copyWith(fontSize: 14, height: 1.35),
                      )
                    else
                      Text(s.afterFirstVisit, style: AppTheme.caption.copyWith(fontSize: 14)),
                    if (!m.unlimited && m.isActive) ...[
                      const SizedBox(height: 4),
                      Text(s.visitsLeftN(m.visitsLeft ?? 0), style: AppTheme.title(14, color: (m.visitsLeft ?? 0) <= 2 ? AppColors.warm : AppColors.text2)),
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
                if (onQr != null) Expanded(child: PrimaryButton(label: s.myQr, icon: Iconsax.scan_barcode_copy, onTap: onQr)),
                if (onQr != null && onRenew != null && needRenew) const SizedBox(width: 10),
                if (onRenew != null && needRenew) Expanded(child: PrimaryButton(label: s.renew, outlined: true, onTap: onRenew)),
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
      radius: AppSizes.rPhoto,
      child: Column(children: [
        MembershipRing(used: 0, total: 12, size: 110, stroke: 10, child: const Icon(Iconsax.ticket_copy, size: 36, color: AppColors.text3)),
        const SizedBox(height: 16),
        Text(s.noMembership, style: AppTheme.title(20)),
        const SizedBox(height: 6),
        Text(s.noMembershipSub, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 14)),
        const SizedBox(height: 18),
        PrimaryButton(label: s.buyMembership, onTap: onBuy, icon: Iconsax.shopping_bag_copy),
      ]),
    );
  }
}

/// Отступы страницы по умолчанию.
const kPagePadding = EdgeInsets.symmetric(horizontal: AppSizes.pad);
