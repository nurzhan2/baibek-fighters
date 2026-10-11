import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/widgets/floating_tab_bar.dart';
import '../../l10n/app_localizations.dart';
import '../common/consent_sheet.dart';

/// Плавающий таб-бар-остров: Главная · Занятия · ИИ · Прогресс + отдельная круглая кнопка QR. Профиль — по тапу на аватар.
/// Ветки shell: 0 главная, 1 расписание, 2 помощник, 3 прогресс, 4 профиль (без вкладки).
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
    final ai = context.select<SessionController, bool>((c) => c.config.aiEnabled);
    // вкладка → ветка shell (без ИИ вкладок три)
    final branches = [0, 1, if (ai) 2, 3];
    final items = [
      FloatingTabItem(icon: Iconsax.home_2_copy, label: s.navHome),
      FloatingTabItem(icon: Iconsax.calendar_1_copy, label: s.navSchedule),
      if (ai) FloatingTabItem(icon: Iconsax.magicpen_copy, label: s.navAi),
      FloatingTabItem(icon: Iconsax.chart_1_copy, label: s.navProgress),
    ];
    return ConsentGate(child: Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: FloatingTabBar(
        items: items,
        current: branches.indexOf(shell.currentIndex),
        onSelect: (i) => _select(context, branches[i]),
        onQr: () => context.push('/qr'),
        qrLabel: s.navQr,
      ),
    ));
  }
}
