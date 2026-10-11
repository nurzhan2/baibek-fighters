import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../data/net_status.dart';
import '../../l10n/app_localizations.dart';
import '../motion.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Полоса над всем приложением: «нет интернета» / «сервер недоступен» / «связь восстановлена».
/// Стоит в `MaterialApp.builder`, поэтому видна на любом экране; контент под ней сдвигается вниз, а не перекрывается.
class NetBanner extends StatelessWidget {
  final NetStatus status;
  final Widget child;
  const NetBanner({super.key, required this.status, required this.child});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: status,
      builder: (context, _) {
        final visible = !status.isOnline || status.justRestored;
        final mq = MediaQuery.of(context);
        return Column(children: [
          AnimatedSize(
            duration: motionDuration(context, const Duration(milliseconds: 220)),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: visible ? _Bar(status: status, top: mq.padding.top) : const SizedBox(width: double.infinity),
          ),
          Expanded(child: visible ? MediaQuery.removePadding(context: context, removeTop: true, child: child) : child),
        ]);
      },
    );
  }
}

class _Bar extends StatelessWidget {
  final NetStatus status;
  final double top;
  const _Bar({required this.status, required this.top});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final restored = status.isOnline;
    final (IconData icon, String text, Color bg, Color fg) = switch (status.state) {
      _ when restored => (Iconsax.tick_circle_copy, s.netRestored, AppColors.lime, AppColors.onLime),
      NetState.serverDown => (Iconsax.cloud_cross_copy, s.netServerDown, AppColors.tileOrange, AppColors.bg),
      _ => (Iconsax.wifi_square_copy, s.netOffline, AppColors.surface3, Colors.white),
    };
    // текст на баннере — для скринридера объявляется как живой регион
    return Semantics(
      liveRegion: true,
      container: true,
      label: text,
      button: !restored,
      hint: restored ? null : s.retry,
      onTap: restored ? null : status.retry,
      excludeSemantics: true,
      child: Material(
        color: bg,
        child: InkWell(
          onTap: restored ? null : status.retry,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, top + 8, 8, 8),
            child: Row(children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(13, color: fg, w: FontWeight.w400).copyWith(height: 1.25)),
              ),
              if (!restored)
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(s.retry, style: AppTheme.title(13, color: fg, w: FontWeight.w500)),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
