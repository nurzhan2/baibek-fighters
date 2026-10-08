import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../theme/app_colors.dart';
import '../theme/app_sizes.dart';
import '../theme/app_theme.dart';
import 'photo.dart';
import 'pressable.dart';

/// Круг surface3 с иконкой — так обозначается секция (цвета секций не используем).
class IconBadge extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color color;
  final Color bg;
  const IconBadge(this.icon, {super.key, this.size = 48, this.color = AppColors.text, this.bg = AppColors.surface3});

  @override
  Widget build(BuildContext context) =>
      Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: bg), child: Icon(icon, size: size * 0.46, color: color));
}

/// Круг с инициалами (тренеры без фото) — surface3, белый текст.
class InitialsCircle extends StatelessWidget {
  final String text;
  final double size;
  const InitialsCircle(this.text, {super.key, this.size = 48});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.surface3),
        child: Text(text, style: AppTheme.title(size * 0.34, w: FontWeight.w500)),
      );
}

/// Полупрозрачная чёрная пилюля-тег поверх фото («Скоро», «Ерлан Н.»). Это не стекло: плотный чёрный 55%.
class TagPill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color? bg;
  final Color fg;
  final bool outlined;
  const TagPill(this.text, {super.key, this.icon, this.bg, this.fg = AppColors.text, this.outlined = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: bg ?? Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
        border: outlined ? Border.all(color: Colors.white.withValues(alpha: 0.15)) : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 15, color: fg), const SizedBox(width: 6)],
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(13, color: fg))),
      ]),
    );
  }
}

/// Шапка внутренних экранов: круглая «назад» 44 слева, заголовок по центру, справа действие.
class AppHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;
  final bool showBack;
  const AppHeader(this.title, {super.key, this.onBack, this.trailing, this.showBack = true});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 12),
      child: SizedBox(
        height: 44,
        child: Stack(alignment: Alignment.center, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 56),
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppTheme.title(20)),
          ),
          if (showBack)
            Align(
              alignment: Alignment.centerLeft,
              child: RoundButton(icon: Iconsax.arrow_left_2, tooltip: MaterialLocalizations.of(context).backButtonTooltip, onTap: onBack ?? () => Navigator.of(context).maybePop()),
            ),
          if (trailing != null) Align(alignment: Alignment.centerRight, child: trailing),
        ]),
      ),
    );
  }
}

/// Заголовок экрана-вкладки: Display капсом слева, справа действие.
class DisplayTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  final double size;
  const DisplayTitle(this.text, {super.key, this.trailing, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(child: Text(text.toUpperCase(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.display(size))),
        ?trailing,
      ]),
    );
  }
}

/// Главный герой-заголовок: Display в 2 строки, внутрь первой строки встраивается пилюля-картинка.
class HeroTitle extends StatelessWidget {
  final String line1;
  final String line2;
  final double size;
  final IconData inlineIcon;
  final bool withInline;
  const HeroTitle({super.key, required this.line1, required this.line2, this.size = 42, this.inlineIcon = Iconsax.weight, this.withInline = true});

  @override
  Widget build(BuildContext context) {
    final h = size * 0.74; // кап-высота
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: '${line1.toUpperCase()} '),
        if (withInline)
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              width: h * 1.9,
              height: h,
              margin: const EdgeInsets.only(bottom: 2),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(gradient: AppColors.warmGrad, borderRadius: BorderRadius.circular(10)),
              child: Stack(fit: StackFit.expand, children: [
                Align(alignment: Alignment.bottomCenter, child: AppPhoto('hero_inline', fit: BoxFit.contain, icon: inlineIcon, height: h * 1.05, placeholder: false)),
              ]),
            ),
          ),
        TextSpan(text: '\n${line2.toUpperCase()}'),
      ]),
      style: AppTheme.display(size, height: 1.02),
    );
  }
}

/// Диагональные полосы поверх плитки (opacity ~10%).
class _StripesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.09)
      ..strokeWidth = 7;
    for (double x = -size.height; x < size.width + size.height; x += 26) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height * 0.9, 0), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Тёплая плитка-статистика (STYLE_GUIDE §5): иконка в квадрате слева сверху, чёрный круг со стрелкой ↗ справа,
