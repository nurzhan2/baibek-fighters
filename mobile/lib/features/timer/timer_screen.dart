import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/round_timer.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import 'timer_sounds.dart';

/// Таймер раундов (ТЗ 4.8): пресеты, гонг, «10 секунд», вибрация, экран не гаснет, работает офлайн.
class TimerScreen extends StatelessWidget {
  const TimerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => RoundTimerController(sounds: AudioTimerSounds())..loadCustom(),
      child: const _TimerView(),
    );
  }
}

class _TimerView extends StatelessWidget {
  const _TimerView();

  Color _phaseColor(TimerPhase p) => switch (p) {
        TimerPhase.work => AppColors.lime,
        TimerPhase.rest => AppColors.warm,
        TimerPhase.prepare => AppColors.warm,
        TimerPhase.done => AppColors.lime,
        TimerPhase.idle => AppColors.text2,
      };

  String _phaseLabel(S s, TimerPhase p) => switch (p) {
        TimerPhase.work => s.timerWork,
        TimerPhase.rest => s.timerRest,
        TimerPhase.prepare => s.timerReady,
        TimerPhase.done => s.timerFinished,
        TimerPhase.idle => s.timerReady,
      };

  String _presetLabel(S s, String name) => switch (name) {
        'box' => s.presetBox,
        'mma' => s.presetMma,
        'sparring' => s.presetSparring,
        'tabata' => s.presetTabata,
        _ => s.presetCustom,
      };

  @override
  Widget build(BuildContext context) {
    final t = context.watch<RoundTimerController>();
    final s = S.of(context);
    final e = t.engine;
    final color = _phaseColor(e.phase);
    final idle = e.phase == TimerPhase.idle;
    final shown = idle ? t.config.work : e.remaining;
    final presets = [...TimerConfig.presets, t.custom];

    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          AppHeader(s.timerTitle),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 30),
              children: [
                FilterChips<String>(
                  items: [for (final p in presets) (p.name, _presetLabel(s, p.name))],
                  selected: t.config.name,
                  onChanged: (name) => t.select(presets.firstWhere((p) => p.name == name)),
                ),
                const SizedBox(height: 22),
                Center(
                  child: SizedBox(
                    width: 320,
                    height: 320,
                    child: Stack(alignment: Alignment.center, children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: (idle || e.phase == TimerPhase.done) ? 0 : e.phaseProgress),
                        duration: const Duration(milliseconds: 950),
                        curve: Curves.linear,
                        builder: (_, v, _) => CustomPaint(size: const Size(320, 320), painter: _TimerRingPainter(v, color)),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 36),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_phaseLabel(s, e.phase), textAlign: TextAlign.center, style: AppTheme.title(16, color: color, w: FontWeight.w500)),
                          const SizedBox(height: 4),
                          // огромные цифры; FittedBox страхует узкие экраны и «00:00» не переносится
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(Fmt.mmss(e.phase == TimerPhase.done ? 0 : shown), style: AppTheme.display(96, height: 1).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            idle ? s.timerTotal(Fmt.mmss(t.config.totalSeconds)) : (e.phase == TimerPhase.done ? '' : s.roundOfTotal(e.round.toString(), t.config.rounds.toString())),
                            style: AppTheme.caption.copyWith(fontSize: 14),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 1; i <= t.config.rounds && t.config.rounds <= 14; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: e.round == i && e.phase == TimerPhase.work ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), color: i < e.round || e.phase == TimerPhase.done ? AppColors.lime : (i == e.round && e.phase != TimerPhase.idle ? color : AppColors.text3)),
                    ),
                ]),
                const SizedBox(height: 28),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Opacity(opacity: idle ? 0.4 : 1, child: RoundButton(icon: Iconsax.refresh_copy, size: 72, color: AppColors.surface2, onTap: idle ? null : t.reset, tooltip: s.timerReset)),
                  const SizedBox(width: 24),
                  RoundButton(icon: e.running ? Iconsax.pause_copy : Iconsax.play_copy, size: 72, color: AppColors.lime, glow: true, onTap: t.toggle, tooltip: e.running ? s.timerPause : (idle ? s.timerStart : s.timerResume)),
                  const SizedBox(width: 24),
                  Opacity(opacity: (idle || e.phase == TimerPhase.done) ? 0.4 : 1, child: RoundButton(icon: Iconsax.next_copy, size: 72, color: AppColors.surface2, onTap: (idle || e.phase == TimerPhase.done) ? null : t.skip, tooltip: s.skip)),
                ]),
                const SizedBox(height: 30),
                if (t.config.name == 'custom' && idle) Padding(padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad), child: _CustomEditor(t: t)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                  child: Column(children: [
                    ListRow(height: 64, icon: Iconsax.volume_high_copy, title: s.timerSound, onTap: () => t.setFlags(sound: !t.soundOn), trailing: Switch(value: t.soundOn, onChanged: (v) => t.setFlags(sound: v))),
                    const SizedBox(height: 8),
                    ListRow(height: 64, icon: Iconsax.mobile_copy, title: s.timerVibration, onTap: () => t.setFlags(vibrate: !t.vibration), trailing: Switch(value: t.vibration, onChanged: (v) => t.setFlags(vibrate: v))),
                  ]),
                ),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Iconsax.mobile_copy, size: 14, color: AppColors.text3),
                  const SizedBox(width: 6),
                  Flexible(child: Text(s.timerKeepScreen, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 12, color: AppColors.text3))),
                ]),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _CustomEditor extends StatelessWidget {
  final RoundTimerController t;
  const _CustomEditor({required this.t});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = t.custom;
    Widget stepper(String label, int value, int min, int max, int step, ValueChanged<int> on) =>
        Padding(padding: const EdgeInsets.only(bottom: 10), child: NumberStepper(label: label, value: value, min: min, max: max, step: step, suffix: label == s.timerRounds ? '' : s.secShort, onChanged: (v) => on(v.toInt())));
    return Column(children: [
      stepper(s.timerPrepare, c.prepare, 0, 60, 5, (v) => t.updateCustom(prepare: v)),
      stepper(s.timerWork, c.work, 10, 900, 10, (v) => t.updateCustom(work: v)),
      stepper(s.timerRest, c.rest, 0, 300, 5, (v) => t.updateCustom(rest: v)),
      stepper(s.timerRounds, c.rounds, 1, 20, 1, (v) => t.updateCustom(rounds: v)),
      const SizedBox(height: 6),
    ]);
  }
}

class _TimerRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  _TimerRingPainter(this.progress, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Offset(stroke, stroke) & Size(size.width - stroke * 2, size.height - stroke * 2);
    canvas.drawArc(rect, 0, math.pi * 2, false, Paint()..style = PaintingStyle.stroke..strokeWidth = stroke..color = AppColors.surface2);
    // кольцо «убывает» по ходу фазы: остаток времени = незакрашенная часть
    final remaining = 1 - progress;
    if (remaining <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * remaining, false, arc);
  }

  @override
  bool shouldRepaint(_TimerRingPainter old) => old.progress != progress || old.color != color;
}
