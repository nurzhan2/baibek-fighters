import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/schedule_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/ring.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../common/ui_helpers.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  @override
  void initState() {
    super.initState();
    final c = context.read<ScheduleController>();
    if (c.items.isEmpty) c.reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ScheduleController>();
    final s = S.of(context);
    final lang = context.watch<SessionController>().lang;
    final items = c.dayItems;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: AppColors.card,
        onRefresh: () => c.reload(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 120),
          children: [
            ScreenTitle(s.scheduleTitle, trailing: _WeekNav(c: c, lang: lang)),
            _DayStrip(c: c, lang: lang),
            const SizedBox(height: 12),
            _Filters(c: c),
            const SizedBox(height: 8),
            if (c.loading && c.items.isEmpty)
              const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Column(children: [Skeleton(height: 110), SizedBox(height: 12), Skeleton(height: 110)]))
            else if (c.error != null && c.items.isEmpty)
              SizedBox(height: 300, child: ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload))
            else if (items.isEmpty)
              SizedBox(height: 260, child: EmptyState(icon: Icons.event_busy_rounded, text: s.noClasses))
            else
              for (final i in items) Padding(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 6, AppSizes.pad, 6), child: _ClassCard(item: i, onTap: () => _openDetail(context, c, i, lang))),
            if (c.myBookings.isNotEmpty) ...[
              SectionHeader(s.myBookings),
              for (final b in c.myBookings) Padding(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 10), child: _BookingTile(b: b, lang: lang)),
            ],
          ],
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, ScheduleController c, ScheduleItem item, String lang) {
    showAppSheet(context, builder: (_) => ChangeNotifierProvider.value(value: c, child: ClassSheet(slotId: item.slotId, date: item.date, lang: lang)));
  }
}

class _WeekNav extends StatelessWidget {
  final ScheduleController c;
  final String lang;
  const _WeekNav({required this.c, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      RoundButton(icon: Icons.chevron_left_rounded, size: 40, tooltip: s.prevWeek, onTap: () => c.shiftWeek(-1)),
      const SizedBox(width: 8),
      RoundButton(icon: Icons.chevron_right_rounded, size: 40, tooltip: s.nextWeek, onTap: () => c.shiftWeek(1)),
    ]);
  }
}

class _DayStrip extends StatelessWidget {
  final ScheduleController c;
  final String lang;
  const _DayStrip({required this.c, required this.lang});

  @override
  Widget build(BuildContext context) {
    final today = almatyToday();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 10),
        child: Align(alignment: Alignment.centerLeft, child: Text(Fmt.monthYear(c.selected, lang), style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600))),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            for (final d in c.days)
              Expanded(
                child: Pressable(
                  onTap: () => c.selectDay(d),
                  scale: 0.92,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: d == c.selected ? AppColors.primary : AppColors.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: d == today && d != c.selected ? AppColors.primary : Colors.transparent, width: 1.5),
                      boxShadow: d == c.selected ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.4), blurRadius: 14)] : null,
                    ),
                    child: Column(children: [
                      Text(Fmt.weekdayShort(d, lang), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: d == c.selected ? Colors.white : AppColors.textSecondary)),
                      const SizedBox(height: 4),
                      Text('${d.day}', style: AppTheme.head(18)),
                      const SizedBox(height: 4),
                      Container(width: 5, height: 5, decoration: BoxDecoration(shape: BoxShape.circle, color: c.hasClasses(d) ? (d == c.selected ? Colors.white : AppColors.primary) : Colors.transparent)),
                    ]),
                  ),
                ),
              ),
          ],
        ),
      ),
    ]);
  }
}

class _Filters extends StatelessWidget {
  final ScheduleController c;
  const _Filters({required this.c});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    Widget chip(String label, bool sel, VoidCallback onTap, {Color? color}) => Pressable(
          onTap: onTap,
          scale: 0.94,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: sel ? (color ?? AppColors.primary) : AppColors.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: sel ? (color ?? AppColors.primary) : AppColors.border),
            ),
            child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: sel ? Colors.white : AppColors.textSecondary)),
          ),
        );
    final trainer = c.trainers.where((t) => t.id == c.trainerId).firstOrNull;
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
        children: [
          chip(s.allSections, c.sectionId == null, () => c.setSection(null)),
          for (final sec in c.sections) ...[const SizedBox(width: 8), chip(sec.name, c.sectionId == sec.id, () => c.setSection(sec.id), color: AppColors.parse(sec.color))],
          const SizedBox(width: 8),
          Pressable(
            scale: 0.94,
            onTap: () => _pickTrainer(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(color: trainer != null ? AppColors.gold.withValues(alpha: 0.18) : AppColors.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: trainer != null ? AppColors.gold : AppColors.border)),
              child: Row(children: [
                Icon(Icons.person_rounded, size: 16, color: trainer != null ? AppColors.gold : AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(trainer?.name.split(' ').first ?? s.trainerLabel, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: trainer != null ? AppColors.gold : AppColors.textSecondary)),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  void _pickTrainer(BuildContext context) {
    final s = S.of(context);
    showAppSheet(
      context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text(s.allTrainers, style: const TextStyle(fontWeight: FontWeight.w700)),
            trailing: c.trainerId == null ? Icon(Icons.check_rounded, color: AppColors.primary) : null,
            onTap: () {
              c.setTrainer(null);
              Navigator.pop(ctx);
            },
          ),
          for (final t in c.trainers)
            ListTile(
              leading: Avatar(url: t.photoUrl, initials: t.name.isEmpty ? 'T' : t.name[0], size: 38),
              title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              trailing: c.trainerId == t.id ? Icon(Icons.check_rounded, color: AppColors.primary) : null,
              onTap: () {
                c.setTrainer(t.id);
                Navigator.pop(ctx);
              },
            ),
          const SizedBox(height: 12),
        ]),
      ),
    );
  }
}

