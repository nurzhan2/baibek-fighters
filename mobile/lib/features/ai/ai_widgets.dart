import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pressable.dart';
import '../../data/api_client.dart';
import '../../l10n/app_localizations.dart';

String mealLabel(S s, String meal) => switch (meal) {
      'breakfast' => s.mealBreakfast,
      'lunch' => s.mealLunch,
      'dinner' => s.mealDinner,
      _ => s.mealSnack,
    };

IconData mealIcon(String meal) => switch (meal) {
      'breakfast' => Iconsax.coffee_copy,
      'lunch' => Iconsax.menu_board_copy,
      'dinner' => Iconsax.cup_copy,
      _ => Iconsax.cake_copy,
    };

/// Цвет кольца: до нормы — лайм, у нормы — зелёный, с перебором — тёплый.
Color ringColor(int eaten, int norm) {
  if (norm <= 0) return AppColors.lime;
  final r = eaten / norm;
  if (r > 1.05) return AppColors.warm;
  if (r >= 0.9) return AppColors.success;
  return AppColors.lime;
}

/// Кольцо калорий (используется компактной карточкой на главной): заливка = съедено / норма.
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
                ? Text(formatNum(eaten), style: AppTheme.display(size * 0.3))
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(formatNum(eaten), style: AppTheme.display(size * 0.26)),
                    Text(norm > 0 ? '/ ${formatNum(norm)} ${s.aiKcalUnit}' : s.aiKcalUnit, style: AppTheme.caption),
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
      ..color = AppColors.surface3;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (progress <= 0) return;
    final fill = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, fill);
  }

  @override
  bool shouldRepaint(_CaloriePainter old) => old.progress != progress || old.color != color;
}

/// Мини-карточка макронутриента (жиры / углеводы): подпись, «съедено / норма».
class MacroMini extends StatelessWidget {
  final String label;
  final double value;
  final int target;
  final String unit;
  const MacroMini({super.key, required this.label, required this.value, required this.target, required this.unit});

  @override
  Widget build(BuildContext context) {
    final f = target <= 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppTheme.caption.copyWith(fontSize: 14)),
        const SizedBox(height: 4),
        Text(target > 0 ? '${value.round()} / $target $unit' : '${value.round()} $unit', style: AppTheme.title(16, w: FontWeight.w500)),
        const SizedBox(height: 10),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: f),
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Stack(children: [
              Container(height: 4, color: AppColors.surface3),
              FractionallySizedBox(widthFactor: v, child: Container(height: 4, color: AppColors.lime)),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Пометка «ИИ может ошибаться / не заменяет врача» — показывается на каждом экране помощника.
class AiDisclaimer extends StatelessWidget {
  final String text;
  const AiDisclaimer({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // дисклеймер «не заменяет врача» — важный текст: text2, а не text3 (контраст на тёмном фоне)
      const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Iconsax.info_circle_copy, size: 14, color: AppColors.text2)),
      const SizedBox(width: 6),
      Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(color: AppColors.text2, fontSize: 12))),
    ]);
  }
}

/// Чип выбора (приём пищи): выбран — лайм-градиент и чёрный текст, иначе surface3.
class PickChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  const PickChip({super.key, required this.label, required this.selected, required this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onLime : AppColors.text;
    return Pressable(
      onTap: onTap,
      scale: 0.95,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        height: AppSizes.chip,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          gradient: selected ? AppColors.limeGrad : null,
          color: selected ? null : AppColors.surface3,
          borderRadius: BorderRadius.circular(AppSizes.rField),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: fg), const SizedBox(width: 6)],
          Text(label, style: AppTheme.title(15, color: fg)),
        ]),
      ),
    );
  }
}

/// Страница управления подписками в магазине: отмена и смена тарифа делаются только там.
String manageSubscriptionUrl() => defaultTargetPlatform == TargetPlatform.iOS
    ? 'https://apps.apple.com/account/subscriptions'
    : 'https://play.google.com/store/account/subscriptions';

void openPaywall(BuildContext context) => context.push('/ai/paywall');

/// Ошибка платного действия ИИ: нет подписки (402) — ведём на пейволл, остальное — понятный тост.
void showAiError(BuildContext context, Object e) {
  if (e is ApiException && e.code == 'ai_subscription_required') {
    openPaywall(context);
    return;
  }
  showError(context, e);
}
