import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../theme/app_colors.dart';
import '../theme/app_sizes.dart';
import '../theme/app_theme.dart';
import 'pressable.dart';

/// Иконки секций приходят с сервера именем Material-иконки; неизвестное → по умолчанию.
IconData iconByName(String? name, {IconData fallback = Icons.sports_mma}) {
  const map = <String, IconData>{
    'sports_mma': Icons.sports_mma,
    'sports_kabaddi': Icons.sports_kabaddi,
    'sports_martial_arts': Icons.sports_martial_arts,
    'sports_handball': Icons.sports_handball,
    'sports_gymnastics': Icons.sports_gymnastics,
    'sports_boxing': Icons.sports_mma,
    'child_care': Icons.child_care,
    'fitness_center': Icons.fitness_center,
    'flag': Icons.flag_rounded,
    'looks_one': Icons.looks_one_rounded,
    'military_tech': Icons.military_tech_rounded,
    'workspace_premium': Icons.workspace_premium_rounded,
    'emoji_events': Icons.emoji_events_rounded,
    'local_fire_department': Icons.local_fire_department_rounded,
    'whatshot': Icons.whatshot_rounded,
    'calendar_month': Icons.calendar_month_rounded,
    'date_range': Icons.date_range_rounded,
    'event_available': Icons.event_available_rounded,
    'wb_sunny': Icons.wb_sunny_rounded,
    'group_add': Icons.group_add_rounded,
    'star': Icons.star_rounded,
    'self_improvement': Icons.self_improvement,
    'directions_run': Icons.directions_run,
  };
  return map[name] ?? fallback;
}

/// Аватар: фото с сервера или инициалы на красном градиенте.
class Avatar extends StatelessWidget {
  final String? url;
  final String initials;
  final double size;
  final bool ring;

  const Avatar({super.key, this.url, required this.initials, this.size = 44, this.ring = false});

  @override
  Widget build(BuildContext context) {
    final abs = absoluteUrl(url);
    final inner = ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: abs != null
            ? Image.network(abs, fit: BoxFit.cover, errorBuilder: (_, _, _) => _initials())
            : _initials(),
      ),
    );
    if (!ring) return inner;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [AppColors.primary, AppColors.gold])),
      child: Container(padding: const EdgeInsets.all(2), decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.bg), child: inner),
    );
  }

  Widget _initials() => Container(
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [AppColors.primary, AppColors.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        alignment: Alignment.center,
        child: Text(initials, style: AppTheme.head(size * 0.36)),
      );
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 26, AppSizes.pad, 12),
      child: Row(
        children: [
          Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.head(19))),
          if (action != null)
            GestureDetector(
              onTap: onAction,
              child: Text(action!, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? sub;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.text, this.sub, this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.card, border: Border.all(color: AppColors.border)),
              child: Icon(icon, size: 38, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 18),
            Text(text, textAlign: TextAlign.center, style: AppTheme.head(18)),
            if (sub != null) ...[const SizedBox(height: 8), Text(sub!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, height: 1.4))],
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;
  const ErrorState({super.key, required this.message, required this.retryLabel, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.wifi_off_rounded,
      text: message,
      action: SizedBox(width: 200, child: PrimaryButton(label: retryLabel, onTap: onRetry, height: 48)),
    );
  }
}

/// Пульсирующая «заглушка» вместо контента при загрузке.
class Skeleton extends StatefulWidget {
  final double height;
  final double? width;
  final double radius;
  const Skeleton({super.key, this.height = 80, this.width, this.radius = AppSizes.radius});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(color: Color.lerp(AppColors.card, AppColors.cardHigh, _c.value), borderRadius: BorderRadius.circular(widget.radius)),
      ),
    );
  }
}

/// Мягкое красное свечение сверху — фон «героических» экранов.
class GlowBackground extends StatelessWidget {
  final Widget child;
  final double height;
  final Color color;
  const GlowBackground({super.key, required this.child, this.height = 340, this.color = AppColors.primary});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: height,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(center: const Alignment(0, -1.1), radius: 1.1, colors: [color.withValues(alpha: 0.28), Colors.transparent]),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Круглая эмблема: логотип из админки (`logo_url`), а пока его нет или он не загрузился — «BF».
class BrandEmblem extends StatelessWidget {
  final String? logoUrl;
  final double size;
  const BrandEmblem({super.key, this.logoUrl, this.size = 96});

  @override
  Widget build(BuildContext context) {
    final url = absoluteUrl(logoUrl);
    final fallback = Text('BF', style: AppTheme.head(size * 0.36, w: FontWeight.w900));
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.5), blurRadius: size * 0.45, spreadRadius: 2)],
      ),
      alignment: Alignment.center,
      child: url == null
          ? fallback
          : Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
    );
  }
}

/// Текстовый логотип зала.
class BrandLogo extends StatelessWidget {
  final String name;
  final double size;
  const BrandLogo(this.name, {super.key, this.size = 16});

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final first = parts.first;
    final rest = parts.skip(1).join(' ');
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: first, style: AppTheme.head(size, color: AppColors.primary, w: FontWeight.w900)),
        if (rest.isNotEmpty) TextSpan(text: ' $rest', style: AppTheme.head(size, w: FontWeight.w900)),
      ]),
      style: const TextStyle(letterSpacing: 1.6),
    );
  }
}

/// Конфетти по центру-сверху; запускается `controller.play()`.
class ConfettiBurst extends StatelessWidget {
  final ConfettiController controller;
  const ConfettiBurst({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConfettiWidget(
        confettiController: controller,
        blastDirection: math.pi / 2,
        blastDirectionality: BlastDirectionality.explosive,
        emissionFrequency: 0.06,
        numberOfParticles: 28,
        maxBlastForce: 28,
        minBlastForce: 8,
        gravity: 0.25,
        shouldLoop: false,
        colors: const [AppColors.primary, AppColors.gold, Colors.white, AppColors.flame],
      ),
    );
  }
}

/// Модальное окно (bottom sheet) в стиле приложения.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder, bool scroll = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: scroll,
    useRootNavigator: true, // шторка поверх нижней навигации
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.card,
    builder: (ctx) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom), child: builder(ctx)),
  );
}

/// Заголовок экрана внутри ListView: большой, жирный.
class ScreenTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const ScreenTitle(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 12, AppSizes.pad, 8),
      child: Row(children: [Expanded(child: Text(title, style: AppTheme.head(28))), ?trailing]),
    );
  }
}

/// Маленькая «таблетка» статуса.
class StatusPill extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const StatusPill(this.text, {super.key, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}
