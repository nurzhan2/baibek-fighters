import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../controllers.dart';
import '../models.dart';
import '../repository.dart';
import '../staff_app.dart';
import '../widgets.dart';
import '../../features/common/state_views.dart';

/// «Сегодня»: отметки за день, касса по способам оплаты (не для тренера), продажи, быстрые действия.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  late final DataController<TodayData> _today;
  late final DataController<ClassesDay> _classes;

  @override
  void initState() {
    super.initState();
    final repo = context.read<StaffRepository>();
    _today = DataController(repo.today)..reload();
    _classes = DataController(repo.classes)..reload();
  }

  @override
  void dispose() {
    _today.dispose();
    _classes.dispose();
    super.dispose();
  }

  Future<void> _refresh() => refreshKeepingData(context, () => Future.wait([_today.reload(silent: true), _classes.reload(silent: true)]), error: () => _today.error, hasData: () => _today.data != null);

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.watch<StaffSession>();
    final user = session.user;
    final lang = session.lang;
    final demo = context.read<StaffDeps>().demo;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: TintBackground(
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([_today, _classes]),
            builder: (context, _) {
              final d = _today.data;
              return RefreshIndicator(
                color: AppColors.lime,
                backgroundColor: AppColors.surface2,
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(bottom: tabBarInset(context)),
                  children: [
                    _Header(name: user?.firstName ?? '', role: user?.roleTitle ?? '', demo: demo),
                    DisplayTitle(s.stNavToday, size: 40, trailing: Text(Fmt.dayMonth(almatyToday(), lang), style: AppTheme.caption.copyWith(fontSize: 15))),
                    if (d == null && _today.error != null)
                      SizedBox(height: 360, child: ErrorState(message: staffErrorText(s, _today.error!), retryLabel: s.retry, onRetry: _today.reload))
                    else if (d == null)
                      // скелетон в форме экрана: две плитки, кнопки действий, строки отметок
                      const Padding(
                        padding: EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 0),
                        child: Column(children: [
                          Row(children: [Expanded(child: Skeleton(height: 150, radius: AppSizes.rTile)), SizedBox(width: AppSizes.gap), Expanded(child: Skeleton(height: 150, radius: AppSizes.rTile))]),
                          SizedBox(height: 12),
                          Skeleton(height: 48, radius: AppSizes.rField),
                          SizedBox(height: 24),
                          SkeletonRow(),
                          SizedBox(height: 8),
                          SkeletonRow(),
                        ]),
                      )
                    else ...[
                      Padding(padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad), child: _Tiles(data: d, classes: _classes.data)),
                      if (session.can(Perm.sell) || session.can(Perm.checkin)) ...[
                        const SizedBox(height: 12),
                        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad), child: _Actions(canSell: session.can(Perm.sell))),
                      ],
                      if (d.cash != null) ...[
                        SectionTitle(s.stByMethod),
                        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad), child: _CashCard(cash: d.cash!)),
                      ],
                      SectionTitle('${s.stCheckinsList} · ${d.checkins.length}'),
                      if (d.checkins.isEmpty)
                        EmptyState(icon: Iconsax.scan_barcode_copy, text: s.stNoCheckins, sub: s.stNoCheckinsSub)
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                          child: Column(children: [for (final c in d.checkins) _CheckinRow(c: c)]),
                        ),
                      if (d.sales != null && d.sales!.isNotEmpty) ...[
                        SectionTitle('${s.stSalesList} · ${d.sales!.length}'),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                          child: Column(children: [for (final r in d.sales!) _SaleRow(r: r)]),
                        ),
                      ],
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String name;
  final String role;
  final bool demo;
  const _Header({required this.name, required this.role, required this.demo});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 12, AppSizes.pad, 4),
      child: Row(children: [
        Avatar(initials: initialsOf(name), size: 52, square: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.stHello(name), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(20)),
            Text(role, style: AppTheme.caption),
            if (demo) ...[const SizedBox(height: 6), const DemoBadge()],
          ]),
        ),
      ]),
    );
  }
}

