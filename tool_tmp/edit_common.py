import re, sys
base = 'C:/Users/user/Desktop/baibek_fighters/mobile/'

p = base + 'lib/core/widgets/common.dart'
s = open(p, encoding='utf-8').read()
s = s.replace("import 'package:flutter/material.dart';\n", "import 'package:flutter/material.dart';\nimport 'package:iconsax_flutter/iconsax_flutter.dart';\n", 1)

a = s.index('/// Иконки секций приходят')
b = s.index('/// Аватар:')
s = s[:a] + '''/// Иконки секций/ачивок приходят с сервера именем Material-иконки; рисуем их набором Iconsax (один набор на всё приложение).
IconData iconByName(String? name, {IconData fallback = Iconsax.weight_1}) {
  const map = <String, IconData>{
    'sports_mma': Iconsax.weight_1,
    'sports_kabaddi': Iconsax.people,
    'sports_martial_arts': Iconsax.flash_1,
    'sports_handball': Iconsax.flash_circle,
    'sports_gymnastics': Iconsax.activity,
    'sports_boxing': Iconsax.weight_1,
    'child_care': Iconsax.happyemoji,
    'fitness_center': Iconsax.weight,
    'flag': Iconsax.flag,
    'looks_one': Iconsax.medal,
    'military_tech': Iconsax.medal_star,
    'workspace_premium': Iconsax.crown_1,
    'emoji_events': Iconsax.cup,
    'local_fire_department': Iconsax.flash_1,
    'whatshot': Iconsax.flash_1,
    'calendar_month': Iconsax.calendar_1,
    'date_range': Iconsax.calendar_2,
    'event_available': Iconsax.calendar_tick,
    'wb_sunny': Iconsax.sun_1,
    'group_add': Iconsax.profile_add,
    'star': Iconsax.star_1,
    'self_improvement': Iconsax.health,
    'directions_run': Iconsax.activity,
  };
  return map[name] ?? fallback;
}

''' + s[b:]

a = s.index('/// Аватар:')
b = s.index('class SectionHeader')
s = s[:a] + '''/// Аватар: фото с сервера или инициалы на surface3. `square` — квадрат r12 (шапка главной), иначе круг.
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
      child: abs != null ? Image.network(abs, fit: BoxFit.cover, errorBuilder: (_, _, _) => _initials()) : _initials(),
    );
    final inner = square ? ClipRRect(borderRadius: BorderRadius.circular(12), child: img) : ClipOval(child: img);
    if (!ring) return inner;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.lime),
      child: Container(padding: const EdgeInsets.all(2), decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.bg), child: inner),
    );
  }

  Widget _initials() => Container(
        color: AppColors.surface3,
        alignment: Alignment.center,
        child: Text(initials, style: AppTheme.title(size * 0.36, w: FontWeight.w600)),
      );
}

''' + s[b:]

s = s.replace("padding: const EdgeInsets.fromLTRB(AppSizes.pad, 26, AppSizes.pad, 12)", "padding: const EdgeInsets.fromLTRB(AppSizes.pad, AppSizes.section, AppSizes.pad, 12)")
s = s.replace("style: AppTheme.head(19))),\n          if (action != null)", "style: AppTheme.title(18, w: FontWeight.w600))),\n          if (action != null)")
s = s.replace("child: Text(action!, style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),", "child: Text(action!, style: AppTheme.title(14, color: AppColors.lime)),")
s = s.replace("decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.card, border: Border.all(color: AppColors.border)),\n              child: Icon(icon, size: 38, color: AppColors.textSecondary),", "decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.surface2),\n              child: Icon(icon, size: 36, color: AppColors.text3),")
s = s.replace("Text(text, textAlign: TextAlign.center, style: AppTheme.head(18))", "Text(text, textAlign: TextAlign.center, style: AppTheme.title(18, w: FontWeight.w600))")
s = s.replace("icon: Icons.wifi_off_rounded,", "icon: Iconsax.wifi,")
s = s.replace("Color.lerp(AppColors.card, AppColors.cardHigh, _c.value)", "Color.lerp(AppColors.surface2, AppColors.surface3, _c.value)")
s = s.replace("this.radius = AppSizes.radius})", "this.radius = AppSizes.rCard})")

a = s.index('/// Мягкое красное свечение')
b = s.index('/// Круглая эмблема')
s = s[:a] + s[b:]

