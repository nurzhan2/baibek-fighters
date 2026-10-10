import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../controllers/gamification_controller.dart';
import '../../controllers/home_controller.dart';
import '../../controllers/progress_controller.dart';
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
import '../../data/local_photos.dart';
import '../achievements/achievements_screen.dart';
import '../ai/calories_card.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

/// Прогресс (ТЗ 4.7): пояс, неделя, ачивки, вес и замеры с графиком, цель к турниру, фото до/после, рейтинг.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  @override
  void initState() {
    super.initState();
    final c = context.read<ProgressController>();
    c.reload(silent: c.weight.items.isNotEmpty);
    // Пояс, неделя и стрик раньше жили на главной — подтягиваем их, если главная ещё не грузилась.
    final home = context.read<HomeController>();
    if (home.data == null) home.reload();
    final g = context.read<GamificationController>();
    g.reload(silent: g.achievements.isNotEmpty);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ProgressController>();
    final s = S.of(context);
    final lang = context.watch<SessionController>().lang;
    final home = context.watch<HomeController>().data;
    const pad = EdgeInsets.symmetric(horizontal: AppSizes.pad);
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.lime,
        backgroundColor: AppColors.surface2,
        onRefresh: () => c.reload(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.only(bottom: tabBarInset(context)), // таб-бар плавает над контентом
          children: [
            DisplayTitle(s.progressTitle, trailing: RoundButton(icon: Iconsax.add_copy, color: AppColors.lime, glow: true, onTap: () => _addWeight(context, c), tooltip: s.addWeight)),
            if (home != null) ...[
              const SizedBox(height: 8),
              Padding(padding: pad, child: _Tiles(data: home, lang: lang)),
              const SizedBox(height: 12),
              Padding(padding: pad, child: _BeltBlock(level: home.level, total: home.totalVisits, lang: lang)),
              const SizedBox(height: 12),
              Padding(padding: pad, child: _WeekBlock(data: home, lang: lang)),
            ],
            const _AchievementStories(),
            if (c.loading && c.weight.items.isEmpty && c.error == null)
              const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Column(children: [Skeleton(height: 240), SizedBox(height: 12), Skeleton(height: 150)]))
            else if (c.error != null && c.weight.items.isEmpty && c.photos.isEmpty)
              SizedBox(height: 360, child: ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload))
            else ...[
              if (context.watch<SessionController>().config.aiEnabled) ...[
                const SizedBox(height: AppSizes.section),
                const Padding(padding: pad, child: CaloriesCard()),
              ],
              const SizedBox(height: AppSizes.section),
              Padding(padding: pad, child: _ChartCard(c: c, lang: lang)),
              SectionTitle(s.goalTitle),
              Padding(padding: pad, child: _GoalCard(c: c, lang: lang, onEdit: () => _editGoal(context, c))),
              if (c.latestMeasurements.isNotEmpty) ...[
                SectionTitle(s.bodyMeasurements),
                Padding(padding: pad, child: _Measurements(m: c.latestMeasurements)),
              ],
              SectionTitle(s.photosTitle),
              Padding(padding: pad, child: _Photos(c: c, lang: lang)),
              const _BoardPreview(),
            ],
          ],
        ),
      ),
    );
  }

  void _addWeight(BuildContext context, ProgressController c) {
    showAppSheet(context, builder: (_) => AddWeightSheet(c: c));
  }

  void _editGoal(BuildContext context, ProgressController c) {
    showAppSheet(context, builder: (_) => GoalSheet(c: c));
  }
}

