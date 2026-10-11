import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';

/// Обновление «потянуть вниз» / фоновое: если данные уже на экране, ошибка не заменяет их —
/// показываем снекбар, а прежние данные остаются (s14).
/// [error] читается после [run]: контроллеры кладут ошибку в поле, а не бросают исключение.
Future<void> refreshKeepingData(BuildContext context, Future<void> Function() run, {required Object? Function() error, bool Function()? hasData}) async {
  Object? thrown;
  try {
    await run();
  } catch (e) {
    thrown = e;
  }
  final e = thrown ?? error();
  if (e == null || !context.mounted) return;
  if (hasData != null && !hasData()) return; // данных нет — экран сам покажет ErrorState с «Повторить»
  showSnack(context, S.of(context).s14RefreshFailed, error: true);
}

/// Пустое/ошибочное состояние внутри RefreshIndicator: прокручиваемое, чтобы «потянуть вниз» работало и тут.
class ScrollableFill extends StatelessWidget {
  final Widget child;
  const ScrollableFill({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [ConstrainedBox(constraints: BoxConstraints(minHeight: box.maxHeight), child: Center(child: child))],
      ),
    );
  }
}

/// Скелетон строки списка (ListRow): круг 52 + две строки текста, r14, h76 — как настоящая строка.
class SkeletonRow extends StatelessWidget {
  final double height;
  final double circle;
  const SkeletonRow({super.key, this.height = 76, this.circle = 52});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),
      child: Row(children: [
        Skeleton(height: circle, width: circle, radius: circle / 2),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            FractionallySizedBox(widthFactor: 0.6, child: Skeleton(height: 14, radius: 6)),
            SizedBox(height: 10),
            FractionallySizedBox(widthFactor: 0.4, child: Skeleton(height: 10, radius: 5)),
          ]),
        ),
      ]),
    );
  }
}

/// Несколько скелетон-строк подряд (списки: уведомления, тренеры, история, поиск клиентов).
class SkeletonList extends StatelessWidget {
  final int count;
  final double height;
  final double circle;
  final EdgeInsetsGeometry padding;
  const SkeletonList({super.key, this.count = 5, this.height = 76, this.circle = 52, this.padding = const EdgeInsets.all(AppSizes.pad)});

  @override
  Widget build(BuildContext context) {
    // не прокручивается и не переполняется на низких экранах / крупном шрифте
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      child: Column(children: [
        for (var i = 0; i < count; i++) ...[if (i > 0) const SizedBox(height: 10), SkeletonRow(height: height, circle: circle)],
      ]),
    );
  }
}

/// Кнопка-иконка с зоной нажатия ≥ 44×44 и подписью для скринридера; визуально — тот же круг, что RoundButton.
/// Нужна там, где круг меньше 44 (36–40) или у RoundButton не было подписи.
class IconTapTarget extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final Color? color;
  final Color? iconColor;
  final double minTap;
  const IconTapTarget({super.key, required this.icon, required this.label, this.onTap, this.size = 44, this.color, this.iconColor, this.minTap = 48});

  @override
  Widget build(BuildContext context) {
    final bg = color ?? AppColors.surface2;
    final fg = iconColor ?? AppColors.text;
    final box = size < minTap ? minTap : size;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Pressable(
          onTap: onTap,
          scale: 0.9,
          child: SizedBox(
            width: box,
            height: box,
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, color: fg, size: size * 0.46),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Текстовая ссылка (Изменить, Отправить снова…) с невидимой зоной нажатия ≥ 44 по высоте.
class TextTapTarget extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  const TextTapTarget({super.key, required this.child, this.onTap, this.label});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Align(widthFactor: 1, heightFactor: 1, child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: child)),
        ),
      ),
    );
  }
}
