import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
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
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../common/state_views.dart';
import '../common/ui_helpers.dart';

/// Инициалы из имени («Ерлан Нурпеисов» → «ЕН»).
String _initials(String? name) {
  final parts = (name ?? '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((e) => e.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '–';
  return parts.take(2).map((e) => e[0].toUpperCase()).join();
}

/// Короткий код секции под кругом («MMA», «БОК»).
String _code(String name) {
  final n = name.trim();
  return (n.length <= 4 ? n : n.substring(0, 3)).toUpperCase();
}

/// Иконка секции по id: в расписании у секции только имя/цвет, иконка лежит в справочнике секций.
IconData _sectionIcon(ScheduleController c, int id) =>
    iconByName(c.sections.where((e) => e.id == id).firstOrNull?.icon);

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

/// Скелетон в форме карточек занятий (ClassCard): круг секции слева, крупное время по центру, справа тренер.
class _ClassesSkeleton extends StatelessWidget {
  const _ClassesSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget card() => Container(
          height: 112,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(16)),
          child: const Row(children: [
            Skeleton(height: 44, width: 44, radius: 22),
            SizedBox(width: 14),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                FractionallySizedBox(widthFactor: 0.5, child: Skeleton(height: 10, radius: 5)),
                SizedBox(height: 10),
                FractionallySizedBox(widthFactor: 0.7, child: Skeleton(height: 28, radius: 8)),
              ]),
            ),
            SizedBox(width: 14),
            Skeleton(height: 36, width: 36, radius: 18),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 6, AppSizes.pad, 6),
      child: Column(children: [card(), const SizedBox(height: 12), card(), const SizedBox(height: 12), card()]),
    );
  }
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
    final today = almatyToday();
    // Буквы дней берём из локали: days всегда начинаются с понедельника, индекс = weekday - 1.
    final letters = [for (final d in c.days) Fmt.weekdayShort(d, lang)];
    return TintBackground(
      subtle: true,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.lime,
          backgroundColor: AppColors.surface2,
          onRefresh: () => refreshKeepingData(context, () => c.reload(silent: true), error: () => c.error, hasData: () => c.itemsValid),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: tabBarInset(context)),
            children: [
              // как «Games» у Dunkra: компактный заголовок по центру, действие справа
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.pad,
                  8,
                  AppSizes.pad,
                  0,
                ),
                child: SizedBox(
                  height: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Text(
                        s.scheduleTitle,
                        style: AppTheme.title(22, w: FontWeight.w500),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: RoundButton(
                          icon: Iconsax.user_copy,
                          size: 44,
                          tooltip: s.trainerLabel,
                          color: c.trainerId != null ? AppColors.lime : null,
                          onTap: () => _pickTrainer(context, c),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              DateStrip(
                title: Fmt.monthYear(c.selected, lang),
                days: c.days,
                selected: c.selected,
                today: today,
                weekdayLetters: letters,
                marked: {
                  for (final d in c.days)
                    if (c.hasClasses(d)) d,
                },
                onSelect: c.selectDay,
                onPrev: () => c.shiftWeek(-1),
                onNext: () => c.shiftWeek(1),
                prevLabel: s.prevWeek,
                nextLabel: s.nextWeek,
              ),
              const SizedBox(height: 16),
              FilterChips<int?>(
                items: [
                  (null, s.allSections),
                  for (final sec in c.sections) (sec.id, sec.nameFor(lang)),
                ],
                selected: c.sectionId,
                onChanged: c.setSection,
              ),
              const SizedBox(height: 14),
              // неделя/фильтры сменились, а ответа ещё нет — скелетон карточек, а не ложное «нет занятий»
              if (!c.itemsValid && c.error == null)
                const _ClassesSkeleton()
              else if (c.error != null && !c.itemsValid)
                SizedBox(
                  height: 300,
                  child: ErrorState(
                    message: errorText(s, c.error!),
                    retryLabel: s.retry,
                    onRetry: c.reload,
                  ),
                )
              else if (items.isEmpty)
                SizedBox(
                  height: 260,
                  child: EmptyState(
                    icon: Iconsax.calendar_remove_copy,
                    text: s.noClasses,
                  ),
                )
              else
                for (final i in items)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSizes.pad,
                      6,
                      AppSizes.pad,
                      6,
                    ),
                    child: _ClassTile(
                      item: i,
                      icon: _sectionIcon(c, i.section.id),
                      lang: lang,
                      onTap: () => _openDetail(context, c, i, lang),
                    ),
                  ),
              if (c.myBookings.isNotEmpty) ...[
                SectionTitle(s.myBookings),
                for (final b in c.myBookings)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSizes.pad,
                      0,
                      AppSizes.pad,
                      10,
                    ),
                    child: _BookingTile(b: b, lang: lang),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openDetail(
    BuildContext context,
    ScheduleController c,
    ScheduleItem item,
    String lang,
  ) {
    showAppSheet(
      context,
      builder: (_) => ChangeNotifierProvider.value(
        value: c,
        child: ClassSheet(slotId: item.slotId, date: item.date, lang: lang),
      ),
    );
  }

  void _pickTrainer(BuildContext context, ScheduleController c) {
    final s = S.of(context);
    showAppSheet(
      context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 20),
          children: [
            ListRow(
              height: 64,
              icon: Iconsax.people_copy,
              title: s.allTrainers,
              selected: c.trainerId == null,
              showCheck: true,
              onTap: () {
                c.setTrainer(null);
                Navigator.pop(ctx);
              },
            ),
            for (final t in c.trainers) ...[
              const SizedBox(height: 8),
              ListRow(
                height: 64,
                leading: Avatar(
                  url: t.photoUrl,
                  initials: _initials(t.name),
                  size: 56,
                ),
                title: t.name,
                selected: c.trainerId == t.id,
                showCheck: true,
                onTap: () {
                  c.setTrainer(t.id);
                  Navigator.pop(ctx);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Карточка занятия = Dunkra «Games»: время Display по центру, круг секции слева, тренер/места справа.
class _ClassTile extends StatelessWidget {
  final ScheduleItem item;
  final IconData icon;
  final String lang;
  final VoidCallback onTap;
  const _ClassTile({
    required this.item,
    required this.icon,
    required this.lang,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final cancelled = item.cancelled;
    final booking = item.myBooking;
    final now = DateTime.now();
    final live =
        !cancelled && now.isAfter(item.startsAt) && now.isBefore(item.endsAt);
    final minutes = item.endsAt.difference(item.startsAt).inMinutes;
    final String below;
    if (cancelled) {
      below = s.classCancelled;
    } else if (booking != null) {
      below = booking.status == 'waitlist' ? s.onWaitlist : s.youBooked;
    } else if (item.changed) {
      // зал перенёс время / заменил тренера на эту дату — время и тренер уже новые, поясняем почему
      below = item.note.isNotEmpty ? '${s.scheduleChanged}: ${item.note}' : s.scheduleChanged;
    } else {
      below = '${Fmt.dayMonthShort(item.startsAt, lang)} · $minutes′';
    }
    final spots = item.section.requiresBooking && item.capacity > 0;
    final topParts = [
      if (item.room.isNotEmpty) item.room,
      if ((item.trainerName ?? '').isNotEmpty) item.trainerName!,
    ];
    return Opacity(
      opacity: cancelled ? 0.55 : 1,
      child: ClassCard(
        topLabel: topParts.join(' · '),
        sectionIcon: icon,
        sectionCode: _code(item.section.name),
        time: item.startTime,
        below: below,
        live: live,
        highlighted: booking != null && !cancelled,
        onTap: onTap,
        right: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            (item.trainerPhoto ?? '').isNotEmpty
                ? Avatar(url: item.trainerPhoto, initials: _initials(item.trainerName), size: 44)
                : InitialsCircle(_initials(item.trainerName), size: 44),
            const SizedBox(height: 6),
            Text(
              spots
                  ? (item.isFull
                        ? s.spotsFull
                        : '${item.freeSpots}/${item.capacity}')
                  : s.openAccess,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.title(
                11,
                color: spots && item.isFull
                    ? AppColors.danger
                    : AppColors.text2,
                w: FontWeight.w400,
              ),
            ),
          ],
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
    return ListRow(
      height: 72,
      icon: waitlist ? Iconsax.timer_1_copy : Iconsax.calendar_tick_copy,
      title: b.sectionName,
      subtitle:
          '${dayLabel(s, b.date, lang)}, ${b.startTime}${waitlist ? ' · ${s.onWaitlist}' : ''}',
    );
  }
}

/// Детали занятия + запись / лист ожидания / отмена.
class ClassSheet extends StatefulWidget {
  final int slotId;
  final String date;
  final String lang;
  const ClassSheet({
    super.key,
    required this.slotId,
    required this.date,
    required this.lang,
  });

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
    final cancelHours = context
        .read<SessionController>()
        .config
        .bookingCancelHours;
    final item = c.items
        .where((i) => i.slotId == widget.slotId && i.date == widget.date)
        .firstOrNull;
    if (item == null) return const SizedBox(height: 120);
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(_sectionIcon(c, item.section.id), size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.section.name.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.display(28),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${dayLabel(s, item.date, widget.lang)}, ${item.startTime}–${item.endTime}',
                      style: AppTheme.caption.copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _row(Iconsax.user_copy, s.trainerLabel, item.trainerName ?? '—'),
          _row(
            Iconsax.location_copy,
            s.roomLabel,
            item.room.isEmpty ? '—' : item.room,
          ),
          if (needsBooking)
            _row(
              Iconsax.people_copy,
              item.isFull
                  ? s.spotsFull
                  : s.spotsFree(
                      item.freeSpots.toString(),
                      item.capacity.toString(),
                    ),
              booked == null
                  ? ''
                  : (booked.status == 'waitlist' ? s.onWaitlist : s.youBooked),
            ),
          if (needsBooking && !item.cancelled)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: Text(
                s.cancelNote(cancelHours.toString()),
                style: AppTheme.caption.copyWith(fontSize: 12.5),
              ),
            ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: label,
            onTap: action,
            loading: _busy,
            outlined: outlined,
            color: outlined
                ? null
                : (item.isFull && booked == null ? AppColors.warm : null),
          ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Icon(icon, size: 20, color: AppColors.text2),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: AppTheme.title(
              15,
              color: AppColors.text2,
              w: FontWeight.w400,
            ),
          ),
        ),
        Text(value, style: AppTheme.title(15)),
      ],
    ),
  );
}
