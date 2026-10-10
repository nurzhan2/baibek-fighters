import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/home_controller.dart';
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
import '../../core/widgets/ring.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../common/ui_helpers.dart';

/// Кольцо абонемента с числом посещений Display внутри; у замороженного — голубое.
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
      color: m.status == 'frozen' ? AppColors.frozen : AppColors.lime,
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

/// Строка «до 31 окт · осталось 12 дн.» / «после первого визита» / «заморожен до …».
String _validity(S s, Membership m, String lang) {
  if (m.status == 'frozen' && m.frozenUntil != null) return s.frozenUntilDate(Fmt.dayMonthShort(parseDate(m.frozenUntil!), lang));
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
                ? const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Skeleton(height: 140, radius: AppSizes.rCard))
                : c.error != null && c.memberships.isEmpty
                    ? ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload)
                    : c.memberships.isEmpty
                    ? EmptyState(icon: Iconsax.ticket_copy, text: s.noMemberships, sub: s.noMembershipSub, action: SizedBox(width: 240, child: PrimaryButton(label: s.buyMembership, onTap: () => context.push('/plans'))))
                    : RefreshIndicator(
                        color: AppColors.lime,
                        backgroundColor: AppColors.surface2,
                        onRefresh: () => c.reload(silent: true),
                        child: ListView(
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

  Future<void> _load() async {
    try {
      final m = await context.read<MembershipController>().details(widget.id);
      if (mounted) setState(() => _m = m);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  bool _revoking = false;

  Future<void> _revoke(Freeze f) async {
    if (_revoking) return;
    _revoking = true;
    try {
      await context.read<MembershipController>().cancelFreeze(f);
      if (!mounted) return;
      showSnack(context, S.of(context).freezeRevoked);
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      _revoking = false;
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
            Expanded(child: _error != null ? ErrorState(message: errorText(s, _error!), retryLabel: s.retry, onRetry: _load) : const Center(child: CircularProgressIndicator(color: AppColors.lime))),
          ]),
        ),
      );
    }
    final pending = m.freezes.where((f) => f.status == 'pending').firstOrNull;
    final needRenew = !m.isActive && m.status != 'frozen' || (!m.unlimited && (m.visitsLeft ?? 0) <= 2);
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
                    _row(s.freezesUsedOf(m.freezesUsed.toString(), m.freezeLimit.toString()), ''),
                  ]),
                ),
                const SizedBox(height: 12),
                if (pending != null)
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Icon(Iconsax.clock_1_copy, color: AppColors.warm),
                        const SizedBox(width: 10),
                        Expanded(child: Text(s.freezePendingNote, style: AppTheme.title(15, w: FontWeight.w500))),
                      ]),
                      const SizedBox(height: 8),
                      Text('${Fmt.dayMonthShort(parseDate(pending.startDate), lang)} – ${Fmt.dayMonthShort(parseDate(pending.endDate), lang)} · ${s.daysN(pending.days)}', style: AppTheme.caption.copyWith(fontSize: 14)),
                      const SizedBox(height: 12),
                      PrimaryButton(label: s.freezeRevoke, outlined: true, height: 46, onTap: () => _revoke(pending)),
                    ]),
                  )
                else if (m.canFreeze)
                  PrimaryButton(label: s.freezeAction, icon: Iconsax.cloud_snow_copy, outlined: true, onTap: () => _openFreeze(m))
                else if (m.isActive)
                  Text(s.freezeNotAvailable, textAlign: TextAlign.center, style: AppTheme.caption),
                if (m.freezes.isNotEmpty) ...[
                  SectionTitle(s.freezeHistory, padding: const EdgeInsets.fromLTRB(0, AppSizes.section, 0, 12)),
                  for (final f in m.freezes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ListRow(
                        height: 72,
                        icon: Iconsax.cloud_snow_copy,
                        title: '${Fmt.dayMonthShort(parseDate(f.startDate), lang)} – ${Fmt.dayMonthShort(parseDate(f.endDate), lang)}',
                        subtitle: s.daysN(f.days),
                        trailing: StatusPill(_freezeStatus(s, f.status), color: _freezeColor(f.status)),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ]),
      ),
    );
  }

  String _freezeStatus(S s, String st) => switch (st) {
        'pending' => s.freezeStatusPending,
        'approved' => s.freezeStatusApproved,
        'rejected' => s.freezeStatusRejected,
        _ => s.freezeStatusEnded,
      };

  Color _freezeColor(String st) => switch (st) {
        'pending' => AppColors.warm,
        'approved' => AppColors.success,
        'rejected' => AppColors.danger,
        _ => AppColors.text2,
      };

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [Expanded(child: Text(a, style: AppTheme.title(15, color: AppColors.text2))), const SizedBox(width: 8), Flexible(child: Text(b, textAlign: TextAlign.end, style: AppTheme.title(15, w: FontWeight.w500)))]),
      );

  Future<void> _openFreeze(Membership m) async {
    final sent = await showAppSheet<bool>(context, builder: (_) => FreezeSheet(membership: m, controller: context.read<MembershipController>()));
    if (sent == true && mounted) {
      context.read<HomeController>().reload(silent: true);
      await _load();
    }
  }
}

class FreezeSheet extends StatefulWidget {
  final Membership membership;
  final MembershipController controller;
  const FreezeSheet({super.key, required this.membership, required this.controller});

  @override
  State<FreezeSheet> createState() => _FreezeSheetState();
}

class _FreezeSheetState extends State<FreezeSheet> {
  int _days = 7;
  DateTime _start = almatyToday();
  final _reason = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await widget.controller.requestFreeze(widget.membership, days: _days, startDate: isoDate(_start), reason: _reason.text.trim());
      if (!mounted) return;
      showSnack(context, S.of(context).freezeSent);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        showError(context, e);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = context.read<SessionController>().lang;
    final max = widget.membership.freezeMaxDays;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.freezeTitle, style: AppTheme.title(22, w: FontWeight.w500)),
        const SizedBox(height: 8),
        Text(s.freezeSub, style: AppTheme.caption.copyWith(fontSize: 14, height: 1.4)),
        const SizedBox(height: 20),
        NumberStepper(label: s.freezeDaysLabel(max.toString()), value: _days, min: 1, max: max, suffix: s.daysN(_days), onChanged: (v) => setState(() => _days = v.toInt())),
        const SizedBox(height: 14),
        DateField(
          label: s.freezeFrom,
          value: _start,
          placeholder: s.pickDate,
          format: (d) => Fmt.full(d, lang),
          first: almatyToday(),
          last: almatyToday().add(const Duration(days: 60)),
          onPicked: (d) => setState(() => _start = d),
        ),
        const SizedBox(height: 14),
        LabeledField(label: s.freezeReason, controller: _reason, maxLines: 2),
        const SizedBox(height: 20),
        PrimaryButton(label: s.freezeSendBtn, loading: _busy, onTap: _send),
      ]),
    );
  }
}
