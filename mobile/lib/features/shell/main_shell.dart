import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';

/// Таб-бар-плитки как у Sporty: Главная · Расписание · QR · Помощник · Прогресс. Профиль — по тапу на аватар.
/// Ветки shell: 0 главная, 1 расписание, 2 помощник, 3 прогресс, 4 профиль (без плитки).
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
    final cur = shell.currentIndex;
    final items = [
      BottomTileItem(icon: Iconsax.home_2_copy, label: s.navHome, selected: cur == 0, onTap: () => _select(context, 0)),
      BottomTileItem(icon: Iconsax.calendar_1_copy, label: s.navSchedule, selected: cur == 1, onTap: () => _select(context, 1)),
      BottomTileItem(icon: Iconsax.scan_barcode_copy, label: s.navQr, onTap: () => context.push('/qr')),
      if (ai) BottomTileItem(icon: Iconsax.magicpen_copy, label: s.navAi, ai: true, selected: cur == 2, onTap: () => _select(context, 2)),
      BottomTileItem(icon: Iconsax.chart_1_copy, label: s.navProgress, selected: cur == 3, onTap: () => _select(context, 3)),
    ];
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: BottomTiles(items: items),
    );
  }
}
