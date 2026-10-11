import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../motion.dart';

/// Огонёк стрика: пульсирует, когда стрик живой. Палитра warm → hot (без лайма: лайм — акцент интерфейса, не огня).
/// В наборе Iconsax нет «огня», поэтому рисуем силуэт сами — так он ещё и не зависит от шрифта иконок.
class StreakFlame extends StatefulWidget {
  final int value;
  final double size;
  final bool active;
  const StreakFlame({super.key, required this.value, this.size = 44, this.active = true});

  @override
  State<StreakFlame> createState() => _StreakFlameState();
}

class _StreakFlameState extends State<StreakFlame> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(StreakFlame old) {
    super.didUpdateWidget(old);
    _sync();
  }

  /// Пульсирует только живой огонёк и только без «уменьшить движение»: погасший стрик не тратит кадры.
  void _sync() {
    final animate = widget.active && widget.value > 0 && !reduceMotion(context);
    if (animate && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!animate && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alive = widget.active && widget.value > 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) {
            final t = alive ? Curves.easeInOut.transform(_c.value) : 0.0;
            return Transform.scale(
              scale: 1 + 0.1 * t,
              alignment: Alignment.bottomCenter,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                ),
                child: SizedBox(width: widget.size * 0.72, height: widget.size, child: CustomPaint(painter: _FlamePainter(alive))),
              ),
            );
          },
        )),
        const SizedBox(width: 6),
        AnimatedSwitcher(
          duration: motionDuration(context, const Duration(milliseconds: 400)),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: c)),
          child: Text('${widget.value}', key: ValueKey(widget.value), style: AppTheme.display(widget.size * 0.85)),
        ),
      ],
    );
  }
}

class _FlamePainter extends CustomPainter {
  final bool alive;
  _FlamePainter(this.alive);

  Path _flame(Size s, double k) {
    // k < 1 — внутренний язычок, прижатый к низу
    final w = s.width * k, h = s.height * k;
    final ox = (s.width - w) / 2, oy = s.height - h;
    Offset p(double x, double y) => Offset(ox + x * w, oy + y * h);
    return Path()
      ..moveTo(p(0.5, 0).dx, p(0.5, 0).dy)
      ..cubicTo(p(0.58, 0.22).dx, p(0.58, 0.22).dy, p(1.0, 0.4).dx, p(1.0, 0.4).dy, p(0.96, 0.68).dx, p(0.96, 0.68).dy)
      ..cubicTo(p(0.92, 0.9).dx, p(0.92, 0.9).dy, p(0.72, 1.0).dx, p(0.72, 1.0).dy, p(0.5, 1.0).dx, p(0.5, 1.0).dy)
      ..cubicTo(p(0.26, 1.0).dx, p(0.26, 1.0).dy, p(0.04, 0.9).dx, p(0.04, 0.9).dy, p(0.04, 0.64).dx, p(0.04, 0.64).dy)
      ..cubicTo(p(0.04, 0.46).dx, p(0.04, 0.46).dy, p(0.2, 0.36).dx, p(0.2, 0.36).dy, p(0.26, 0.16).dx, p(0.26, 0.16).dy)
      ..cubicTo(p(0.36, 0.22).dx, p(0.36, 0.22).dy, p(0.44, 0.1).dx, p(0.44, 0.1).dy, p(0.5, 0).dx, p(0.5, 0).dy)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outer = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: alive ? const [AppColors.hot, AppColors.warm] : const [AppColors.text3, AppColors.text3],
      ).createShader(rect);
    canvas.drawPath(_flame(size, 1), outer);
    if (alive) {
      canvas.drawPath(_flame(size, 0.5), Paint()..color = Colors.white.withValues(alpha: 0.85));
    }
  }

  @override
  bool shouldRepaint(covariant _FlamePainter old) => old.alive != alive;
}
