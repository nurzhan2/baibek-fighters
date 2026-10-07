import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_sizes.dart';
import '../theme/app_theme.dart';

/// «Живая» нажимаемая обёртка: лёгкое сжатие и haptic (ТЗ, раздел 2).
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  final BorderRadius? radius;

  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.95, this.haptic = true, this.radius});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.lightImpact();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.mediumImpact();
              widget.onLongPress!();
            },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Круглая кнопка с иконкой.
class RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color? color;
  final Color iconColor;
  final bool glow;
  final String? tooltip;
  final Widget? badge;

  const RoundButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 48,
    this.color,
    this.iconColor = AppColors.text,
    this.glow = false,
    this.tooltip,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final bg = color ?? AppColors.card;
    final btn = Pressable(
      onTap: onTap,
      scale: 0.88,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: color == null ? Border.all(color: AppColors.border) : null,
          boxShadow: glow ? [BoxShadow(color: bg.withValues(alpha: 0.55), blurRadius: 22, spreadRadius: 1)] : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [Icon(icon, color: iconColor, size: size * 0.46), if (badge != null) Positioned(top: size * 0.12, right: size * 0.12, child: badge!)],
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

/// Основная кнопка: красная, скруглённая, с индикатором загрузки.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final IconData? icon;
  final bool outlined;
  final Color? color;
  final double height;

  const PrimaryButton({super.key, required this.label, this.onTap, this.loading = false, this.icon, this.outlined = false, this.color, this.height = 56});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !loading;
    final base = color ?? AppColors.primary;
    return Pressable(
      onTap: enabled ? onTap : null,
      scale: 0.97,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onTap == null && !loading ? 0.45 : 1,
        child: Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: outlined ? null : LinearGradient(colors: [base, Color.lerp(base, Colors.black, 0.25)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(height / 2),
            border: outlined ? Border.all(color: AppColors.border, width: 1.5) : null,
            boxShadow: outlined ? null : [BoxShadow(color: base.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
          ),
          alignment: Alignment.center,
          child: loading
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[Icon(icon, size: 20, color: Colors.white), const SizedBox(width: 8)],
                    Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.head(15, w: FontWeight.w700))),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Карточка с закруглением 22.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final double radius;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.color,
    this.gradient,
    this.borderColor,
    this.radius = AppSizes.radius,
  });

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? AppColors.card) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? AppColors.border.withValues(alpha: 0.6)),
      ),
      child: child,
    );
    return onTap == null ? box : Pressable(onTap: onTap, scale: 0.98, child: box);
  }
}