/// Две плитки: hot — пояс, warm — стрик.
class _Tiles extends StatelessWidget {
  final HomeData data;
  final String lang;
  const _Tiles({required this.data, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final st = data.streak;
    return Row(children: [
      Expanded(
        child: StatTile(
          color: AppColors.hot,
          icon: Iconsax.medal_star_copy,
          label: s.beltLabel,
          value: data.level.title(lang),
          sub: data.level.next == null ? s.beltTop : s.beltToNext(data.level.next!.title(lang), (data.level.next!.visits - data.totalVisits).clamp(0, 9999).toString()),
          height: 170,
          onTap: () => context.push('/achievements'),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: StatTile(
          color: AppColors.warm,
          icon: Iconsax.flash_1_copy,
          label: st.weekCurrent > 0 ? s.weekStreak(st.weekCurrent.toString()) : s.streak,
          value: '${st.current}',
          sub: s.streakBest(st.best.toString()),
          height: 170,
        ),
      ),
    ]);
  }
}

/// Пояс: маленький индикатор цвета пояса + лаймовый прогресс до следующего.
class _BeltBlock extends StatelessWidget {
  final Level level;
  final int total;
  final String lang;
  const _BeltBlock({required this.level, required this.total, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final color = AppColors.beltColors[level.code] ?? AppColors.text2;
    return AppCard(
      onTap: () => context.push('/achievements'),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          // цвет пояса — только крошечный индикатор
          Container(width: 28, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 10),
          Expanded(child: Text(level.title(lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(18, w: FontWeight.w500))),
          const Icon(Iconsax.arrow_right_3_copy, size: 18, color: AppColors.text3),
        ]),
        const SizedBox(height: 14),
        ThinProgress(value: level.progress, color: AppColors.lime),
        const SizedBox(height: 10),
        Text(
          level.next == null ? s.beltTop : s.beltToNext(level.next!.title(lang), (level.next!.visits - total).clamp(0, 9999).toString()),
          style: AppTheme.caption.copyWith(fontSize: 13),
        ),
      ]),
    );
  }
}

/// Недельные кружки посещений (переехали с главной).
class _WeekBlock extends StatelessWidget {
  final HomeData data;
  final String lang;
  const _WeekBlock({required this.data, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final done = data.week.where((d) => d.trained).length;
    final ok = done >= data.streak.weeklyNorm;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(s.thisWeek, style: AppTheme.title(18, w: FontWeight.w500))),
          Text('$done / ${data.streak.weeklyNorm}', style: AppTheme.display(26, color: ok ? AppColors.lime : AppColors.text2)),
        ]),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [for (final d in data.week) _DayDot(day: d, label: Fmt.weekdayShort(parseDate(d.date), lang))],
        ),
      ]),
    );
  }
}

class _DayDot extends StatelessWidget {
  final WeekDay day;
  final String label;
  const _DayDot({required this.day, required this.label});

  @override
  Widget build(BuildContext context) {
    final trained = day.trained;
    return Column(children: [
      Text(label, style: AppTheme.title(12, color: day.today ? AppColors.text : AppColors.text2)),
      const SizedBox(height: 8),
      AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: trained ? AppColors.lime : AppColors.surface3,
          border: day.today ? Border.all(color: AppColors.text, width: 2) : null,
        ),
        child: trained ? const Icon(Iconsax.tick_circle_copy, size: 20, color: AppColors.onLime) : null,
      ),
    ]);
  }
}

/// Сторис-ряд ачивок: лайм у свежих (за 7 дней), surface3 у полученных раньше и у закрытых.
class _AchievementStories extends StatelessWidget {
  const _AchievementStories();

  @override
  Widget build(BuildContext context) {
    final g = context.watch<GamificationController>();
    final s = S.of(context);
    final lang = context.watch<SessionController>().lang;
    if (g.achievements.isEmpty) return const SizedBox.shrink();
    final earned = g.achievements.where((a) => a.earned).toList()
      ..sort((a, b) => (b.earnedAt ?? DateTime(2000)).compareTo(a.earnedAt ?? DateTime(2000)));
    final shown = earned.isNotEmpty ? earned : g.achievements.take(8).toList();
    final fresh = DateTime.now().subtract(const Duration(days: 7));
    void open() => context.push('/achievements');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionTitle(s.achTitle, action: s.all, onAction: open),
      StoryRow(items: [
        for (final a in shown.take(12))
          StoryItem(
            label: a.titleFor(lang),
            icon: a.earned ? iconByName(a.icon, fallback: Iconsax.cup_copy) : Iconsax.lock_1_copy,
            seen: !(a.earned && a.earnedAt != null && a.earnedAt!.isAfter(fresh)),
            onTap: open,
          ),
      ]),
    ]);
  }
}

