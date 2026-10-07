import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Огонёк стрика: пульсирует, когда стрик живой.
class StreakFlame extends StatefulWidget {
  final int value;
  final double size;
  final bool active;
  const StreakFlame({super.key, required this.value, this.size = 44, this.active = true});

  @override
  State<StreakFlame> createState() => _StreakFlameState();
}

class _StreakFlameState extends State<StreakFlame> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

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
        AnimatedBuilder(
          animation: _c,
          builder: (_, _) {
            final t = alive ? Curves.easeInOut.transform(_c.value) : 0.0;
            return Transform.scale(
              scale: 1 + 0.12 * t,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: alive ? [BoxShadow(color: AppColors.flame.withValues(alpha: 0.25 + 0.3 * t), blurRadius: 18 + 10 * t)] : null,
                ),
                child: ShaderMask(
                  shaderCallback: (r) => LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: alive ? [AppColors.primary, AppColors.flame, AppColors.gold] : [AppColors.textSecondary, AppColors.textSecondary],
                  ).createShader(r),
                  child: Icon(Icons.local_fire_department_rounded, size: widget.size, color: Colors.white),
                ),
              ),
            );
          },
        ),
        const SizedBox(width: 4),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: c)),
          child: Text('${widget.value}', key: ValueKey(widget.value), style: AppTheme.head(widget.size * 0.62)),
        ),
      ],
    );
  }
}