/// внизу подпись, большое Display-число и микроподпись.
class StatTile extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;
  final String value;
  final String? sub;
  final VoidCallback? onTap;
  final double height;

  const StatTile({super.key, required this.color, required this.icon, required this.label, required this.value, this.sub, this.onTap, this.height = 190});

  @override
  Widget build(BuildContext context) {
    final tile = Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppSizes.rTile)),
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _StripesPainter())),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white.withValues(alpha: 0.25))),
                child: Icon(icon, size: 22, color: Colors.white),
              ),
              if (onTap != null)
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.black),
                  child: Transform.rotate(angle: math.pi / 4, child: const Icon(Iconsax.arrow_up_3, size: 20, color: Colors.white)),
                ),
            ]),
            const Spacer(),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(15, w: FontWeight.w400)),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: AppTheme.display(38))),
            if (sub != null) ...[
              const SizedBox(height: 4),
              Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(12, color: Colors.white.withValues(alpha: 0.75), w: FontWeight.w400)),
            ],
          ]),
        ),
      ]),
    );
    return onTap == null ? tile : Pressable(onTap: onTap, scale: 0.97, child: tile);
  }
}

/// Горизонтальные чипы-фильтры: выбран — лайм-градиент и чёрный текст, остальные — surface2.
class FilterChips<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final EdgeInsets padding;
  const FilterChips({super.key, required this.items, required this.selected, required this.onChanged, this.padding = const EdgeInsets.symmetric(horizontal: AppSizes.pad)});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSizes.chip,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final it = items[i];
          final on = it.$1 == selected;
          return Pressable(
            onTap: () => onChanged(it.$1),
            scale: 0.95,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: on ? AppColors.limeGrad : null,
                color: on ? null : AppColors.surface2,
                borderRadius: BorderRadius.circular(AppSizes.rField),
              ),
              child: Text(it.$2, style: AppTheme.title(15, color: on ? AppColors.onLime : AppColors.text)),
            ),
          );
        },
      ),
    );
  }
}

/// Featured-карточка: обёртка surface1 r24 → фото r20 с тегами и метриками → заголовок, подзаголовок, кнопка.
class FeaturedCard extends StatelessWidget {
  final String photo;
  final IconData photoIcon;
  final String? tagLeft;
  final String? tagRight;
  final List<(IconData, String)> metrics;
  final String title;
  final String? subtitle;
  final Widget? action;
  final double photoHeight;
  final VoidCallback? onTap;

  const FeaturedCard({
    super.key,
    required this.photo,
    this.photoIcon = Iconsax.gallery,
    this.tagLeft,
    this.tagRight,
    this.metrics = const [],
    required this.title,
    this.subtitle,
    this.action,
    this.photoHeight = 220,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: AppColors.surface1, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: photoHeight,
            width: double.infinity,
            child: Stack(fit: StackFit.expand, children: [
              AppPhoto(photo, icon: photoIcon),
              DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bg.withValues(alpha: 0.75)], stops: const [0.5, 1])),
              ),
              Positioned(
                top: 10,
                left: 10,
                right: 10,
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  if (tagLeft != null) Flexible(child: TagPill(tagLeft!)) else const SizedBox(),
                  if (tagRight != null) Flexible(child: TagPill(tagRight!)),
                ]),
              ),
              if (metrics.isNotEmpty)
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: Wrap(spacing: 8, runSpacing: 6, children: [for (final m in metrics) TagPill(m.$2, icon: m.$1, outlined: true)]),
                ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 16, 10, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(22)),
            if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(subtitle!, style: AppTheme.caption.copyWith(fontSize: 14))),
            if (action != null) Padding(padding: const EdgeInsets.only(top: 16), child: action),
          ]),
        ),
      ]),
    );
    return onTap == null ? card : Pressable(onTap: onTap, scale: 0.98, child: card);
  }
}

/// Сторис-ряд: круги 60 с фото/иконкой, обводка 2px (лайм — не просмотрено, surface3 — просмотрено).
class StoryItem {
  final String label;
  final String? photo;
  final IconData icon;
  final bool seen;
  final VoidCallback? onTap;
  const StoryItem({required this.label, this.photo, this.icon = Iconsax.gallery, this.seen = false, this.onTap});
}

