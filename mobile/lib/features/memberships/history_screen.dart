import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/membership_controller.dart';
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
import '../../models/models.dart';
import '../common/ui_helpers.dart';
import '../home/rating_sheet.dart';

/// История посещений и оплат (ТЗ 4.4).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    context.read<MembershipController>().loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<MembershipController>();
    final lang = context.watch<SessionController>().lang;
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.historyTitle)),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 12), child: SegmentSwitch<int>(options: [(0, s.tabVisits), (1, s.tabPayments)], value: _tab, onChanged: (v) => setState(() => _tab = v))),
        Expanded(
          child: c.loading && c.attendances.isEmpty && c.payments.isEmpty
              ? const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Column(children: [Skeleton(height: 70), SizedBox(height: 10), Skeleton(height: 70)]))
              : c.error != null && c.attendances.isEmpty
                  ? ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.loadHistory)
                  : _tab == 0 ? _visits(c, lang, s) : _payments(c, lang, s),
        ),
      ]),
    );
  }

  Widget _visits(MembershipController c, String lang, S s) {
    if (c.attendances.isEmpty) return EmptyState(icon: Icons.fitness_center_rounded, text: s.noVisits);
    return ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40), children: [
      Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(s.visitsTotalN(c.attendancesTotal.toString()), style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700))),
      for (final a in c.attendances)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(width: 8, height: 44, decoration: BoxDecoration(color: AppColors.parse(a.section?.color), borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.section?.name ?? '—', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 2),
                Text('${dayLabel(s, a.date, lang)} · ${_time(a)}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              ])),
              if (a.rating != null)
                Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.star_rounded, color: AppColors.gold, size: 20), const SizedBox(width: 3), Text('${a.rating}', style: const TextStyle(fontWeight: FontWeight.w800))])
              else
                Pressable(
                  onTap: () => _rate(c, a),
                  scale: 0.92,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: AppColors.gold)),
                    child: const Icon(Icons.star_outline_rounded, color: AppColors.gold, size: 20),
                  ),
                ),
            ]),
          ),
        ),
    ]);
  }

  String _when(Payment p, String lang) {
    final t = p.paidAt ?? p.createdAt;
    return t == null ? '' : Fmt.dayMonthShort(toAlmaty(t), lang);
  }

  String _time(Attendance a) {
    final t = toAlmaty(a.checkedAt);
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  void _rate(MembershipController c, Attendance a) {
    showAppSheet(context, builder: (_) => RatingForm(title: a.section?.name ?? '', onSubmit: (stars, comment) => c.rate(a, stars, comment)));
  }

  Widget _payments(MembershipController c, String lang, S s) {
    if (c.payments.isEmpty) return EmptyState(icon: Icons.receipt_long_rounded, text: s.noPayments);
    return ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40), children: [
      for (final p in c.payments)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.success.withValues(alpha: 0.14)), child: const Icon(Icons.receipt_long_rounded, color: AppColors.success)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.planName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('${_when(p, lang)} · ${methodLabel(s, p.method)}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              ])),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(formatMoney(p.amount), style: AppTheme.head(15)),
                const SizedBox(height: 3),
                Text(p.status == 'paid' ? s.paymentPaid : p.status == 'pending' ? s.paymentPending : s.paymentFailed, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.status == 'paid' ? AppColors.success : AppColors.warning)),
              ]),
            ]),
          ),
        ),
    ]);
  }
}
