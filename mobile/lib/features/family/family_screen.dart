import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/club_controller.dart';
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
import '../../models/client_features.dart';
import '../common/state_views.dart';
import '../common/ui_helpers.dart';

/// Семейный аккаунт (s18): родитель видит всех в одном месте — абонемент, посещения, ближайшее занятие каждого —
/// и одним нажатием открывает QR, покупку, расписание или историю нужного ребёнка (с телефона родителя).
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  @override
  void initState() {
    super.initState();
    final c = context.read<FamilyController>();
    c.reload(silent: c.loaded);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = context.watch<FamilyController>();
    final session = context.watch<SessionController>();
    Widget body;
    if (!c.loaded && c.loading) {
      body = const SkeletonList();
    } else if (!c.loaded && c.error != null) {
      body = ScrollableFill(child: ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload));
    } else {
      final kids = c.members.where((m) => m.profile.isChild).toList();
      final me = c.members.where((m) => !m.profile.isChild).toList();
      body = ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40), children: [
        for (final m in [...kids, ...me]) ...[
          FamilyMemberCard(member: m, lang: session.lang),
          const SizedBox(height: 12),
        ],
        if (kids.isEmpty) ...[
          const SizedBox(height: 8),
          Text(s.s18FamilyNoKids, style: AppTheme.caption.copyWith(fontSize: 15)),
        ],
        const SizedBox(height: 8),
        SecondaryButton(label: s.childrenTitle, icon: Iconsax.profile_add_copy, onTap: () => context.push('/children')),
      ]);
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          AppHeader(s.s18FamilyTitle),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.lime,
              backgroundColor: AppColors.surface2,
              onRefresh: () => refreshKeepingData(context, () => c.reload(silent: true), error: () => c.error, hasData: () => c.loaded),
              child: body,
            ),
          ),
        ]),
      ),
    );
  }
}

class FamilyMemberCard extends StatelessWidget {
  final FamilyMember member;
  final String lang;
  const FamilyMemberCard({super.key, required this.member, required this.lang});

  /// Действие для конкретного профиля: делаем его выбранным (все экраны — по выбранному профилю) и открываем экран.
  void _open(BuildContext context, String path) {
    context.read<SessionController>().selectProfile(member.profile.id);
    context.push(path).then((_) {
      if (context.mounted) context.read<FamilyController>().reload(silent: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = member.profile;
    final m = member.membership;
    final name = p.isChild ? (p.firstName.isEmpty ? '—' : p.firstName) : s.s18Me;
    final next = member.nextClass;
    final lastAt = member.lastVisitAt;
    final lastText = member.lastVisitDate == null
        ? s.s18NoVisits
        : s.s18LastVisit('${dayLabel(s, member.lastVisitDate!, lang)}${lastAt == null ? '' : ', ${Fmt.dateTime(lastAt.toLocal(), lang).split(', ').last}'}');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Avatar(url: p.avatarUrl, initials: p.initials, size: 52, square: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(20)),
              const SizedBox(height: 4),
              if (member.checkedInToday)
                StatusPill(s.s18CheckedToday, color: AppColors.success, icon: Iconsax.tick_circle_copy)
              else
                Text(lastText, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 13)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        // абонемент: кольцо посещений + статус и срок
        Row(children: [
          MembershipRing(
            used: m?.visitsUsed ?? 0,
            total: m == null ? 0 : m.visitsTotal,
            size: 64,
            stroke: 6,
            color: m == null ? AppColors.text3 : statusColor(m),
            child: Text(m == null ? '—' : (m.unlimited ? '∞' : '${m.visitsLeft ?? 0}'), style: AppTheme.display(20)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m?.name ?? s.noMembership, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(16)),
              const SizedBox(height: 4),
              if (m != null)
                Row(children: [
                  StatusPill(statusLabel(s, m), color: statusColor(m)),
                  if (m.endsOn != null) ...[
                    const SizedBox(width: 8),
                    Flexible(child: Text(s.validUntil(Fmt.dayMonthShort(parseDate(m.endsOn!), lang)), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 13))),
                  ],
                ]),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          TagPill(s.s18VisitsMonth(member.visitsMonth.toString()), icon: Iconsax.calendar_tick_copy, bg: AppColors.surface3),
          TagPill('${s.streak}: ${member.streak.current}', icon: Iconsax.flash_1_copy, bg: AppColors.surface3),
          if (next != null) TagPill('${dayLabel(s, next.date, lang)} ${next.startTime} · ${next.section.name}', icon: Iconsax.clock_1_copy, bg: AppColors.surface3),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _Action(icon: Iconsax.scan_barcode_copy, label: s.navQr, accent: true, onTap: () => _open(context, '/qr'))),
          const SizedBox(width: 8),
          Expanded(child: _Action(icon: Iconsax.ticket_copy, label: s.s18BuyFor, onTap: () => _open(context, '/plans'))),
          const SizedBox(width: 8),
          Expanded(child: _Action(icon: Iconsax.calendar_1_copy, label: s.scheduleTitle, onTap: () {
            context.read<SessionController>().selectProfile(member.profile.id);
            context.go('/schedule');
          })),
          const SizedBox(width: 8),
          Expanded(child: _Action(icon: Iconsax.receipt_copy, label: s.s18Visits, onTap: () => _open(context, '/history'))),
        ]),
      ]),
    );
  }
}

/// Плитка-действие 64: иконка + подпись; QR — лаймовая (главное действие у входа в зал).
class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool accent;
  final VoidCallback onTap;
  const _Action({required this.icon, required this.label, this.accent = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = accent ? AppColors.onLime : AppColors.text;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        scale: 0.95,
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            gradient: accent ? AppColors.limeGrad : null,
            color: accent ? null : AppColors.surface3,
            borderRadius: BorderRadius.circular(AppSizes.rNav),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 22, color: fg),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: AppTheme.title(11, color: fg))),
          ]),
        ),
      ),
    );
  }
}