class StoryRow extends StatelessWidget {
  final List<StoryItem> items;
  const StoryRow({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (_, i) {
          final it = items[i];
          return Pressable(
            onTap: it.onTap,
            child: SizedBox(
              width: 64,
              child: Column(children: [
                Container(
                  width: 62,
                  height: 62,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: it.seen ? AppColors.surface3 : AppColors.lime, width: 2)),
                  child: ClipOval(
                    child: it.photo != null ? AppPhoto(it.photo!, icon: it.icon) : ColoredBox(color: AppColors.surface3, child: Center(child: Icon(it.icon, size: 24, color: AppColors.text))),
                  ),
                ),
                const SizedBox(height: 6),
                Text(it.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(11, color: AppColors.text2, w: FontWeight.w400)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// Строка списка (как «Atlanta Teams»): круг 56 слева (+бейдж 18), заголовок 18, подзаголовок 14, справа пилюля/виджет.
/// Выбранная строка — лаймовая обводка 1.5 и галка справа.
class ListRow extends StatelessWidget {
  final Widget? leading;
  final IconData? icon;
  final Widget? badge;
  final String title;
  final String? subtitle;
  final String? pill;
  final Widget? trailing;
  final bool selected;
  final bool showCheck;
  final VoidCallback? onTap;
  final double height;
  final Color? titleColor;

  const ListRow({
    super.key,
    this.leading,
    this.icon,
    this.badge,
    required this.title,
    this.subtitle,
    this.pill,
    this.trailing,
    this.selected = false,
    this.showCheck = false,
    this.onTap,
    this.height = 84,
    this.titleColor,
  });

  @override
  Widget build(BuildContext context) {
    final lead = leading ?? (icon != null ? IconBadge(icon!, size: 56) : null);
    final row = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(AppSizes.rCard),
        border: Border.all(color: selected ? AppColors.lime : Colors.transparent, width: 1.5),
      ),
      child: Row(children: [
        if (lead != null) ...[
          SizedBox(
            width: 56,
            height: 56,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: ClipOval(child: lead)),
              if (badge != null) Positioned(right: -2, bottom: -2, child: badge!),
            ]),
          ),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(18, color: titleColor ?? AppColors.text)),
            if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 14))),
          ]),
        ),
        if (showCheck)
          AnimatedScale(
            scale: selected ? 1 : 0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            child: const Icon(Icons.check_circle_rounded, color: AppColors.lime, size: 26),
          )
        else if (trailing != null)
          Padding(padding: const EdgeInsets.only(left: 10), child: trailing)
        else if (pill != null)
          Container(
            margin: const EdgeInsets.only(left: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(8)),
            child: Text(pill!, style: AppTheme.caption.copyWith(fontSize: 12)),
          ),
      ]),
    );
    return onTap == null ? row : Pressable(onTap: onTap, scale: 0.98, child: row);
  }
}

/// Лента дат (Dunkra): «Октябрь 2026» с шевронами, ниже 7 дней — буква, число, выбранный — лаймовый круг.
class DateStrip extends StatelessWidget {
  final String title;
  final List<DateTime> days;
  final DateTime selected;
  final DateTime today;
  final List<String> weekdayLetters;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final String? prevLabel;
  final String? nextLabel;
  final Set<DateTime> marked;

  const DateStrip({
    super.key,
    required this.title,
    required this.days,
    required this.selected,
    required this.today,
    required this.weekdayLetters,
    required this.onSelect,
    required this.onPrev,
    required this.onNext,
    this.prevLabel,
    this.nextLabel,
    this.marked = const {},
  });

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          RoundButton(icon: Iconsax.arrow_left_2, size: 36, tooltip: prevLabel, onTap: onPrev),
          Expanded(child: Text(title, textAlign: TextAlign.center, style: AppTheme.title(18, w: FontWeight.w500))),
          RoundButton(icon: Iconsax.arrow_right_3, size: 36, tooltip: nextLabel, onTap: onNext),
        ]),
      ),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          for (final d in days)
            Expanded(
              child: Pressable(
                onTap: () => onSelect(d),
                scale: 0.92,
                child: Column(children: [
                  Text(weekdayLetters[d.weekday - 1], style: AppTheme.caption.copyWith(fontSize: 12)),
                  const SizedBox(height: 6),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: d == selected ? AppColors.lime : Colors.transparent),
                    child: Text('${d.day}', style: AppTheme.title(16, color: d == selected ? AppColors.onLime : (d == today ? AppColors.lime : AppColors.text), w: d == selected ? FontWeight.w500 : FontWeight.w500)),
                  ),
                  const SizedBox(height: 4),
                  Container(width: 5, height: 5, decoration: BoxDecoration(shape: BoxShape.circle, color: marked.contains(d) ? AppColors.lime : Colors.transparent)),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}

/// Карточка занятия (Dunkra «Games»): микро-подпись сверху, слева круг секции, по центру время, справа тренер/места.
class ClassCard extends StatelessWidget {
  final String topLabel;
  final IconData sectionIcon;
  final String sectionCode;
  final String time;
  final String below;
  final Widget? right;
  final bool live;
  final String liveLabel;
  final bool highlighted;
  final VoidCallback? onTap;

  const ClassCard({
    super.key,
    required this.topLabel,
    required this.sectionIcon,
    required this.sectionCode,
    required this.time,
    required this.below,
    this.right,
    this.live = false,
    this.liveLabel = 'LIVE',
    this.highlighted = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(AppSizes.rCard),
        border: Border.all(color: highlighted ? AppColors.lime : Colors.transparent, width: 1.5),
      ),
      child: Column(children: [
        Text(topLabel, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 12)),
        const SizedBox(height: 10),
        Row(children: [
          SizedBox(
            width: 64,
            child: Column(children: [
              IconBadge(sectionIcon, size: 48),
              const SizedBox(height: 6),
              Text(sectionCode, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(12, color: AppColors.text2, w: FontWeight.w400)),
            ]),
          ),
          Expanded(
            child: Column(children: [
              Text(time, style: AppTheme.display(32)),
              const SizedBox(height: 4),
              Text(below, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 13)),
              if (live)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.hot, borderRadius: BorderRadius.circular(8)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 6, height: 6, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
                      const SizedBox(width: 5),
                      Text(liveLabel, style: AppTheme.title(11, w: FontWeight.w500)),
                    ]),
                  ),
                ),
            ]),
          ),
          SizedBox(width: 64, child: Center(child: right)),
        ]),
      ]),
    );
    return onTap == null ? card : Pressable(onTap: onTap, scale: 0.98, child: card);
  }
}

