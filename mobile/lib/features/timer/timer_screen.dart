import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/round_timer.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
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
        TimerPhase.work => AppColors.primary,
        TimerPhase.rest => AppColors.success,
        TimerPhase.prepare => AppColors.gold,
        TimerPhase.done => AppColors.gold,
        TimerPhase.idle => AppColors.textSecondary,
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
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(s.timerTitle), backgroundColor: Colors.transparent),
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -0.35), radius: 1.0, colors: [color.withValues(alpha: e.running ? 0.28 : 0.12), AppColors.bg])),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 30),
            children: [
              SizedBox(
                height: 42,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: presets.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final p = presets[i];
                    final sel = t.config.name == p.name;
                    return Pressable(
                      onTap: () => t.select(p),
                      scale: 0.94,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                        decoration: BoxDecoration(color: sel ? AppColors.primary : AppColors.card, borderRadius: BorderRadius.circular(24), border: Border.all(color: sel ? AppColors.primary : AppColors.border)),
                        child: Text(_presetLabel(s, p.name), style: TextStyle(fontWeight: FontWeight.w700, color: sel ? Colors.white : AppColors.textSecondary)),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 26),
              Center(
                child: SizedBox(
                  width: 300,
                  height: 300,
                  child: Stack(alignment: Alignment.center, children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: (idle || e.phase == TimerPhase.done) ? 0 : e.phaseProgress),
                      duration: const Duration(milliseconds: 950),
                      curve: Curves.linear,
                      builder: (_, v, _) => CustomPaint(size: const Size(300, 300), painter: _TimerRingPainter(v, color)),
                    ),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_phaseLabel(s, e.phase).toUpperCase(), style: TextStyle(color: color, fontWeight: FontWeight.w900, letterSpacing: 2.5, fontSize: 14)),
                      const SizedBox(height: 4),
                      Text(Fmt.mmss(e.phase == TimerPhase.done ? 0 : shown), style: AppTheme.head(66).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                      const SizedBox(height: 4),
                      Text(
                        idle ? s.timerTotal(Fmt.mmss(t.config.totalSeconds)) : (e.phase == TimerPhase.done ? '' : s.roundOfTotal(e.round.toString(), t.config.rounds.toString())),
                        style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                      ),
                    ]),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 1; i <= t.config.rounds && t.config.rounds <= 14; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: e.round == i && e.phase == TimerPhase.work ? 26 : 10,
                    height: 10,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: i < e.round || e.phase == TimerPhase.done ? AppColors.primary : (i == e.round && e.phase != TimerPhase.idle ? color : AppColors.border)),
                  ),
              ]),
              const SizedBox(height: 28),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                RoundButton(icon: Icons.restart_alt_rounded, size: 58, onTap: idle ? null : t.reset, tooltip: s.timerReset),
                const SizedBox(width: 26),
                Pressable(
                  onTap: t.toggle,
                  scale: 0.9,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight), boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.5), blurRadius: 30, spreadRadius: 1)]),
                    child: Icon(e.running ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 54),
                  ),
                ),
                const SizedBox(width: 26),
                RoundButton(icon: Icons.skip_next_rounded, size: 58, onTap: (idle || e.phase == TimerPhase.done) ? null : t.skip),
              ]),
              const SizedBox(height: 30),
              if (t.config.name == 'custom' && idle) _CustomEditor(t: t),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(children: [
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(s.timerSound, style: const TextStyle(fontWeight: FontWeight.w700)), value: t.soundOn, onChanged: (v) => t.setFlags(sound: v)),
                  const Divider(height: 1),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(s.timerVibration, style: const TextStyle(fontWeight: FontWeight.w700)), value: t.vibration, onChanged: (v) => t.setFlags(vibrate: v)),
                ]),
              ),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.screen_lock_portrait_rounded, size: 14, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(s.timerKeepScreen, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ]),
            ],
          ),
        ),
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
    const stroke = 16.0;
    final rect = Offset(stroke, stroke) & Size(size.width - stroke * 2, size.height - stroke * 2);
    canvas.drawArc(rect, 0, math.pi * 2, false, Paint()..style = PaintingStyle.stroke..strokeWidth = stroke..color = AppColors.border.withValues(alpha: 0.6));
    // кольцо «убывает» по ходу фазы: остаток времени = незакрашенная часть
    final remaining = 1 - progress;
    if (remaining <= 0) return;
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke + 8
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12)
      ..color = color.withValues(alpha: 0.4);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * remaining, false, glow);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * remaining, false, arc);
  }

  @override
  bool shouldRepaint(_TimerRingPainter old) => old.progress != progress || old.color != color;
}
