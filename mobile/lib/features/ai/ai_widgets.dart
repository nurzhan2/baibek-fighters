import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

String mealLabel(S s, String meal) => switch (meal) {
      'breakfast' => s.mealBreakfast,
      'lunch' => s.mealLunch,
      'dinner' => s.mealDinner,
      _ => s.mealSnack,
    };

IconData mealIcon(String meal) => switch (meal) {
      'breakfast' => Icons.free_breakfast_rounded,
      'lunch' => Icons.lunch_dining_rounded,
      'dinner' => Icons.dinner_dining_rounded,
      _ => Icons.cookie_rounded,
    };

/// Цвет кольца: до нормы — красный бренд, у нормы — зелёный, с перебором — оранжевый.
Color ringColor(int eaten, int norm) {
  if (norm <= 0) return AppColors.primary;
  final r = eaten / norm;
  if (r > 1.05) return AppColors.warning;
  if (r >= 0.9) return AppColors.success;
  return AppColors.primary;
}

/// Кольцо калорий: заливка = съедено / норма, внутри — число и подпись.
class CalorieRing extends StatelessWidget {
  final int eaten;
  final int norm;
  final double size;
  final double stroke;
  final bool compact;
  const CalorieRing({super.key, required this.eaten, required this.norm, this.size = 168, this.stroke = 14, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final color = ringColor(eaten, norm);
    final target = norm <= 0 ? 0.0 : (eaten / norm).clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _CaloriePainter(progress: v, stroke: stroke, color: color),
          child: Center(
            child: compact
                ? Text(formatNum(eaten), style: AppTheme.head(size * 0.26))
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(formatNum(eaten), style: AppTheme.head(size * 0.22)),
                    Text(norm > 0 ? '/ ${formatNum(norm)} ${s.aiKcalUnit}' : s.aiKcalUnit, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, fontWeight: FontWeight.w600)),
                  ]),
          ),
        ),
      ),
    );
  }
}

class _CaloriePainter extends CustomPainter {
  final double progress;
  final double stroke;
  final Color color;
  _CaloriePainter({required this.progress, required this.stroke, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.border.withValues(alpha: 0.7);
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (progress <= 0) return;
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke + 6
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10)
      ..color = color.withValues(alpha: 0.35);
    final fill = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 3 * math.pi / 2,
        colors: [Color.lerp(color, Colors.black, 0.35)!, color],
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, glow);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, fill);
  }

  @override
  bool shouldRepaint(_CaloriePainter old) => old.progress != progress || old.color != color;
}

/// Полоска БЖУ: «Белки 83 / 144 г».
class MacroBar extends StatelessWidget {
  final String label;
  final double value;
  final int target;
  final Color color;
  const MacroBar({super.key, required this.label, required this.value, required this.target, required this.color});

  @override
  Widget build(BuildContext context) {
    final f = target <= 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: f),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(children: [
            Container(height: 6, color: AppColors.border),
            FractionallySizedBox(widthFactor: v, child: Container(height: 6, color: color)),
          ]),
        ),
      ),
      const SizedBox(height: 6),
      Text(target > 0 ? '${value.round()} / $target' : '${value.round()}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
    ]);
  }
}

/// Пометка «ИИ может ошибаться / не заменяет врача» — показывается на каждом экране помощника.
class AiDisclaimer extends StatelessWidget {
  final String text;
  const AiDisclaimer({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.info_outline_rounded, size: 14, color: AppColors.textSecondary)),
      const SizedBox(width: 6),
      Expanded(child: Text(text, style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5, height: 1.35))),
    ]);
  }
}

/// Чип-«таблетка» выбора (приём пищи, день плана). Подпись выбранного — белая: на красной подложке иначе не читается.
class PickChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  const PickChip({super.key, required this.label, required this.selected, required this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      labelStyle: TextStyle(color: selected ? Colors.white : AppColors.text, fontWeight: FontWeight.w700),
      selectedColor: AppColors.primary.withValues(alpha: 0.45),
      backgroundColor: AppColors.cardHigh,
      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
      showCheckmark: false,
      avatar: icon == null ? null : Icon(icon, size: 16, color: selected ? Colors.white : AppColors.textSecondary),
    );
  }
}
