import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_sizes.dart';
import '../theme/app_theme.dart';
import 'pressable.dart';

/// Карточка-выбор (опыт, цель, секции).
class ChoiceCard extends StatelessWidget {
  final IconData? icon;
  final String label;
  final String? sub;
  final bool selected;
  final VoidCallback onTap;
  final Color? accent;

  const ChoiceCard({super.key, this.icon, required this.label, this.sub, required this.selected, required this.onTap, this.accent});

  @override
  Widget build(BuildContext context) {
    final c = accent ?? AppColors.primary;
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: selected ? c.withValues(alpha: 0.14) : AppColors.card,
          borderRadius: BorderRadius.circular(AppSizes.radiusSmall + 4),
          border: Border.all(color: selected ? c : AppColors.border, width: selected ? 1.8 : 1),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(shape: BoxShape.circle, color: c.withValues(alpha: selected ? 0.25 : 0.12)),
                child: Icon(icon, color: c, size: 22),
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                if (sub != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))),
              ]),
            ),
            AnimatedScale(
              scale: selected ? 1 : 0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              child: Icon(Icons.check_circle_rounded, color: c),
            ),
          ],
        ),
      ),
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
    void change(num d) => onChanged((value + d).clamp(min, max));
    return AppStepperCard(
      label: label,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _btn(Icons.remove_rounded, () => change(-step)),
          Column(children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: c)),
              child: Text(value.toStringAsFixed(decimals), key: ValueKey(value), style: AppTheme.head(38)),
            ),
            if (suffix.isNotEmpty) Text(suffix, style: const TextStyle(color: AppColors.textSecondary)),
          ]),
          _btn(Icons.add_rounded, () => change(step)),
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
          decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.cardHigh, border: Border.all(color: AppColors.border)),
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
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(AppSizes.radius), border: Border.all(color: AppColors.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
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
    this.capitalization = TextCapitalization.none,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text(label, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600))),
      TextField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: maxLines,
        inputFormatters: formatters,
        onChanged: onChanged,
        textCapitalization: capitalization,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        decoration: InputDecoration(hintText: hint, prefixIcon: prefix),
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

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text(label, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600))),
      Pressable(
        scale: 0.98,
        onTap: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: value ?? (last.isBefore(DateTime.now()) ? last : DateTime.now().isBefore(first) ? first : DateTime.now()),
            firstDate: first,
            lastDate: last,
            builder: (ctx, child) => Theme(
              data: Theme.of(ctx).copyWith(colorScheme: const ColorScheme.dark(primary: AppColors.primary, surface: AppColors.card)),
              child: child!,
            ),
          );
          if (d != null) onPicked(d);
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
          decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(AppSizes.radiusSmall), border: Border.all(color: AppColors.border)),
          child: Row(children: [
            Expanded(
              child: Text(value == null ? placeholder : format(value!),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: value == null ? AppColors.textSecondary : AppColors.text)),
            ),
            const Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.textSecondary),
          ]),
        ),
      ),
    ]);
  }
}

/// Переключатель из двух-трёх «таблеток» (пол, язык, период).
class SegmentSwitch<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;
  const SegmentSwitch({super.key, required this.options, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(30), border: Border.all(color: AppColors.border)),
      child: Row(
        children: [
          for (final o in options)
            Expanded(
              child: Pressable(
                onTap: () => onChanged(o.$1),
                scale: 0.96,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: o.$1 == value ? AppColors.primary : Colors.transparent, borderRadius: BorderRadius.circular(26)),
                  child: Text(o.$2, style: TextStyle(fontWeight: FontWeight.w700, color: o.$1 == value ? Colors.white : AppColors.textSecondary)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
