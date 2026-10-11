import 'dart:math' as math;

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../config.dart';
import '../theme/app_colors.dart';
import '../theme/app_sizes.dart';
import '../theme/app_theme.dart';
import 'photo.dart';
import 'pressable.dart';
import '../motion.dart';

/// Иконки секций/ачивок приходят с сервера именем Material-иконки; рисуем их набором Iconsax (один набор на всё приложение).
IconData iconByName(String? name, {IconData fallback = Iconsax.weight_1_copy}) {
  const map = <String, IconData>{
    'sports_mma': Iconsax.weight_1_copy,
    'sports_kabaddi': Iconsax.people_copy,
    'sports_martial_arts': Iconsax.flash_1_copy,
    'sports_handball': Iconsax.flash_circle_1_copy,
    'sports_gymnastics': Iconsax.activity_copy,
    'sports_boxing': Iconsax.weight_1_copy,
    'child_care': Iconsax.happyemoji_copy,
    'fitness_center': Iconsax.weight_1_copy,
    'flag': Iconsax.flag_2_copy,
    'looks_one': Iconsax.medal_copy,
    'military_tech': Iconsax.medal_star_copy,
    'workspace_premium': Iconsax.crown_copy,
    'emoji_events': Iconsax.cup_copy,
    'sports': Iconsax.medal_copy,
    'local_fire_department': Iconsax.flash_1_copy,
    'whatshot': Iconsax.flash_1_copy,
    'calendar_month': Iconsax.calendar_1_copy,
    'date_range': Iconsax.calendar_1_copy,
    'event_available': Iconsax.calendar_tick_copy,
    'wb_sunny': Iconsax.sun_1_copy,
    'group_add': Iconsax.profile_add_copy,
    'star': Icons.star_outline_rounded,
    'self_improvement': Iconsax.health_copy,
    'directions_run': Iconsax.activity_copy,
  };
  return map[name] ?? fallback;
}

/// Аватар: фото с сервера или инициалы на surface3. `square` — квадрат r12 (шапка главной), иначе круг.
class Avatar extends StatelessWidget {
  final String? url;
  final String initials;
  final double size;
  final bool ring;
  final bool square;

  const Avatar({super.key, this.url, required this.initials, this.size = 44, this.ring = false, this.square = false});

  @override
  Widget build(BuildContext context) {
    final abs = absoluteUrl(url);
    final img = SizedBox(
      width: size,
      height: size,
      // через кэш на диске и в размер аватара: фото тренера/клиента не качается заново на каждом экране
      child: abs != null ? NetImage(abs, width: size, height: size, fallback: _initials) : _initials(),
    );
    final inner = square ? ClipRRect(borderRadius: BorderRadius.circular(12), child: img) : ClipOval(child: img);
    if (!ring) return inner;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.lime),
      child: Container(padding: const EdgeInsets.all(2), decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.bg), child: inner),
    );
  }

  Widget _initials() => Container(
        color: AppColors.surface3,
        alignment: Alignment.center,
        child: Text(initials, style: AppTheme.title(size * 0.36, w: FontWeight.w500)),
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
      // с кнопкой-действием строка 44 (тап-зона), без неё — по тексту; поля компенсируют, чтобы отступы между блоками не плясали
      padding: action == null
          ? const EdgeInsets.fromLTRB(AppSizes.pad, AppSizes.section, AppSizes.pad, 12)
          : const EdgeInsets.fromLTRB(AppSizes.pad, AppSizes.section - 10, AppSizes.pad, 2),
      child: Row(
        children: [
          Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(18, w: FontWeight.w500))),
          if (action != null)
            // тап-зона 44×44; строка от этого выше на ~20, поля SectionHeader это компенсируют
            Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onAction,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                  padding: const EdgeInsets.only(left: 12),
                  alignment: Alignment.centerRight,
                  child: Text(action!, style: AppTheme.title(14, color: AppColors.lime)),
                ),
              ),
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
              decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.surface2),
              child: Icon(icon, size: 36, color: AppColors.text3),
            ),
            const SizedBox(height: 18),
            Text(text, textAlign: TextAlign.center, style: AppTheme.title(18, w: FontWeight.w500)),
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
      icon: Iconsax.wifi_copy,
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
  const Skeleton({super.key, this.height = 80, this.width, this.radius = AppSizes.rCard});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // «уменьшить движение» — статичная заглушка без пульса
    if (reduceMotion(context)) {
      _c.stop();
      _c.value = 0.5;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // RepaintBoundary: пульс перерисовывает только заглушку, а не весь экран
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Container(
          height: widget.height,
          width: widget.width,
          decoration: BoxDecoration(color: Color.lerp(AppColors.surface2, AppColors.surface3, _c.value), borderRadius: BorderRadius.circular(widget.radius)),
        ),
      ),
    );
  }
}

/// Эмблема зала: логотип из админки (`logo_url`), пока его нет или он не загрузился — «BF» Display на лайме.
class BrandEmblem extends StatelessWidget {
  final String? logoUrl;
  final double size;
  const BrandEmblem({super.key, this.logoUrl, this.size = 96});

  @override
  Widget build(BuildContext context) {
    final url = absoluteUrl(logoUrl);
    Widget badge() => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(size * 0.28), gradient: AppColors.limeGrad),
          alignment: Alignment.center,
          child: Text('BF', style: AppTheme.display(size * 0.42, color: AppColors.onLime)),
        );
    if (url == null) return badge();
    // лого зала (SVG/PNG с прозрачностью) — как есть, без лаймовой подложки
    return SizedBox(width: size, height: size, child: NetImage(url, fit: BoxFit.contain, fallback: badge));
  }
}

/// Лого сверху слева: эмблема + название зала (22 SemiBold).
class BrandLogo extends StatelessWidget {
  final String name;
  final double size;
  final String? logoUrl;
  const BrandLogo(this.name, {super.key, this.size = 22, this.logoUrl});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      BrandEmblem(logoUrl: logoUrl, size: size * 1.5),
      const SizedBox(width: 10),
      Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(size, w: FontWeight.w500))),
    ]);
  }
}

/// Конфетти по центру-сверху; запускается `controller.play()`.
class ConfettiBurst extends StatelessWidget {
  final ConfettiController controller;
  const ConfettiBurst({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return const SizedBox.shrink();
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
        colors: [AppColors.lime, AppColors.warm, Colors.white, AppColors.hot],
      ),
    );
  }
}

/// Модальное окно (bottom sheet) в стиле приложения.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder, bool scroll = true, bool dismissible = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isDismissible: dismissible,
    enableDrag: dismissible,
    isScrollControlled: scroll,
    useRootNavigator: true, // шторка поверх нижней навигации
    useSafeArea: true,
    showDragHandle: dismissible,
    backgroundColor: AppColors.surface1,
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
      child: Row(children: [Expanded(child: Text(title.toUpperCase(), style: AppTheme.display(36))), ?trailing]),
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
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w500))),
      ]),
    );
  }
}