class _ClassCard extends StatelessWidget {
  final ScheduleItem item;
  final VoidCallback onTap;
  const _ClassCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final color = AppColors.parse(item.section.color);
    final cancelled = item.cancelled;
    final decoration = cancelled ? TextDecoration.lineThrough : null;
    final ratio = item.capacity == 0 ? 0.0 : item.booked / item.capacity;
    return Opacity(
      opacity: cancelled ? 0.55 : 1,
      child: AppCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: IntrinsicHeight(
          child: Row(children: [
            Container(width: 6, decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.horizontal(left: Radius.circular(AppSizes.radius)))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(item.startTime, style: AppTheme.head(20).copyWith(decoration: decoration)),
                const SizedBox(height: 2),
                Text(item.endTime, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              ]),
            ),
            Container(width: 1, color: AppColors.border),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(item.section.name, style: AppTheme.head(17).copyWith(decoration: decoration))),
                    if (cancelled) StatusPill(s.classCancelled, color: AppColors.danger)
                    else if (item.myBooking != null) StatusPill(item.myBooking!.status == 'waitlist' ? s.onWaitlist : s.youBooked, color: item.myBooking!.status == 'waitlist' ? AppColors.warning : AppColors.success, icon: Icons.check_circle_rounded),
                  ]),
                  const SizedBox(height: 6),
                  Text('${item.trainerName ?? ''}${item.room.isEmpty ? '' : ' · ${item.room}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: 10),
                  if (item.section.requiresBooking && item.capacity > 0) ...[
                    ThinProgress(value: ratio, color: ratio >= 1 ? AppColors.danger : color, height: 5),
                    const SizedBox(height: 5),
                    Text(item.isFull ? s.spotsFull : s.spotsFree(item.freeSpots.toString(), item.capacity.toString()), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: item.isFull ? AppColors.danger : AppColors.textSecondary)),
                  ] else
                    Text(s.openAccess, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _BookingTile extends StatelessWidget {
  final Booking b;
  final String lang;
  const _BookingTile({required this.b, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final waitlist = b.status == 'waitlist';
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, color: (waitlist ? AppColors.warning : AppColors.success).withValues(alpha: 0.15)), child: Icon(waitlist ? Icons.hourglass_top_rounded : Icons.event_available_rounded, color: waitlist ? AppColors.warning : AppColors.success)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(b.sectionName, style: const TextStyle(fontWeight: FontWeight.w800)),
          Text('${dayLabel(s, b.date, lang)}, ${b.startTime}${waitlist ? ' · ${s.onWaitlist}' : ''}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ])),
      ]),
    );
  }
}

/// Детали занятия + запись / лист ожидания / отмена.
class ClassSheet extends StatefulWidget {
  final int slotId;
  final String date;
  final String lang;
  const ClassSheet({super.key, required this.slotId, required this.date, required this.lang});

  @override
  State<ClassSheet> createState() => _ClassSheetState();
}

class _ClassSheetState extends State<ClassSheet> {
  bool _busy = false;

  Future<void> _run(Future<String> Function() fn) async {
    setState(() => _busy = true);
    try {
      final msg = await fn();
      if (!mounted) return;
      showSnack(context, msg);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ScheduleController>();
    final s = S.of(context);
    final cancelHours = context.read<SessionController>().config.bookingCancelHours;
    final item = c.items.where((i) => i.slotId == widget.slotId && i.date == widget.date).firstOrNull;
    if (item == null) return const SizedBox(height: 120);
    final color = AppColors.parse(item.section.color);
    final booked = item.myBooking;
    final needsBooking = item.section.requiresBooking;

    String label;
    VoidCallback? action;
    bool outlined = false;
    if (item.cancelled) {
      label = s.classCancelled;
      action = null;
    } else if (booked != null) {
      label = s.cancelBooking;
      outlined = true;
      action = () => _run(() async {
            await c.cancel(item);
            return s.bookingCancelled;
          });
    } else if (!needsBooking) {
      label = s.bookingNotRequired;
      action = null;
    } else {
      label = item.isFull ? s.joinWaitlist : s.book;
      action = () => _run(() async {
            final b = await c.book(item);
            return b.status == 'waitlist' ? s.waitlistOk : s.bookedOk;
          });
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 28),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 56, height: 56, decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.18)), child: Icon(Icons.sports_mma, color: color, size: 28)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.section.name, style: AppTheme.head(24)),
            Text('${dayLabel(s, item.date, widget.lang)}, ${item.startTime}–${item.endTime}', style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          ])),
        ]),
        const SizedBox(height: 20),
        _row(Icons.person_rounded, s.trainerLabel, item.trainerName ?? '—'),
        _row(Icons.meeting_room_rounded, s.roomLabel, item.room.isEmpty ? '—' : item.room),
        if (needsBooking) _row(Icons.groups_rounded, item.isFull ? s.spotsFull : s.spotsFree(item.freeSpots.toString(), item.capacity.toString()), booked == null ? '' : (booked.status == 'waitlist' ? s.onWaitlist : s.youBooked)),
        if (needsBooking && !item.cancelled) Padding(padding: const EdgeInsets.only(top: 6, bottom: 4), child: Text(s.cancelNote(cancelHours.toString()), style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5))),
        const SizedBox(height: 18),
        PrimaryButton(label: label, onTap: action, loading: _busy, outlined: outlined, color: outlined ? null : (item.isFull && booked == null ? AppColors.warning : null)),
      ]),
    );
  }

  Widget _row(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: const TextStyle(color: AppColors.textSecondary))),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      );
}