class _Tiles extends StatelessWidget {
  final TodayData data;
  final ClassesDay? classes;
  const _Tiles({required this.data, this.classes});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final cash = data.cash;
    final next = classes?.items.where((c) => c.state == 'upcoming' || c.live).firstOrNull;
    return Row(children: [
      Expanded(
        child: StatTile(
          color: AppColors.tileRed,
          icon: Iconsax.scan_barcode_copy,
          label: s.stCheckinsToday,
          value: '${data.checkins.length}',
          sub: data.checkins.isEmpty ? null : '${data.checkins.first.time} · ${data.checkins.first.profile.name}',
          // сканер — только с правом scan: иначе тренер открывал камеру и получал красное «нет прав» на каждый код
          onTap: context.select<StaffSession, bool>((c) => c.can(Perm.scan)) ? () => context.push('/scan') : null,
        ),
      ),
      const SizedBox(width: AppSizes.gap),
      Expanded(
        child: cash != null
            ? StatTile(
                color: AppColors.tileOrange,
                icon: Iconsax.wallet_3_copy,
                label: s.stCashToday,
                value: formatMoney(cash.total),
                sub: cash.count == 0 ? s.stSaleNo : s.stSalesN(cash.count),
              )
            : StatTile(
                color: AppColors.tileOrange,
                icon: Iconsax.people_copy,
                label: s.stGroupsToday,
                value: '${classes?.items.where((c) => !c.cancelled).length ?? '—'}',
                sub: next == null ? null : s.stNextClass(next.start),
                onTap: () => StatefulNavigationShell.maybeOf(context)?.goBranch(1),
              ),
      ),
    ]);
  }
}

class _Actions extends StatelessWidget {
  final bool canSell;
  const _Actions({required this.canSell});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Row(children: [
      if (canSell) ...[
        Expanded(child: PrimaryButton(label: s.stQuickSellShort, icon: Iconsax.card_add_copy, onTap: () => context.push('/sell'), height: 48)),
        const SizedBox(width: AppSizes.gap),
      ],
      Expanded(
        child: SecondaryButton(
          label: s.stQuickManualShort,
          icon: Iconsax.user_tick_copy,
          height: 48,
          onTap: () => StatefulNavigationShell.maybeOf(context)?.goBranch(2),
        ),
      ),
    ]);
  }
}

class _CashCard extends StatelessWidget {
  final CashSummary cash;
  const _CashCard({required this.cash});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final rows = [
      ('cash', s.stMethodCash),
      ('kaspi_transfer', s.stMethodKaspiTransfer),
      ('kaspi_qr', s.stMethodKaspiQr),
      if ((cash.byMethod['online'] ?? 0) > 0) ('online', s.stMethodOnline),
    ];
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(children: [
        for (final r in rows) KeyValueRow(icon: saleMethodIcon(r.$1), label: r.$2, value: formatMoney(cash.byMethod[r.$1] ?? 0)),
        const Divider(height: 12),
        KeyValueRow(label: s.stTotal, value: formatMoney(cash.total), strong: true),
      ]),
    );
  }
}

class _CheckinRow extends StatelessWidget {
  final TodayCheckin c;
  const _CheckinRow({required this.c});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final parts = [c.section.name, c.time, if (c.method == 'manual') s.stManual, if (c.by != null) s.stByStaff(c.by!)];
    return ClientRow(
      client: c.profile,
      subtitle: parts.join(' · '),
      trailing: Icon(c.method == 'manual' ? Iconsax.user_tick_copy : Iconsax.scan_barcode_copy, size: 20, color: AppColors.text2),
      onTap: () => context.push('/client/${c.profile.id}'),
    );
  }
}

class _SaleRow extends StatelessWidget {
  final SaleRow r;
  const _SaleRow({required this.r});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          IconBadge(saleMethodIcon(r.method), size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.client ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(16)),
              Text([r.plan ?? '', r.time, saleMethodLabel(s, r.method)].where((e) => e.isNotEmpty).join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 13)),
            ]),
          ),
          const SizedBox(width: 8),
          Text(formatMoney(r.amount), style: AppTheme.title(16, w: FontWeight.w500)),
        ]),
      ),
    );
  }
}
