import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
import '../../core/widgets/pressable.dart';
import '../../core/widgets/ring.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../common/state_views.dart';
import '../common/ui_helpers.dart';

/// Кольцо абонемента с числом посещений Display внутри.
class _RingCount extends StatelessWidget {
  final Membership m;
  final double size;
  final double stroke;
  final double numberSize;
  const _RingCount({required this.m, required this.size, required this.stroke, required this.numberSize});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return MembershipRing(
      used: m.visitsUsed,
      total: m.visitsTotal,
      size: size,
      stroke: stroke,
      color: AppColors.lime,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (m.unlimited)
          Text('∞', style: AppTheme.display(numberSize + 6))
        else
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: 0, end: m.visitsUsed),
            duration: const Duration(milliseconds: 1000),
            builder: (_, v, _) => Text('$v', style: AppTheme.display(numberSize)),
          ),
        Text(m.unlimited ? s.unlimited : s.visitsOfTotal(m.visitsTotal.toString()), style: AppTheme.caption.copyWith(fontSize: size > 110 ? 13 : 11)),
      ]),
    );
  }
}

/// Строка «до 31 окт · осталось 12 дн.» / «после первого визита».
String _validity(S s, Membership m, String lang) {
  if (m.endsOn == null) return s.afterFirstVisit;
  final ends = Fmt.dayMonthShort(parseDate(m.endsOn!), lang);
  return '${s.validUntil(ends)}${m.daysLeft != null && m.isActive ? ' · ${s.daysLeftN(m.daysLeft!)}' : ''}';
}

/// «Мои абонементы» (ТЗ 4.4).
class MembershipsScreen extends StatefulWidget {
  const MembershipsScreen({super.key});

  @override
  State<MembershipsScreen> createState() => _MembershipsScreenState();
}

class _MembershipsScreenState extends State<MembershipsScreen> {
  @override
  void initState() {
    super.initState();
    context.read<MembershipController>().reload(silent: true);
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
          AppHeader(s.myMemberships, trailing: RoundButton(icon: Iconsax.clock_1_copy, tooltip: s.historyTitle, onTap: () => context.push('/history'))),
          Expanded(
            child: c.loading && c.memberships.isEmpty
                ? const _MembershipsSkeleton()
                : RefreshIndicator(
                    color: AppColors.lime,
                    backgroundColor: AppColors.surface2,
                    onRefresh: () => refreshKeepingData(context, () => c.reload(silent: true), error: () => c.error, hasData: () => c.memberships.isNotEmpty),
                    child: c.error != null && c.memberships.isEmpty
                    ? ScrollableFill(child: ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload))
                    : c.memberships.isEmpty
                    ? ScrollableFill(child: EmptyState(icon: Iconsax.ticket_copy, text: s.noMemberships, sub: s.noMembershipSub, action: SizedBox(width: 240, child: PrimaryButton(label: s.buyMembership, onTap: () => context.push('/plans')))))
                    : ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 40),
                          children: [
                            for (final m in c.memberships)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: AppCard(
                                  onTap: () => context.push('/memberships/${m.id}'),
                                  padding: const EdgeInsets.all(16),
                                  child: Row(children: [
                                    _RingCount(m: m, size: 96, stroke: 9, numberSize: 30),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text(m.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(18)),
                                        const SizedBox(height: 8),
                                        StatusPill(statusLabel(s, m), color: statusColor(m)),
                                        const SizedBox(height: 8),
                                        Text(_validity(s, m, lang), style: AppTheme.caption.copyWith(fontSize: 13)),
                                      ]),
                                    ),
                                    const Icon(Iconsax.arrow_right_3_copy, size: 20, color: AppColors.text3),
                                  ]),
                                ),
                              ),
                            const SizedBox(height: 4),
                            PrimaryButton(label: s.buyMembership, icon: Iconsax.add_copy, outlined: true, onTap: () => context.push('/plans')),
                          ],
                        ),
                      ),
          ),
        ]),
      ),
    );
  }
}

