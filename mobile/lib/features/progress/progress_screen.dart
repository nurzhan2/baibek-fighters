import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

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
import '../../data/local_photos.dart';
import '../ai/calories_card.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

/// Прогресс (ТЗ 4.7): вес и замеры с графиком, цель к турниру, фото до/после.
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
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ProgressController>();
    final s = S.of(context);
    final lang = context.watch<SessionController>().lang;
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
            ScreenTitle(s.progressTitle, trailing: RoundButton(icon: Icons.add_rounded, color: AppColors.primary, glow: true, onTap: () => _addWeight(context, c), tooltip: s.addWeight)),
            if (c.loading && c.weight.items.isEmpty && c.error == null)
              const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Column(children: [Skeleton(height: 240), SizedBox(height: 12), Skeleton(height: 150)]))
            else if (c.error != null && c.weight.items.isEmpty && c.photos.isEmpty)
              SizedBox(height: 360, child: ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload))
            else ...[
              Padding(padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad), child: _Summary(c: c)),
              const SizedBox(height: 14),
              if (context.watch<SessionController>().config.aiEnabled) ...[
                const Padding(padding: EdgeInsets.symmetric(horizontal: AppSizes.pad), child: CaloriesCard()),
                const SizedBox(height: 14),
              ],
              Padding(padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad), child: _ChartCard(c: c, lang: lang)),
              const SizedBox(height: 14),
              Padding(padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad), child: _GoalCard(c: c, lang: lang, onEdit: () => _editGoal(context, c))),
              if (c.latestMeasurements.isNotEmpty) ...[
                SectionHeader(s.bodyMeasurements),
                Padding(padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad), child: _Measurements(m: c.latestMeasurements)),
              ],
              SectionHeader(s.photosTitle),
              Padding(padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad), child: _Photos(c: c, lang: lang)),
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

class _Summary extends StatelessWidget {
  final ProgressController c;
  const _Summary({required this.c});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final cur = c.currentWeight;
    final ch = c.change;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.currentWeight.toUpperCase(), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(cur == null ? '—' : '${Fmt.weight(cur)} ${s.kgShort}', style: AppTheme.head(30)),
          ]),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.weightChange.toUpperCase(), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(children: [
              if (ch != null && ch != 0) Icon(ch < 0 ? Icons.trending_down_rounded : Icons.trending_up_rounded, color: ch < 0 ? AppColors.success : AppColors.warning),
              const SizedBox(width: 4),
              Flexible(child: Text(ch == null ? '—' : '${ch > 0 ? '+' : ''}${ch.toStringAsFixed(1)} ${s.kgShort}', style: AppTheme.head(24, color: ch == null || ch == 0 ? AppColors.text : (ch < 0 ? AppColors.success : AppColors.warning)))),
            ]),
          ]),
        ),
      ),
    ]),
    );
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
    return AppCard(
      padding: const EdgeInsets.fromLTRB(8, 18, 18, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(left: 12), child: Text(s.weightTitle, style: AppTheme.head(17))),
        const SizedBox(height: 14),
        if (items.isEmpty)
          SizedBox(height: 150, child: Center(child: Text(s.chartEmpty, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary))))
        else
          SizedBox(height: 210, child: _chart(S.of(context).kgShort, items)),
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
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: step, getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.border, strokeWidth: 0.8)),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 38, interval: step, getTitlesWidget: (v, m) => Text(v.toStringAsFixed(0), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)))),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: math.max(1.0, (maxX / 3).ceilToDouble()),
              getTitlesWidget: (v, m) => (v != m.max && m.max - v < m.appliedInterval * 0.6) ? const SizedBox() : Padding(padding: const EdgeInsets.only(top: 6), child: Text(Fmt.dayMonthShort(first.add(Duration(days: v.toInt())), lang), style: const TextStyle(color: AppColors.textSecondary, fontSize: 10.5))),
            ),
          ),
        ),
        extraLinesData: target == null
            ? null
            : ExtraLinesData(horizontalLines: [HorizontalLine(y: target, color: AppColors.gold, strokeWidth: 1.6, dashArray: [6, 5], label: HorizontalLineLabel(show: true, alignment: Alignment.topRight, style: const TextStyle(color: AppColors.gold, fontSize: 11, fontWeight: FontWeight.w700), labelResolver: (_) => '${Fmt.weight(target)} $kg'))]),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => AppColors.cardHigh,
            getTooltipItems: (spots) => [for (final sp in spots) LineTooltipItem('${Fmt.weight(sp.y)} kg\n${Fmt.dayMonthShort(first.add(Duration(days: sp.x.toInt())), lang)}', const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.25,
            barWidth: 3.5,
            color: AppColors.primary,
            dotData: FlDotData(show: true, getDotPainter: (_, _, _, _) => FlDotCirclePainter(radius: 4, color: AppColors.bg, strokeColor: AppColors.primary, strokeWidth: 2.5)),
            belowBarData: BarAreaData(show: true, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.primary.withValues(alpha: 0.32), AppColors.primary.withValues(alpha: 0)])),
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
      return AppCard(
        onTap: onEdit,
        child: Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.gold.withValues(alpha: 0.15)), child: const Icon(Icons.flag_rounded, color: AppColors.gold)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.goalTitle, style: AppTheme.head(16)), const SizedBox(height: 3), Text(s.noGoal, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.35))])),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
        ]),
      );
    }
    final start = c.startWeight ?? cur ?? target;
    final totalSpan = (start - target).abs();
    final done = cur == null || totalSpan == 0 ? 0.0 : ((start - cur).abs() / totalSpan).clamp(0.0, 1.0);
    final left = cur == null ? null : (cur - target);
    final reached = left != null && ((start >= target && left <= 0) || (start < target && left >= 0));
    final days = w.targetDate == null ? null : parseDate(w.targetDate!).difference(almatyToday()).inDays;
    return AppCard(
      padding: const EdgeInsets.all(18),
      borderColor: AppColors.gold.withValues(alpha: 0.4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.flag_rounded, color: AppColors.gold),
          const SizedBox(width: 10),
          Expanded(child: Text(s.goalTitle, style: AppTheme.head(17))),
          GestureDetector(onTap: onEdit, child: Text(s.editGoal, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('${Fmt.weight(target)} ${s.kgShort}', style: AppTheme.head(30, color: AppColors.gold)),
          const SizedBox(width: 10),
          if (w.weightClass != null && w.weightClass!.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 4), child: StatusPill(w.weightClass!, color: AppColors.gold)),
        ]),
        const SizedBox(height: 14),
        ThinProgress(value: reached ? 1 : done),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text(reached ? s.goalReached : (left == null ? '' : s.goalLeft(left.abs().toStringAsFixed(1))), style: TextStyle(fontWeight: FontWeight.w800, color: reached ? AppColors.success : AppColors.text))),
          if (days != null && days >= 0) Text(s.goalDaysLeft(days), style: const TextStyle(color: AppColors.textSecondary)),
        ]),
        if (c.warning != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.warning), const SizedBox(width: 8), Expanded(child: Text(c.warning!, style: const TextStyle(color: AppColors.warning, fontSize: 13, height: 1.35)))]),
          ),
        ],
        const SizedBox(height: 12),
        Text(s.goalDisclaimer, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.4)),
      ]),
    );
  }
}

