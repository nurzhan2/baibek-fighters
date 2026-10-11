import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_sizes.dart';
import '../theme/app_theme.dart';
import '../motion.dart';

/// «Живая» нажимаемая обёртка: лёгкое сжатие и haptic (ТЗ, раздел 2).
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  final BorderRadius? radius;

  /// Подпись для скринридера у кнопок без текста (иконка-кнопка).
  final String? semanticLabel;

  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.95, this.haptic = true, this.radius, this.semanticLabel});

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
    // роль «кнопка» для TalkBack/VoiceOver; у иконок-кнопок — ещё и подпись
    return Semantics(
      button: widget.onTap != null,
      enabled: enabled,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.semanticLabel != null ? widget.onTap : null,
      child: GestureDetector(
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
        // «уменьшить движение» — без сжатия, только хаптика
        scale: _down && !reduceMotion(context) ? widget.scale : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
      ),
    );
  }
}

/// Круглая кнопка с иконкой (surface2, без обводки).
class RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color? color;
  final Color? iconColor;
  final bool glow;
  final String? tooltip;
  final Widget? badge;

  const RoundButton({super.key, required this.icon, this.onTap, this.size = 44, this.color, this.iconColor, this.glow = false, this.tooltip, this.badge});

  @override
  Widget build(BuildContext context) {
    final bg = color ?? AppColors.surface2;
    // на лайме иконка всегда чёрная
    final fg = iconColor ?? (color == AppColors.lime ? AppColors.onLime : AppColors.text);
    final btn = Pressable(
      onTap: onTap,
      scale: 0.9,
      semanticLabel: tooltip,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
        ),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [Icon(icon, color: fg, size: size * 0.46), if (badge != null) Positioned(top: size * 0.12, right: size * 0.12, child: badge!)],
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

/// CTA: на всю ширину, h56, r12, лайм-градиент и тёмная внутренняя обводка, текст onLime (STYLE_GUIDE §5).
/// `outlined: true` — вторичная кнопка (surface3, белый текст). `color` — сплошная заливка нестандартным цветом.
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final IconData? icon;
  final bool outlined;
  final Color? color;
  final double height;

  const PrimaryButton({super.key, required this.label, this.onTap, this.loading = false, this.icon, this.outlined = false, this.color, this.height = AppSizes.cta});

  @override
  Widget build(BuildContext context) {
    if (outlined) return SecondaryButton(label: label, onTap: loading ? null : onTap, icon: icon, height: height);
    final enabled = onTap != null && !loading;
    final solid = color;
    final fg = solid == null ? AppColors.onLime : Colors.white;
    return Pressable(
      onTap: enabled ? onTap : null,
      scale: 0.97,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onTap == null && !loading ? 0.5 : 1,
        child: Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: solid == null ? AppColors.limeGrad : null,
            color: solid,
            borderRadius: BorderRadius.circular(AppSizes.rField),
            border: solid == null ? Border.all(color: AppColors.limeStroke, width: 1.5) : null,
          ),
          alignment: Alignment.center,
          child: loading
              ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 8)],
                  Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(17, color: fg, w: FontWeight.w500))),
                ]),
        ),
      ),
    );
  }
}

/// Вторичная кнопка: surface3, белый текст, без обводки.
class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color textColor;
  final double height;
  final double radius;

  const SecondaryButton({super.key, required this.label, this.onTap, this.icon, this.textColor = AppColors.text, this.height = AppSizes.cta, this.radius = AppSizes.rField});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onTap == null ? 0.45 : 1,
        child: Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(color: AppColors.secondaryBtn, borderRadius: BorderRadius.circular(radius), border: Border.all(color: const Color(0x14FFFFFF))),
          alignment: Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 20, color: textColor), const SizedBox(width: 8)],
            Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(16, color: textColor, w: FontWeight.w400))),
          ]),
        ),
      ),
    );
  }
}

/// Карточка: surface2, r16, без обводки.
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
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.gradient,
    this.borderColor,
    this.radius = AppSizes.rCard,
  });

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? AppColors.surface2) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: borderColor == null ? null : Border.all(color: borderColor!, width: 1.5),
      ),
      child: child,
    );
    return onTap == null ? box : Pressable(onTap: onTap, scale: 0.98, child: box);
  }
}