/// Топ-5 рейтинга месяца; полный список — на экране ачивок.
class _BoardPreview extends StatelessWidget {
  const _BoardPreview();

  @override
  Widget build(BuildContext context) {
    final g = context.watch<GamificationController>();
    final s = S.of(context);
    final board = g.leaderboard;
    if (board == null || board.items.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionTitle(s.leaderboardTitle, action: s.all, onAction: () => context.push('/achievements')),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
        child: Column(children: [
          for (final e in board.items.take(5)) Padding(padding: const EdgeInsets.only(bottom: 8), child: LeaderboardRow(entry: e)),
        ]),
      ),
    ]);
  }
}

class _ChartCard extends StatelessWidget {
  final ProgressController c;
  final String lang;
  const _ChartCard({required this.c, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final items = c.weight.items;
    final cur = c.currentWeight;
    final ch = c.change;
    final chColor = ch == null || ch == 0 ? AppColors.text2 : (ch < 0 ? AppColors.lime : AppColors.warm);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 18, 18, 14),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.weightTitle, style: AppTheme.title(18, w: FontWeight.w500)),
                const SizedBox(height: 4),
                Text(cur == null ? '—' : '${Fmt.weight(cur)} ${s.kgShort}', style: AppTheme.display(34)),
              ]),
            ),
            if (ch != null)
              Row(mainAxisSize: MainAxisSize.min, children: [
                if (ch != 0) Icon(ch < 0 ? Iconsax.trend_down_copy : Iconsax.trend_up_copy, size: 20, color: chColor),
                const SizedBox(width: 4),
                Text('${ch > 0 ? '+' : ''}${ch.toStringAsFixed(1)} ${s.kgShort}', style: AppTheme.display(20, color: chColor)),
              ]),
          ]),
        ),
        const SizedBox(height: 14),
        if (items.isEmpty)
          SizedBox(height: 150, child: Center(child: Text(s.chartEmpty, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 14))))
        else
          SizedBox(height: 210, child: _chart(s.kgShort, items)),
      ]),
    );
  }

  Widget _chart(String kg, List<WeightEntry> items) {
    final first = parseDate(items.first.date);
    double x(WeightEntry e) => parseDate(e.date).difference(first).inDays.toDouble();
    final spots = [for (final e in items) FlSpot(x(e), e.weightKg)];
    final target = c.weight.targetWeightKg;
    final vals = [...items.map((e) => e.weightKg), ?target];
    final lo = vals.reduce(math.min) - 1;
    final hi = vals.reduce(math.max) + 1;
    final double step = math.max(1.0, ((hi - lo) / 4).ceilToDouble());
    final minY = (lo / step).floorToDouble() * step;
    final maxY = (hi / step).ceilToDouble() * step;
    final maxX = math.max(spots.last.x, 1).toDouble();
    final axis = AppTheme.caption.copyWith(fontSize: 11);
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: step, getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.stroke, strokeWidth: 1)),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 38, interval: step, getTitlesWidget: (v, m) => Text(v.toStringAsFixed(0), style: axis))),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: math.max(1.0, (maxX / 3).ceilToDouble()),
              getTitlesWidget: (v, m) => (v != m.max && m.max - v < m.appliedInterval * 0.6) ? const SizedBox() : Padding(padding: const EdgeInsets.only(top: 6), child: Text(Fmt.dayMonthShort(first.add(Duration(days: v.toInt())), lang), style: axis.copyWith(fontSize: 10.5))),
            ),
          ),
        ),
        extraLinesData: target == null
            ? null
            : ExtraLinesData(horizontalLines: [HorizontalLine(y: target, color: AppColors.warm, strokeWidth: 1.6, dashArray: [6, 5], label: HorizontalLineLabel(show: true, alignment: Alignment.topRight, style: AppTheme.title(11, color: AppColors.warm, w: FontWeight.w500), labelResolver: (_) => '${Fmt.weight(target)} $kg'))]),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => AppColors.surface3,
            getTooltipItems: (spots) => [for (final sp in spots) LineTooltipItem('${Fmt.weight(sp.y)} $kg\n${Fmt.dayMonthShort(first.add(Duration(days: sp.x.toInt())), lang)}', AppTheme.title(12, w: FontWeight.w500))],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.25,
            barWidth: 3,
            color: AppColors.lime,
            dotData: FlDotData(show: true, getDotPainter: (_, _, _, _) => FlDotCirclePainter(radius: 4, color: AppColors.surface2, strokeColor: AppColors.lime, strokeWidth: 2.5)),
            belowBarData: BarAreaData(show: true, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.lime.withValues(alpha: 0.30), AppColors.lime.withValues(alpha: 0)])),
          ),
        ],
      ),
      duration: const Duration(milliseconds: 600),
    );
  }
}

