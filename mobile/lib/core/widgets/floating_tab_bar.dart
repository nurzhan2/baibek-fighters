import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../theme/app_colors.dart';
import '../theme/app_sizes.dart';
import '../theme/app_theme.dart';
import 'pressable.dart';
import '../motion.dart';

/// Вкладка плавающего таб-бара. [badge] > 0 — число, [dot] — просто точка (badge #D15031).
class FloatingTabItem {
  final IconData icon;
  final String label;
  final int badge;
  final bool dot;
  const FloatingTabItem({required this.icon, required this.label, this.badge = 0, this.dot = false});
}

/// Отступ снизу у прокручиваемого контента вкладок: остров плавает над ним (высота + 10 над safe-area) и ещё 16 воздуха.
/// viewPadding — потому что extendBody у оболочки подмешивает высоту бара в обычный padding.
double tabBarInset(BuildContext context) => AppSizes.navHeight + AppSizes.navGapBottom + MediaQuery.viewPaddingOf(context).bottom + 16;

/// «Подпружиненная» кривая: подсветка чуть перелетает цель и возвращается (как у iOS-острова), без долгой раскачки.
const Curve _spring = Cubic(0.3, 1.3, 0.5, 1);

/// Плавающий таб-бар (docs/refs/ref3-floating-tabbar.jpg): тёмный остров-пилюля, оторванный от краёв,
/// контент прокручивается под ним; справа — отдельная круглая лаймовая кнопка QR.
class FloatingTabBar extends StatelessWidget {
  final List<FloatingTabItem> items;

  /// индекс активной вкладки; -1 — ни одна (например, открыт профиль)
  final int current;
  final ValueChanged<int> onSelect;
  final VoidCallback onQr;
  final String qrLabel;

  const FloatingTabBar({super.key, required this.items, required this.current, required this.onSelect, required this.onQr, required this.qrLabel});

  @override
  Widget build(BuildContext context) {
    // подписи 11 в острове 64: крупный системный шрифт ограничиваем, иначе подпись вылезает за пилюлю
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.15)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, AppSizes.navGapBottom + mq.viewPadding.bottom),
        child: SizedBox(
          height: AppSizes.navHeight,
          child: Row(children: [
            Expanded(child: _Island(items: items, current: current, onSelect: onSelect)),
            const SizedBox(width: 10),
            _QrButton(onTap: onQr, label: qrLabel),
          ]),
        ),
      ),
    );
  }
}

class _Island extends StatelessWidget {
  final List<FloatingTabItem> items;
  final int current;
  final ValueChanged<int> onSelect;
  const _Island({required this.items, required this.current, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    const r = BorderRadius.all(Radius.circular(AppSizes.navHeight / 2));
    return DecoratedBox(
      decoration: const BoxDecoration(borderRadius: r, boxShadow: [BoxShadow(color: AppColors.navShadow, blurRadius: 24, offset: Offset(0, 8))]),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: BoxDecoration(color: AppColors.navIsland, borderRadius: r, border: Border.all(color: AppColors.navStroke)),
            padding: const EdgeInsets.all(4),
            child: LayoutBuilder(builder: (context, c) {
              final w = c.maxWidth / items.length;
              final on = current >= 0 && current < items.length;
              return Stack(children: [
                // подсветка активной вкладки переезжает между вкладками, а не перерисовывается на месте
                AnimatedPositioned(
                  duration: motionDuration(context, const Duration(milliseconds: 300)),
                  curve: _spring,
                  left: (on ? current : 0) * w,
                  top: 0,
                  bottom: 0,
                  width: w,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: on ? 1 : 0,
                    child: const DecoratedBox(decoration: BoxDecoration(color: AppColors.navActive, borderRadius: BorderRadius.all(Radius.circular(AppSizes.navHeight / 2)))),
                  ),
                ),
                Row(children: [
                  for (var i = 0; i < items.length; i++)
                    SizedBox(
                      width: w,
                      child: _Tab(
                        item: items[i],
                        selected: i == current,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onSelect(i);
                        },
                      ),
                    ),
                ]),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final FloatingTabItem item;
  final bool selected;
  final VoidCallback onTap;
  const _Tab({required this.item, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.lime : AppColors.text2;
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        scale: 0.92,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Stack(clipBehavior: Clip.none, children: [
            TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: fg),
              duration: const Duration(milliseconds: 220),
              builder: (_, c, _) => Icon(item.icon, size: 22, color: c),
            ),
            if (item.badge > 0 || item.dot) Positioned(right: item.badge > 0 ? -9 : -3, top: -4, child: _Badge(item.badge)),
          ]),
          const SizedBox(height: 3),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                style: AppTheme.title(11, color: selected ? AppColors.lime : AppColors.text2, w: FontWeight.w400),
                child: Text(item.label, maxLines: 1),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final int count;
  const _Badge(this.count);

  @override
  Widget build(BuildContext context) {
    if (count <= 0) {
      return Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.badge, shape: BoxShape.circle));
    }
    return Container(
      constraints: const BoxConstraints(minWidth: 16),
      height: 16,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(color: AppColors.badge, borderRadius: BorderRadius.circular(8)),
      alignment: Alignment.center,
      child: Text(count > 99 ? '99+' : '$count', style: AppTheme.title(10, w: FontWeight.w500)),
    );
  }
}

/// Отдельная круглая кнопка QR справа от острова (как лупа на референсе): диаметр = высоте острова, лайм-градиент CTA.
class _QrButton extends StatelessWidget {
  final VoidCallback onTap;
  final String label;
  const _QrButton({required this.onTap, required this.label});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        scale: 0.92,
        child: Container(
          width: AppSizes.navHeight,
          height: AppSizes.navHeight,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.limeGrad,
            border: Border.all(color: AppColors.limeStroke, width: 1.5),
            boxShadow: const [BoxShadow(color: AppColors.navShadow, blurRadius: 24, offset: Offset(0, 8))],
          ),
          child: Icon(Iconsax.scan_barcode_copy, size: 26, color: AppColors.onLime),
        ),
      ),
    );
  }
}
