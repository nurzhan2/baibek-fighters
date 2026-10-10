import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../theme/app_colors.dart';
import '../theme/app_sizes.dart';
import '../theme/app_theme.dart';
import 'photo.dart';
import 'pressable.dart';
import 'sport.dart';

/// Карточка-выбор (опыт, цель, секции) — строка списка; выбранная: лаймовая обводка и галка справа.
class ChoiceCard extends StatelessWidget {
  final IconData? icon;
  final String label;
  final String? sub;
  final bool selected;
  final VoidCallback onTap;
  final Color? accent;
  /// имя фото из assets/photos — круг-«логотип» слева, а иконка уходит в бейдж 18 (как у Atlanta Teams)
  final String? photo;
  final String? photoUrl;

  const ChoiceCard({super.key, this.icon, required this.label, this.sub, required this.selected, required this.onTap, this.accent, this.photo, this.photoUrl});

  @override
  Widget build(BuildContext context) {
    final p = photo;
    return ListRow(
      leading: p == null ? null : AppPhoto(p, url: photoUrl),
      badge: p == null || icon == null
          ? null
          : Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black, border: Border.all(color: AppColors.surface2, width: 1.5)),
              child: Icon(icon, size: 11, color: Colors.white),
            ),
      icon: p == null ? icon : null,
      title: label,
      subtitle: sub,
      selected: selected,
      showCheck: true,
      onTap: onTap,
      height: 72,
    );
  }
}

/// Круглые кнопки −/+ вокруг числа.
class NumberStepper extends StatelessWidget {
  final String label;
  final num value;
  final num min;
  final num max;
  final num step;
  final String suffix;
  final ValueChanged<num> onChanged;
  final int decimals;

  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    this.step = 1,
    this.suffix = '',
    this.decimals = 0,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    void change(num d) => onChanged(max < min ? min : (value + d).clamp(min, max));
    return AppStepperCard(
      label: label,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _btn(Iconsax.minus_copy, () => change(-step)),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: c)),
              child: Text(value.toStringAsFixed(decimals), key: ValueKey(value), style: AppTheme.display(40)),
            ),
            if (suffix.isNotEmpty) Text(suffix, style: const TextStyle(color: AppColors.textSecondary)),
              ]),
            ),
          ),
          _btn(Iconsax.add_copy, () => change(step)),
        ],
      ),
    );
  }

  Widget _btn(IconData icon, VoidCallback onTap) => Pressable(
        onTap: onTap,
        scale: 0.85,
        child: Container(
          width: 52,
          height: 52,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.surface3),
          child: Icon(icon),
        ),
      );
}

class AppStepperCard extends StatelessWidget {
  final String label;
  final Widget child;
  const AppStepperCard({super.key, required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppTheme.caption.copyWith(fontSize: 14)),
        const SizedBox(height: 10),
        child,
      ]),
    );
  }
}

/// Поле ввода с подписью сверху.
class LabeledField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboard;
  final int maxLines;
  final List<TextInputFormatter>? formatters;
  final ValueChanged<String>? onChanged;
  final Widget? prefix;
  final Widget? suffix;
  final TextCapitalization capitalization;

  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.keyboard,
    this.maxLines = 1,
    this.formatters,
    this.onChanged,
    this.prefix,
    this.suffix,
    this.capitalization = TextCapitalization.none,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(label, style: AppTheme.title(14))),
      TextField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: maxLines,
        inputFormatters: formatters,
        onChanged: onChanged,
        textCapitalization: capitalization,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w400),
        decoration: InputDecoration(hintText: hint, prefixIcon: prefix, suffixIcon: suffix),
      ),
    ]);
  }
}

/// Поле-кнопка выбора даты.
class DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final String Function(DateTime) format;
  final String placeholder;
  final DateTime first;
  final DateTime last;
  final ValueChanged<DateTime> onPicked;

  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.format,
    required this.placeholder,
    required this.first,
    required this.last,
    required this.onPicked,
  });

  DateTime _within(DateTime d) => d.isBefore(first) ? first : (d.isAfter(last) ? last : d);

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(label, style: AppTheme.title(14))),
      Pressable(
        scale: 0.98,
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            // initialDate обязан лежать в [first, last], иначе showDatePicker падает на assert (прошедшая цель, ДР до 1940)
            initialDate: _within(value ?? DateTime.now()),
            firstDate: first,
            lastDate: last,
            builder: (ctx, child) => Theme(
              data: Theme.of(ctx).copyWith(colorScheme: ColorScheme.dark(primary: AppColors.lime, onPrimary: AppColors.onLime, surface: AppColors.surface1)),
              child: child!,
            ),
          );
          if (d != null) onPicked(d);
        },
        child: Container(
          width: double.infinity,
          height: AppSizes.cta,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rField), border: Border.all(color: AppColors.stroke)),
          child: Row(children: [
            Expanded(
              child: Text(value == null ? placeholder : format(value!),
                  style: TextStyle(fontSize: 16, color: value == null ? AppColors.text3 : AppColors.text)),
            ),
            const Icon(Iconsax.calendar_1_copy, size: 20, color: AppColors.text3),
          ]),
        ),
      ),
    ]);
  }
}

/// Переключатель из двух-трёх вариантов (пол, язык, период): те же лаймовые чипы, что и у фильтров.
class SegmentSwitch<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  const SegmentSwitch({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rField)),
      child: Row(
        children: [
          for (final o in options)
            Expanded(
              child: Pressable(
                onTap: () => onChanged(o.$1),
                scale: 0.96,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(gradient: o.$1 == value ? AppColors.limeGrad : null, borderRadius: BorderRadius.circular(9)),
                  child: Text(o.$2, style: AppTheme.title(15, color: o.$1 == value ? AppColors.onLime : AppColors.text2)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Имя поля ввода по стайлгайду (лейбл сверху, surface2, иконка слева, действие справа).
typedef AppField = LabeledField;