class _GoalCard extends StatelessWidget {
  final ProgressController c;
  final String lang;
  final VoidCallback onEdit;
  const _GoalCard({required this.c, required this.lang, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final w = c.weight;
    final target = w.targetWeightKg;
    final cur = c.currentWeight;
    if (target == null) {
      return ListRow(
        icon: Iconsax.flag_2_copy,
        title: s.goalTitle,
        subtitle: s.noGoal,
        trailing: const Icon(Iconsax.arrow_right_3_copy, size: 20, color: AppColors.text2),
        onTap: onEdit,
      );
    }
    final start = c.startWeight ?? cur ?? target;
    final totalSpan = (start - target).abs();
    final done = cur == null || totalSpan == 0 ? 0.0 : ((start - cur).abs() / totalSpan).clamp(0.0, 1.0);
    final left = cur == null ? null : (cur - target);
    final reached = left != null && ((start >= target && left <= 0) || (start < target && left >= 0));
    final days = w.targetDate == null ? null : parseDate(w.targetDate!).difference(almatyToday()).inDays;
    final hasClass = w.weightClass != null && w.weightClass!.isNotEmpty;
    return Column(children: [
      ListRow(
        icon: Iconsax.flag_2_copy,
        title: '${Fmt.weight(target)} ${s.kgShort}',
        subtitle: hasClass ? w.weightClass! : s.goalTitle,
        pill: days != null && days >= 0 ? s.goalDaysLeft(days) : null,
        onTap: onEdit,
      ),
      const SizedBox(height: 8),
      AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ThinProgress(value: reached ? 1 : done, color: AppColors.lime),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Text(reached ? s.goalReached : (left == null ? '' : s.goalLeft(left.abs().toStringAsFixed(1))), style: AppTheme.title(15, color: reached ? AppColors.lime : AppColors.text, w: FontWeight.w500))),
            GestureDetector(onTap: onEdit, child: Text(s.editGoal, style: AppTheme.title(14, color: AppColors.lime))),
          ]),
          if (c.warning != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(AppSizes.rField)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Iconsax.info_circle_copy, size: 18, color: AppColors.warm),
                const SizedBox(width: 8),
                Expanded(child: Text(c.warning!, style: AppTheme.title(13, color: AppColors.warm, w: FontWeight.w400).copyWith(height: 1.35))),
              ]),
            ),
          ],
          const SizedBox(height: 12),
          Text(s.goalDisclaimer, style: AppTheme.caption.copyWith(height: 1.4)),
        ]),
      ),
    ]);
  }
}