class _Measurements extends StatelessWidget {
  final Map<String, double> m;
  const _Measurements({required this.m});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final labels = {'chest': s.chest, 'waist': s.waist, 'hips': s.hips};
    return Row(children: [
      for (final k in ['chest', 'waist', 'hips'])
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: AppCard(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(children: [
                Text(m[k] == null ? '—' : Fmt.weight(m[k]!), style: AppTheme.head(22)),
                const SizedBox(height: 3),
                Text(labels[k]!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ]),
            ),
          ),
        ),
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
        const Icon(Icons.lock_rounded, size: 14, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(child: Text(s.photoPrivate, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5))),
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
                child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.memory(p.bytes, width: 82, height: 82, fit: BoxFit.cover)),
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
          decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(AppSizes.radius), border: Border.all(color: AppColors.border)),
          child: Stack(fit: StackFit.expand, children: [
            if (p != null) Image.memory(p.bytes, fit: BoxFit.cover)
            else Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(width: 52, height: 52, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.cardHigh), child: const Icon(Icons.add_a_photo_rounded, color: AppColors.textSecondary)),
              const SizedBox(height: 10),
              Text(s.addPhoto, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            ]),
            Positioned(left: 10, top: 10, child: StatusPill(label, color: kind == 'before' ? AppColors.textSecondary : AppColors.success)),
            if (p != null) Positioned(right: 8, bottom: 8, child: RoundButton(icon: Icons.add_a_photo_rounded, size: 36, color: Colors.black54, onTap: () => _add(context, kind))),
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
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_rounded), title: Text(s.fromCamera), onTap: () => Navigator.pop(ctx, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_rounded), title: Text(s.fromGallery), onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
          const SizedBox(height: 10),
        ]),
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
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: GestureDetector(onTap: () => Navigator.pop(context), child: InteractiveViewer(child: Image.memory(p.bytes, fit: BoxFit.contain))),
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
        NumberStepper(label: s.weightKgLabel, value: _weight, min: 20, max: 300, step: 0.1, decimals: 1, suffix: 'kg', onChanged: (v) => setState(() => _weight = double.parse(v.toStringAsFixed(1)))),
        const SizedBox(height: 16),
        Text(s.measurements, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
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
        NumberStepper(label: s.targetWeight, value: _target, min: 20, max: 300, step: 0.5, decimals: 1, suffix: 'kg', onChanged: (v) => setState(() => _target = v.toDouble())),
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