a = s.index('/// Круглая эмблема')
b = s.index('/// Конфетти')
s = s[:a] + '''/// Эмблема зала: логотип из админки (`logo_url`), пока его нет или он не загрузился — «BF» Display на лайме.
class BrandEmblem extends StatelessWidget {
  final String? logoUrl;
  final double size;
  const BrandEmblem({super.key, this.logoUrl, this.size = 96});

  @override
  Widget build(BuildContext context) {
    final url = absoluteUrl(logoUrl);
    final fallback = Text('BF', style: AppTheme.display(size * 0.42, color: AppColors.onLime));
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(size * 0.28), gradient: AppColors.limeGrad),
      alignment: Alignment.center,
      child: url == null ? fallback : Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
    );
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
      Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(size, w: FontWeight.w600))),
    ]);
  }
}

''' + s[b:]
s = s.replace("colors: [AppColors.primary, AppColors.gold, Colors.white, AppColors.flame],", "colors: const [AppColors.lime, AppColors.warm, Colors.white, AppColors.hot],")
s = s.replace("showDragHandle: true,\n    backgroundColor: AppColors.card,", "showDragHandle: true,\n    backgroundColor: AppColors.surface1,")
s = s.replace("child: Row(children: [Expanded(child: Text(title, style: AppTheme.head(28))), ?trailing]),", "child: Row(children: [Expanded(child: Text(title.toUpperCase(), style: AppTheme.display(36))), ?trailing]),")
s = s.replace("decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),", "decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),")
s = s.replace("style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)", "style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w500)")
open(p, 'w', encoding='utf-8').write(s)

p = base + 'lib/core/widgets/forms.dart'
s = open(p, encoding='utf-8').read()
a = s.index('/// Карточка-выбор')
b = s.index('/// Круглые кнопки')
s = s[:a] + '''/// Карточка-выбор (опыт, цель, секции) — строка списка; выбранная: лаймовая обводка и галка справа.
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
    return ListRow(icon: icon, title: label, subtitle: sub, selected: selected, showCheck: true, onTap: onTap, height: 72);
  }
}

''' + s[b:]
s = s.replace("import 'pressable.dart';", "import 'pressable.dart';\nimport 'sport.dart';")
s = s.replace("import 'package:flutter/services.dart';", "import 'package:flutter/services.dart';\nimport 'package:iconsax_flutter/iconsax_flutter.dart';")
s = s.replace("decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.cardHigh, border: Border.all(color: AppColors.border)),", "decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.surface3),")
s = s.replace("style: AppTheme.head(38)", "style: AppTheme.display(40)")
s = s.replace("decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(AppSizes.radius), border: Border.all(color: AppColors.border)),\n      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [\n        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),", "decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),\n      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [\n        Text(label, style: AppTheme.caption.copyWith(fontSize: 14)),")
s = s.replace("child: Text(label, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600))", "child: Text(label, style: AppTheme.title(14))")
s = s.replace("padding: const EdgeInsets.only(left: 4, bottom: 8)", "padding: const EdgeInsets.only(bottom: 8)")
s = s.replace("style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),\n        decoration: InputDecoration(hintText: hint, prefixIcon: prefix),", "style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w400),\n        decoration: InputDecoration(hintText: hint, prefixIcon: prefix, suffixIcon: suffix),")
s = s.replace("  final Widget? prefix;\n", "  final Widget? prefix;\n  final Widget? suffix;\n")
s = s.replace("    this.prefix,\n", "    this.prefix,\n    this.suffix,\n")
s = s.replace("colorScheme: ColorScheme.dark(primary: AppColors.primary, surface: AppColors.card)", "colorScheme: const ColorScheme.dark(primary: AppColors.lime, onPrimary: AppColors.onLime, surface: AppColors.surface1)")
s = s.replace("padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),\n          decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(AppSizes.radiusSmall), border: Border.all(color: AppColors.border)),", "height: AppSizes.cta,\n          padding: const EdgeInsets.symmetric(horizontal: 16),\n          decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rField), border: Border.all(color: AppColors.stroke)),")
s = s.replace("style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: value == null ? AppColors.textSecondary : AppColors.text)", "style: TextStyle(fontSize: 16, color: value == null ? AppColors.text3 : AppColors.text)")
s = s.replace("const Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.textSecondary)", "const Icon(Iconsax.calendar_1, size: 20, color: AppColors.text3)")
a = s.index('/// Переключатель из двух-трёх')
s = s[:a] + '''/// Переключатель из двух-трёх вариантов (пол, язык, период): те же лаймовые чипы, что и у фильтров.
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
'''
open(p, 'w', encoding='utf-8').write(s)