class MembershipDetailScreen extends StatefulWidget {
  final int id;
  const MembershipDetailScreen({super.key, required this.id});

  @override
  State<MembershipDetailScreen> createState() => _MembershipDetailScreenState();
}

class _MembershipDetailScreenState extends State<MembershipDetailScreen> {
  Membership? _m;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  Future<void> _load() async {
    try {
      final m = await context.read<MembershipController>().details(widget.id);
      if (mounted) setState(() => _m = m);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = context.watch<SessionController>().lang;
    final m = _m;
    if (m == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(children: [
            const AppHeader(''),
            Expanded(
              child: _error != null
                  ? ErrorState(message: errorText(s, _error!), retryLabel: s.retry, onRetry: _retry)
                  // скелетон в форме карточки: большое кольцо, статус, срок; ниже — строки дат
                  : const Padding(
                      padding: EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 0),
                      child: Column(children: [
                        _DetailSkeleton(),
                        SizedBox(height: 12),
                        Skeleton(height: 130),
                      ]),
                    ),
            ),
          ]),
        ),
      );
    }
    final needRenew = !m.isActive || (!m.unlimited && (m.visitsLeft ?? 0) <= 2);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          AppHeader(m.name),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 40),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    _RingCount(m: m, size: 168, stroke: 13, numberSize: 56),
                    const SizedBox(height: 16),
                    StatusPill(statusLabel(s, m), color: statusColor(m)),
                    const SizedBox(height: 10),
                    Text(_validity(s, m, lang), textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 14)),
                    if (!m.unlimited && m.isActive) ...[
                      const SizedBox(height: 4),
                      Text(s.visitsLeftN(m.visitsLeft ?? 0), style: AppTheme.title(14, color: (m.visitsLeft ?? 0) <= 2 ? AppColors.warm : AppColors.text2)),
                    ],
                    if (needRenew) ...[
                      const SizedBox(height: 16),
                      PrimaryButton(label: s.renew, onTap: () => context.push('/plans')),
                    ],
                  ]),
                ),
                const SizedBox(height: 12),
                AppCard(
                  child: Column(children: [
                    _row(s.startsOn, m.startsOn == null ? s.afterFirstVisit : Fmt.full(parseDate(m.startsOn!), lang)),
                    _row(s.endsOn, m.endsOn == null ? s.afterFirstVisit : Fmt.full(parseDate(m.endsOn!), lang)),
                    _row(s.daysN(m.durationDays), ''),
                  ]),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [Expanded(child: Text(a, style: AppTheme.title(15, color: AppColors.text2))), const SizedBox(width: 8), Flexible(child: Text(b, textAlign: TextAlign.end, style: AppTheme.title(15, w: FontWeight.w500)))]),
      );
}

/// Скелетон списка абонементов: карточка с кольцом 96 слева и строками справа.
class _MembershipsSkeleton extends StatelessWidget {
  const _MembershipsSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget card() => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),
          child: const Row(children: [
            Skeleton(height: 96, width: 96, radius: 48),
            SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FractionallySizedBox(widthFactor: 0.7, child: Skeleton(height: 16, radius: 6)),
                SizedBox(height: 12),
                Skeleton(height: 24, width: 80, radius: 8),
                SizedBox(height: 12),
                FractionallySizedBox(widthFactor: 0.5, child: Skeleton(height: 10, radius: 5)),
              ]),
            ),
          ]),
        );
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 0),
      child: Column(children: [card(), const SizedBox(height: 12), card()]),
    );
  }
}

class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),
      child: const Column(children: [
        Skeleton(height: 168, width: 168, radius: 84),
        SizedBox(height: 16),
        Skeleton(height: 24, width: 90, radius: 8),
        SizedBox(height: 10),
        Skeleton(height: 12, width: 180, radius: 6),
      ]),
    );
  }
}