class _Measurements extends StatelessWidget {
  final Map<String, double> m;
  const _Measurements({required this.m});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final labels = {'chest': s.chest, 'waist': s.waist, 'hips': s.hips};
    final keys = ['chest', 'waist', 'hips'];
    return Row(children: [
      for (var i = 0; i < keys.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: AppCard(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(children: [
              Text(m[keys[i]] == null ? '—' : Fmt.weight(m[keys[i]]!), style: AppTheme.display(26)),
              const SizedBox(height: 3),
              Text(labels[keys[i]]!, style: AppTheme.caption),
            ]),
          ),
        ),
      ],
    ]);
  }
}

class _Photos extends StatelessWidget {
  final ProgressController c;
  final String lang;
  const _Photos({required this.c, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final before = c.photos.where((p) => p.kind == 'before').toList();
    final after = c.photos.where((p) => p.kind == 'after').toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Iconsax.lock_1_copy, size: 14, color: AppColors.text2),
        const SizedBox(width: 6),
        Expanded(child: Text(s.photoPrivate, style: AppTheme.caption)),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _slot(context, s.photoBefore, before.lastOrNull, 'before')),
        const SizedBox(width: 12),
        Expanded(child: _slot(context, s.photoAfter, after.lastOrNull, 'after')),
      ]),
      if (c.photos.length > 2) ...[
        const SizedBox(height: 12),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: c.photos.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final p = c.photos[c.photos.length - 1 - i];
              return GestureDetector(
                onLongPress: () => _confirmDelete(context, p),
                onTap: () => _view(context, p),
                child: ClipRRect(borderRadius: BorderRadius.circular(AppSizes.rCard), child: Image.memory(p.bytes, width: 82, height: 82, fit: BoxFit.cover)),
              );
            },
          ),
        ),
      ],
    ]);
  }

  Widget _slot(BuildContext context, String label, ProgressPhoto? p, String kind) {
    final s = S.of(context);
    return Pressable(
      onTap: () => p == null ? _add(context, kind) : _view(context, p),
      onLongPress: p == null ? null : () => _confirmDelete(context, p),
      scale: 0.97,
      child: AspectRatio(
        aspectRatio: 0.78,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),
          child: Stack(fit: StackFit.expand, children: [
            if (p != null) Image.memory(p.bytes, fit: BoxFit.cover)
            else Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const IconBadge(Iconsax.camera_copy, size: 52, color: AppColors.text2),
              const SizedBox(height: 10),
              Text(s.addPhoto, style: AppTheme.caption.copyWith(fontSize: 13)),
            ]),
            Positioned(left: 10, top: 10, child: TagPill(label, bg: kind == 'before' ? null : AppColors.lime, fg: kind == 'before' ? AppColors.text : AppColors.onLime)),
            if (p != null) Positioned(right: 8, bottom: 8, child: RoundButton(icon: Iconsax.camera_copy, size: 36, color: Colors.black54, onTap: () => _add(context, kind))),
          ]),
        ),
      ),
    );
  }

  Future<void> _add(BuildContext context, String kind) async {
    final s = S.of(context);
    final source = await showAppSheet<ImageSource>(
      context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListRow(icon: Iconsax.camera_copy, title: s.fromCamera, onTap: () => Navigator.pop(ctx, ImageSource.camera)),
            const SizedBox(height: 8),
            ListRow(icon: Iconsax.gallery_copy, title: s.fromGallery, onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
          ]),
        ),
      ),
    );
    if (source == null) return;
    try {
      final x = await ImagePicker().pickImage(source: source, maxWidth: 900, imageQuality: 70);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      await c.addPhoto(ProgressPhoto(id: DateTime.now().microsecondsSinceEpoch.toString(), date: todayIso(), kind: kind, bytes: bytes));
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  void _view(BuildContext context, ProgressPhoto p) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: GestureDetector(onTap: () => Navigator.pop(ctx), child: InteractiveViewer(child: Image.memory(p.bytes, fit: BoxFit.contain))),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, ProgressPhoto p) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deletePhotoQ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)), TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.delete, style: const TextStyle(color: AppColors.danger)))],
      ),
    );
    if (ok == true) await c.removePhoto(p);
  }
}