/// Индикатор страниц: активная — лаймовая пилюля 24×8, остальные — точки 8.
class PageDots extends StatelessWidget {
  final int count;
  final int index;
  const PageDots({super.key, required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: i == index ? 24 : 8,
          height: 8,
          decoration: BoxDecoration(color: i == index ? AppColors.lime : AppColors.text3, borderRadius: BorderRadius.circular(4)),
        ),
    ]);
  }
}

/// Кнопка «Пропустить»: чёрная пилюля 45% + белый текст 14.
class SkipPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const SkipPill({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(20)),
          child: Text(label, style: AppTheme.title(14)),
        ),
      );
}

class BottomTileItem {
  final IconData icon;
  final String label;
  final bool ai;
  final VoidCallback onTap;
  final bool selected;
  const BottomTileItem({required this.icon, required this.label, required this.onTap, this.selected = false, this.ai = false});
}

/// Таб-бар как у Sporty: панель surface1 r20, отступ 12, внутри плитки r14 (неактивная — surface2, активная — лайм,
/// «Помощник» — всегда тёплый градиент, активный — с белой обводкой 2px).
class BottomTiles extends StatelessWidget {
  final List<BottomTileItem> items;
  const BottomTiles({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + MediaQuery.of(context).padding.bottom),
      child: Container(
        height: AppSizes.navHeight,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: AppColors.surface1, borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: _Tile(items[i])),
          ],
        ]),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final BottomTileItem it;
  const _Tile(this.it);

  @override
  Widget build(BuildContext context) {
    final on = it.selected && !it.ai;
    final fg = on ? AppColors.onLime : AppColors.text;
    return Pressable(
      onTap: it.onTap,
      scale: 0.94,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          gradient: it.ai ? AppColors.warmGrad : (on ? AppColors.limeGrad : null),
          color: (it.ai || on) ? null : AppColors.surface2,
          borderRadius: BorderRadius.circular(AppSizes.rNav),
          border: it.ai && it.selected ? Border.all(color: Colors.white, width: 2) : null,
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(it.icon, size: 22, color: fg),
          const SizedBox(height: 3),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(it.label, maxLines: 1, style: AppTheme.title(11, color: fg, w: FontWeight.w500))),
          ),
        ]),
      ),
    );
  }
}

/// Заголовок секции внутри списка (Section 18 SemiBold) со ссылкой справа.
class SectionTitle extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;
  const SectionTitle(this.text, {super.key, this.action, this.onAction, this.padding = const EdgeInsets.fromLTRB(AppSizes.pad, AppSizes.section, AppSizes.pad, 12)});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(children: [
        Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(18, w: FontWeight.w500))),
        if (action != null) GestureDetector(onTap: onAction, child: Text(action!, style: AppTheme.title(14, color: AppColors.lime))),
      ]),
    );
  }
}

/// Зеленоватый верх главной: градиент bgTint → bg на первые ~35% экрана.
class TintBackground extends StatelessWidget {
  final Widget child;
  const TintBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: MediaQuery.of(context).size.height * 0.4,
        child: const IgnorePointer(
          child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.bgTintTop, AppColors.bg]))),
        ),
      ),
      child,
    ]);
  }
}
