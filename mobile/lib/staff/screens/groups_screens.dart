import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../core/errors.dart';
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
import '../widgets.dart';
import '../../features/common/state_views.dart';

IconData sectionIcon(String name, bool kids) {
  final n = name.toLowerCase();
  if (kids) return Iconsax.happyemoji_copy;
  if (n.contains('бокс') && !n.contains('кик')) return Iconsax.weight_1_copy;
  if (n.contains('кик')) return Iconsax.flash_1_copy;
  if (n.contains('борь') || n.contains('грэп')) return Iconsax.people_copy;
  return Iconsax.medal_star_copy;
}

/// Занятия на сегодня: текущее/ближайшее подсвечено. Тренер видит только свои группы (сервер).
class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  late final DataController<ClassesDay> _c = DataController(context.read<StaffRepository>().classes)..reload();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = context.watch<StaffSession>().lang;
    final trainer = context.select<StaffSession, bool>((c) => c.user?.isTrainer ?? false);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: _c,
          builder: (context, _) {
            final d = _c.data;
            return RefreshIndicator(
              color: AppColors.lime,
              backgroundColor: AppColors.surface2,
              onRefresh: () => refreshKeepingData(context, () => _c.reload(silent: true), error: () => _c.error, hasData: () => _c.data != null),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(bottom: tabBarInset(context)),
                children: [
                  DisplayTitle(s.stNavGroups, trailing: Text('${Fmt.weekdayShort(almatyToday(), lang)}, ${Fmt.dayMonth(almatyToday(), lang)}', style: AppTheme.caption.copyWith(fontSize: 15))),
                  if (d == null && _c.error != null)
                    SizedBox(height: 360, child: ErrorState(message: staffErrorText(s, _c.error!), retryLabel: s.retry, onRetry: _c.reload))
                  else if (d == null)
                    const Padding(padding: EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 0), child: Column(children: [Skeleton(height: 112, radius: 16), SizedBox(height: AppSizes.gap), Skeleton(height: 112, radius: 16), SizedBox(height: AppSizes.gap), Skeleton(height: 112, radius: 16)]))
                  else if (d.items.isEmpty)
                    SizedBox(height: 360, child: EmptyState(icon: Iconsax.calendar_remove_copy, text: trainer ? s.stNoClassesTrainer : s.stNoClasses))
                  else
                    for (final c in d.items)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, AppSizes.gap),
                        child: Opacity(
                          opacity: c.cancelled || c.state == 'past' ? 0.55 : 1,
                          child: ClassCard(
                            topLabel: [c.section.name, c.room, ?c.trainer].where((e) => e.isNotEmpty).join(' · '),
                            sectionIcon: sectionIcon(c.section.name, c.isKids),
                            sectionCode: c.cancelled ? s.stClassCancelled : '',
                            time: '${c.start}–${c.end}',
                            below: c.cancelled ? s.stClassCancelled : c.section.name,
                            live: c.live,
                            liveLabel: s.stClassLive,
                            highlighted: c.slotId == d.focusSlotId,
                            right: const Icon(Iconsax.arrow_right_3_copy, size: 22, color: AppColors.text2),
                            onTap: c.cancelled ? null : () => context.push('/group/${c.slotId}'),
                          ),
                        ),
                      ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Группа на занятие: кто записан / может прийти, кто уже пришёл; отметить пришедших списком.
class RosterScreen extends StatefulWidget {
  final int slotId;
  const RosterScreen({super.key, required this.slotId});

  @override
  State<RosterScreen> createState() => _RosterScreenState();
}

class _RosterScreenState extends State<RosterScreen> {
  late final DataController<Roster> _c = DataController(() => context.read<StaffRepository>().roster(widget.slotId))..reload();
  final _selected = <int>{};
  bool _busy = false;
  String? _requestId;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _mark() async {
    final s = S.of(context);
    final markable = {for (final r in _c.data?.items ?? const <RosterRow>[]) if (!r.came && r.canCome) r.profile.id};
    _selected.retainWhere(markable.contains); // после обновления списка кто-то мог уже прийти (отметил другой сотрудник)
    if (_selected.isEmpty || _busy) {
      setState(() {});
      return;
    }
    final ok = await confirmAction(context, title: s.stMarkSelected(_selected.length.toString()), body: s.stCheckinConfirmSub, action: s.stCheckinDo, icon: Iconsax.people_copy);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    // один request_id на эту пачку: повтор после обрыва не спишет второй раз
    _requestId ??= newRequestId();
    try {
      final res = await context.read<StaffRepository>().markClass(widget.slotId, _selected.toList(), requestId: _requestId!);
      if (!mounted) return;
      final done = res.where((r) => r.ok).length;
      final failed = res.where((r) => !r.ok).toList();
      final names = {for (final r in _c.data?.items ?? const <RosterRow>[]) r.profile.id: r.profile.name};
      final failText = failed.map((f) => '${names[f.profileId] ?? ''}: ${reasonText(s, ScanResult(ok: false, code: f.code, message: f.message))}').join('\n');
      showSnack(context, [s.stMarkedN(done.toString()), if (failed.isNotEmpty) failText].join('\n'), error: failed.isNotEmpty);
      _selected.clear();
      _requestId = null;
      await _c.reload(silent: true);
    } catch (e) {
      if (mounted) showStaffError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final canMark = context.select<StaffSession, bool>((c) => c.can(Perm.checkin));
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _c,
          builder: (context, _) {
            final r = _c.data;
            if (r == null) {
              return Column(children: [
                AppHeader(s.stNavGroups),
                Expanded(
                  child: _c.error != null
                      ? ErrorState(message: staffErrorText(s, _c.error!), retryLabel: s.retry, onRetry: _c.reload)
                      : const SingleChildScrollView(
                          physics: NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 0),
                          child: Column(children: [Skeleton(height: 96), SizedBox(height: 24), SkeletonRow(circle: 46), SizedBox(height: 8), SkeletonRow(circle: 46), SizedBox(height: 8), SkeletonRow(circle: 46)]),
                        ),
                ),
              ]);
            }
            final waiting = r.items.where((i) => !i.came).toList();
            final came = r.items.where((i) => i.came).toList();
            final isToday = r.info.date == isoDate(almatyToday());
            return Column(children: [
              AppHeader(r.info.section.name),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.lime,
                  backgroundColor: AppColors.surface2,
                  onRefresh: () => refreshKeepingData(context, () => _c.reload(silent: true), error: () => _c.error),
                  child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24), children: [
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Row(children: [
                        IconBadge(sectionIcon(r.info.section.name, r.info.isKids), size: 52),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${r.info.start}–${r.info.end}', style: AppTheme.display(30)),
                            Text([r.info.room, ?r.info.trainer].where((e) => e.isNotEmpty).join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 13)),
                          ]),
                        ),
                        Column(children: [
                          Text('${r.came}', style: AppTheme.display(34, color: AppColors.lime)),
                          Text(s.stCameN(r.came.toString(), r.items.length.toString()), style: AppTheme.caption.copyWith(fontSize: 11)),
                        ]),
                      ]),
                    ),
                    if (r.items.isEmpty) SizedBox(height: 300, child: EmptyState(icon: Iconsax.people_copy, text: s.stRosterEmpty)),
                    if (waiting.isNotEmpty) ...[
                      SectionTitle('${s.stRosterExpected} · ${waiting.length}', padding: const EdgeInsets.fromLTRB(0, AppSizes.section, 0, 10)),
                      for (final row in waiting)
                        _RosterTile(
                          row: row,
                          selectable: canMark && isToday && row.canCome,
                          selected: _selected.contains(row.profile.id),
                          onToggle: () => setState(() {
                            _selected.contains(row.profile.id) ? _selected.remove(row.profile.id) : _selected.add(row.profile.id);
                            _requestId = null; // другой состав — другая пачка: старый request_id вернул бы прошлый результат
                          }),
                        ),
                    ],
                    if (came.isNotEmpty) ...[
                      SectionTitle('${s.stRosterCame} · ${came.length}', padding: const EdgeInsets.fromLTRB(0, AppSizes.section, 0, 10)),
                      for (final row in came) _RosterTile(row: row, selectable: false, selected: false, onToggle: () {}),
                    ],
                    if (!isToday) Padding(padding: const EdgeInsets.only(top: 12), child: Text(s.stMarkOnlyToday, style: AppTheme.caption)),
                  ]),
                ),
              ),
              if (canMark && isToday && waiting.any((w) => w.canCome))
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 12),
                  child: PrimaryButton(label: s.stMarkSelected(_selected.length.toString()), icon: Iconsax.user_tick_copy, loading: _busy, onTap: _selected.isEmpty ? null : _mark),
                ),
            ]);
          },
        ),
      ),
    );
  }
}