class AddWeightSheet extends StatefulWidget {
  final ProgressController c;
  const AddWeightSheet({super.key, required this.c});

  @override
  State<AddWeightSheet> createState() => _AddWeightSheetState();
}

class _AddWeightSheetState extends State<AddWeightSheet> {
  late double _weight = widget.c.currentWeight ?? 70;
  final _chest = TextEditingController();
  final _waist = TextEditingController();
  final _hips = TextEditingController();
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _chest.dispose();
    _waist.dispose();
    _hips.dispose();
    _note.dispose();
    super.dispose();
  }

  double? _num(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '.'));

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final m = <String, double>{
        if (_num(_chest) != null) 'chest': _num(_chest)!,
        if (_num(_waist) != null) 'waist': _num(_waist)!,
        if (_num(_hips) != null) 'hips': _num(_hips)!,
      };
      await widget.c.addWeight(_weight, measurements: m, note: _note.text.trim());
      if (!mounted) return;
      showSnack(context, S.of(context).savedOk);
      Navigator.pop(context);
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.addWeight, style: AppTheme.head(22)),
        const SizedBox(height: 16),
        NumberStepper(label: s.weightKgLabel, value: _weight, min: 20, max: 300, step: 0.1, decimals: 1, suffix: S.of(context).kgShort, onChanged: (v) => setState(() => _weight = double.parse(v.toStringAsFixed(1)))),
        const SizedBox(height: 16),
        Text(s.measurements, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: _chest, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: s.chest))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: _waist, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: s.waist))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: _hips, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: s.hips))),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _note, decoration: InputDecoration(labelText: s.noteLabel)),
        const SizedBox(height: 20),
        PrimaryButton(label: s.save, loading: _busy, onTap: _save),
      ]),
    );
  }
}

class GoalSheet extends StatefulWidget {
  final ProgressController c;
  const GoalSheet({super.key, required this.c});

  @override
  State<GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<GoalSheet> {
  late double _target = widget.c.weight.targetWeightKg ?? ((widget.c.currentWeight ?? 75) - 3).roundToDouble();
  late DateTime? _date = widget.c.weight.targetDate == null ? null : parseDate(widget.c.weight.targetDate!);
  late final _class = TextEditingController(text: widget.c.weight.weightClass ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _class.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await widget.c.setTarget(kg: _target, date: _date == null ? null : isoDate(_date!), weightClass: _class.text.trim().isEmpty ? null : _class.text.trim());
      if (!mounted) return;
      Navigator.pop(context);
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.goalTitle, style: AppTheme.head(22)),
        const SizedBox(height: 16),
        NumberStepper(label: s.targetWeight, value: _target, min: 20, max: 300, step: 0.5, decimals: 1, suffix: S.of(context).kgShort, onChanged: (v) => setState(() => _target = v.toDouble())),
        const SizedBox(height: 14),
        DateField(label: s.targetDate, value: _date, placeholder: s.pickDate, format: (d) => Fmt.full(d, lang), first: almatyToday(), last: almatyToday().add(const Duration(days: 730)), onPicked: (d) => setState(() => _date = d)),
        const SizedBox(height: 14),
        LabeledField(label: s.weightClass, controller: _class, hint: '77'),
        const SizedBox(height: 12),
        Text(s.goalDisclaimer, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5, height: 1.4)),
        const SizedBox(height: 18),
        PrimaryButton(label: s.save, loading: _busy, onTap: _save),
      ]),
    );
  }
}
