import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../common/membership_card.dart';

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
      appBar: AppBar(
        title: Text(s.myMemberships),
        actions: [IconButton(onPressed: () => context.push('/history'), icon: const Icon(Icons.history_rounded), tooltip: s.historyTitle)],
      ),
      body: c.loading && c.memberships.isEmpty
          ? const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Skeleton(height: 220, radius: 26))
          : c.memberships.isEmpty
              ? EmptyState(icon: Icons.confirmation_number_rounded, text: s.noMemberships, sub: s.noMembershipSub, action: SizedBox(width: 240, child: PrimaryButton(label: s.buyMembership, onTap: () => context.push('/plans'))))
              : RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => c.reload(silent: true),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 40),
                    children: [
                      for (final m in c.memberships)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: MembershipCardView(membership: m, lang: lang, ringSize: 112, onTap: () => context.push('/memberships/${m.id}')),
                        ),
                      const SizedBox(height: 4),
                      PrimaryButton(label: s.buyMembership, icon: Icons.add_rounded, outlined: true, onTap: () => context.push('/plans')),
                    ],
                  ),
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

  Future<void> _revoke(Freeze f) async {
    try {
      await context.read<MembershipController>().cancelFreeze(f);
      if (!mounted) return;
      showSnack(context, S.of(context).freezeRevoked);
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = context.watch<SessionController>().lang;
    final m = _m;
    if (m == null) {
      return Scaffold(appBar: AppBar(), body: _error != null ? ErrorState(message: errorText(s, _error!), retryLabel: s.retry, onRetry: _load) : const Center(child: CircularProgressIndicator(color: AppColors.primary)));
    }
    final pending = m.freezes.where((f) => f.status == 'pending').firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(m.name, style: AppTheme.head(16))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 40),
        children: [
          MembershipCardView(membership: m, lang: lang, onRenew: () => context.push('/plans')),
          const SizedBox(height: 14),
          AppCard(
            child: Column(children: [
              _row(s.startsOn, m.startsOn == null ? s.afterFirstVisit : Fmt.full(parseDate(m.startsOn!), lang)),
              _row(s.endsOn, m.endsOn == null ? s.afterFirstVisit : Fmt.full(parseDate(m.endsOn!), lang)),
              _row(s.daysN(m.durationDays), ''),
              _row(s.freezesUsedOf(m.freezesUsed.toString(), m.freezeLimit.toString()), ''),
            ]),
          ),
          const SizedBox(height: 14),
          if (pending != null)
            AppCard(
              color: AppColors.warning.withValues(alpha: 0.1),
              borderColor: AppColors.warning.withValues(alpha: 0.5),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [const Icon(Icons.hourglass_top_rounded, color: AppColors.warning), const SizedBox(width: 10), Expanded(child: Text(s.freezePendingNote, style: const TextStyle(fontWeight: FontWeight.w800)))]),
                const SizedBox(height: 8),
                Text('${Fmt.dayMonthShort(parseDate(pending.startDate), lang)} – ${Fmt.dayMonthShort(parseDate(pending.endDate), lang)} · ${s.daysN(pending.days)}', style: const TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 12),
                PrimaryButton(label: s.freezeRevoke, outlined: true, height: 46, onTap: () => _revoke(pending)),
              ]),
            )
          else if (m.canFreeze)
            PrimaryButton(label: s.freezeAction, icon: Icons.ac_unit_rounded, color: AppColors.frozen.withValues(alpha: 0.9), onTap: () => _openFreeze(m))
          else if (m.isActive)
            Text(s.freezeNotAvailable, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
          if (m.freezes.isNotEmpty) ...[
            SectionHeader(s.freezeHistory),
            for (final f in m.freezes)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    const Icon(Icons.ac_unit_rounded, color: AppColors.frozen),
                    const SizedBox(width: 12),
                    Expanded(child: Text('${Fmt.dayMonthShort(parseDate(f.startDate), lang)} – ${Fmt.dayMonthShort(parseDate(f.endDate), lang)}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    StatusPill(_freezeStatus(s, f.status), color: _freezeColor(f.status)),
                  ]),
                ),
              ),
          ],
        ],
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
        'pending' => AppColors.warning,
        'approved' => AppColors.success,
        'rejected' => AppColors.danger,
        _ => AppColors.textSecondary,
      };

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [Expanded(child: Text(a, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600))), Text(b, style: const TextStyle(fontWeight: FontWeight.w700))]),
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
        Text(s.freezeTitle, style: AppTheme.head(22)),
        const SizedBox(height: 8),
        Text(s.freezeSub, style: const TextStyle(color: AppColors.textSecondary, height: 1.4)),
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