class _RosterTile extends StatelessWidget {
  final RosterRow row;
  final bool selectable;
  final bool selected;
  final VoidCallback onToggle;
  const _RosterTile({required this.row, required this.selectable, required this.selected, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = row.profile;
    final info = <String>[
      if (row.came) s.stCame(row.checkedAt ?? ''),
      if (row.booked) s.stBooked,
      if (row.waitlist) s.stWaitlist,
      if (row.membershipStatus != null && row.membershipStatus != 'active') (row.membershipStatus == 'exhausted' ? s.stReasonNoVisits : s.stReasonExpired),
      if (row.membershipStatus == 'active') row.visitsLeft == null ? s.stUnlimited : '${s.stVisitsLeft}: ${row.visitsLeft}',
      if (row.membershipStatus == null && !row.came) s.stNoMembership,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selectable ? selected : null,
        button: true,
        child: Pressable(
        onTap: selectable ? onToggle : () => context.push('/client/${p.id}'),
        scale: 0.98,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surface2,
            borderRadius: BorderRadius.circular(AppSizes.rCard),
            border: Border.all(color: selected ? AppColors.lime : Colors.transparent, width: 1.5),
          ),
          child: Row(children: [
            Avatar(url: p.avatarUrl, initials: p.initials, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(16)),
                Text(info.join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 12, color: row.membershipStatus != null && row.membershipStatus != 'active' && !row.came ? AppColors.warm : AppColors.text2)),
              ]),
            ),
            if (row.came)
              const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 26)
            else if (selectable)
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: selected ? AppColors.limeGrad : null,
                  border: Border.all(color: selected ? AppColors.limeStroke : AppColors.text3, width: 1.5),
                ),
                child: selected ? Icon(Icons.check_rounded, size: 18, color: AppColors.onLime) : null,
              ),
          ]),
        ),
      ),
      ),
    );
  }
}
