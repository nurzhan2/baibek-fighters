import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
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
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../common/state_views.dart';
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
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          AppHeader(s.historyTitle),
          Padding(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 12), child: SegmentSwitch<int>(options: [(0, s.tabVisits), (1, s.tabPayments)], value: _tab, onChanged: (v) => setState(() => _tab = v))),
          Expanded(
            child: !c.historyLoaded && (c.loading || c.error == null)
                ? const SkeletonList(count: 6, padding: EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 0))
                : RefreshIndicator(
                    color: AppColors.lime,
                    backgroundColor: AppColors.surface2,
                    onRefresh: () => refreshKeepingData(context, () => c.loadHistory(silent: true), error: () => c.error, hasData: () => c.historyLoaded),
                    child: !c.historyLoaded
                        ? ScrollableFill(child: ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.loadHistory))
                        : _tab == 0
                            ? _visits(c, lang, s)
                            : _payments(c, lang, s),
                  ),
          ),
        ]),
      ),
    );
  }

  Widget _visits(MembershipController c, String lang, S s) {
    if (c.attendances.isEmpty) return ScrollableFill(child: EmptyState(icon: Iconsax.weight_1_copy, text: s.noVisits));
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40), children: [
      Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(s.visitsTotalN(c.attendancesTotal.toString()), style: AppTheme.title(15, color: AppColors.text2))),
      for (final a in c.attendances)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ListRow(
            icon: Iconsax.weight_1_copy,
            title: a.section == null ? '—' : (c.sectionById(a.section!.id)?.nameFor(lang) ?? a.section!.name),
            subtitle: '${dayLabel(s, a.date, lang)} · ${_time(a)}',
            trailing: a.rating != null
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.star_outline_rounded, color: AppColors.warm, size: 20),
                    const SizedBox(width: 4),
                    Text('${a.rating}', style: AppTheme.display(20)),
                  ])
                : Semantics(
                    button: true,
                    label: s.s14RateVisit,
                    excludeSemantics: true,
                    child: Pressable(
                      onTap: () => _rate(c, a),
                      scale: 0.92,
                      // невидимая зона нажатия 48×48 вокруг пилюли 44×36
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(AppSizes.rField)),
                          child: const Icon(Icons.star_outline_rounded, color: AppColors.warm, size: 20),
                        ),
                      ),
                    ),
                  ),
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
    if (c.payments.isEmpty) return ScrollableFill(child: EmptyState(icon: Iconsax.receipt_copy, text: s.noPayments));
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40), children: [
      for (final p in c.payments)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ListRow(
            icon: Iconsax.receipt_copy,
            title: p.planName,
            subtitle: '${_when(p, lang)} · ${methodLabel(s, p.method)}',
            trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(formatMoney(p.amount), style: AppTheme.display(20)),
              const SizedBox(height: 4),
              Text(p.status == 'paid' ? s.paymentPaid : p.status == 'pending' ? s.paymentPending : s.paymentFailed,
                  style: AppTheme.title(12, color: p.status == 'paid' ? AppColors.success : AppColors.warm)),
            ]),
          ),
        ),
    ]);
  }
}
