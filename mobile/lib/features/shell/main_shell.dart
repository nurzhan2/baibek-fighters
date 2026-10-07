import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../controllers/home_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';

/// Нижняя навигация: Главная · Расписание · QR (центральная круглая кнопка) · Прогресс · Профиль.
class MainShell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const MainShell({super.key, required this.shell});

  void _select(BuildContext context, int branch) {
    if (branch == 0 && shell.currentIndex != 0) context.read<HomeController>().reload(silent: true);
    shell.goBranch(branch, initialLocation: branch == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;
    final items = [
      (Icons.home_rounded, Icons.home_outlined, s.navHome, 0),
      (Icons.calendar_month_rounded, Icons.calendar_month_outlined, s.navSchedule, 1),
      null,
      (Icons.insights_rounded, Icons.insights_outlined, s.navProgress, 2),
      (Icons.person_rounded, Icons.person_outline_rounded, s.navProfile, 3),
    ];
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: SizedBox(
        height: AppSizes.navHeight + bottom,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFF111114).withValues(alpha: 0.97),
                border: const Border(top: BorderSide(color: AppColors.border, width: 0.8)),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(bottom: bottom),
            child: Row(children: [
              for (final it in items)
                Expanded(
                  child: it == null
                      ? const SizedBox()
                      : _NavItem(
                          selected: shell.currentIndex == it.$4,
                          icon: it.$1,
                          iconOff: it.$2,
                          label: it.$3,
                          onTap: () => _select(context, it.$4),
                        ),
                ),
            ]),
          ),
          Positioned(
            top: -AppSizes.qrButton * 0.38,
            left: 0,
            right: 0,
            child: Center(
              child: Pressable(
                onTap: () => context.push('/qr'),
                scale: 0.9,
                child: Container(
                  width: AppSizes.qrButton,
                  height: AppSizes.qrButton,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    border: Border.all(color: AppColors.bg, width: 5),
                    boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.55), blurRadius: 26, spreadRadius: 1)],
                  ),
                  child: const Icon(Icons.qr_code_2_rounded, size: 34),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final IconData iconOff;
  final String label;
  final VoidCallback onTap;
  const _NavItem({required this.selected, required this.icon, required this.iconOff, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textSecondary;
    return Pressable(
      onTap: onTap,
      scale: 0.88,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        AnimatedScale(scale: selected ? 1.12 : 1, duration: const Duration(milliseconds: 220), curve: Curves.easeOutBack, child: Icon(selected ? icon : iconOff, color: color, size: 26)),
        const SizedBox(height: 3),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: color)),
        const SizedBox(height: 2),
        AnimatedContainer(duration: const Duration(milliseconds: 220), width: selected ? 18 : 0, height: 3, decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(2))),
      ]),
    );
  }
}
