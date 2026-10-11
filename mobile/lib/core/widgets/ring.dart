import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../motion.dart';

/// Кольцо абонемента: сегменты по числу посещений, заливается с анимацией (ТЗ 4.2).
class MembershipRing extends StatelessWidget {
  final int used;
  final int? total; // null = безлимит
  final double size;
  final double stroke;
  final Widget? child;
  final Color color;
  final Duration duration;

  MembershipRing({
    super.key,
    required this.used,
    required this.total,
    this.size = 150,
    this.stroke = 12,
    this.child,
    Color? color,
    this.duration = const Duration(milliseconds: 1100),
  }) : color = color ?? AppColors.primary;

  @override
  Widget build(BuildContext context) {
    final target = total == null ? 1.0 : (total == 0 ? 0.0 : (used / total!).clamp(0.0, 1.0));
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: motionDuration(context, duration),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(progress: v, segments: (total != null && total! <= 30 && total! > 0) ? total! : 0, stroke: stroke, color: color),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final int segments;
  final double stroke;
  final Color color;
  _RingPainter({required this.progress, required this.segments, required this.stroke, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.surface3;
    final fill = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 3 * math.pi / 2,
        colors: [color.withValues(alpha: 0.75), color, color],
        transform: const GradientRotation(0),
      ).createShader(rect);
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke + 6
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10)
      ..color = color.withValues(alpha: 0.22);

    if (segments <= 1) {
      canvas.drawArc(rect, 0, math.pi * 2, false, track);
      if (progress > 0) {
        canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, glow);
        canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, fill);
      }
      return;
    }

    final gap = math.pi * 2 * 0.012 + stroke / (rect.width / 2) * 0.55;
    final seg = (math.pi * 2) / segments;
    final sweep = seg - gap;
    final filled = progress * segments;
    for (var i = 0; i < segments; i++) {
      final start = -math.pi / 2 + i * seg + gap / 2;
      canvas.drawArc(rect, start, sweep, false, track);
      final f = (filled - i).clamp(0.0, 1.0);
      if (f > 0) {
        canvas.drawArc(rect, start, sweep * f, false, glow);
        canvas.drawArc(rect, start, sweep * f, false, fill);
      }
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.segments != segments || old.color != color;
}

/// Тонкий линейный индикатор прогресса (цель, ачивки).
class ThinProgress extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  const ThinProgress({super.key, required this.value, Color? color, this.height = 8}) : color = color ?? AppColors.gold;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0, 1)),
      duration: motionDuration(context, const Duration(milliseconds: 900)),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Stack(children: [
          Container(height: height, color: AppColors.surface3),
          FractionallySizedBox(widthFactor: v, child: Container(height: height, decoration: BoxDecoration(color: color))),
        ]),
      ),
    );
  }
}
