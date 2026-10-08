import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import 'ai_widgets.dart';

/// Карточка «Калории сегодня» (главная и Прогресс). Если ИИ выключен — не занимает места.
class CaloriesCard extends StatefulWidget {
  const CaloriesCard({super.key});

  @override
  State<CaloriesCard> createState() => _CaloriesCardState();
}

class _CaloriesCardState extends State<CaloriesCard> {
  @override
  void initState() {
    super.initState();
    final enabled = context.read<SessionController>().config.aiEnabled;
    if (enabled) context.read<AiController>().ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = context.select<SessionController, bool>((s) => s.config.aiEnabled);
    if (!enabled) return const SizedBox.shrink();
    final s = S.of(context);
    final c = context.watch<AiController>();
    final day = c.isToday ? c.day : null;
    final norm = day?.norm;
    final eaten = day?.totals.kcal ?? 0;
    final ready = norm?.ready == true;
    return AppCard(
      onTap: () => context.go('/assistant'),
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        CalorieRing(eaten: eaten, norm: ready ? norm!.kcal : 0, size: 72, stroke: 8, compact: true),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.aiCalToday, style: AppTheme.title(18)),
            const SizedBox(height: 2),
            if (day == null)
              Text(s.assistantTitle, style: AppTheme.caption.copyWith(fontSize: 14))
            else if (ready)
              Text(s.aiKcalOf(formatNum(eaten), formatNum(norm!.kcal)), style: AppTheme.caption.copyWith(fontSize: 14))
            else
              Text(s.aiProfileIncomplete, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 13)),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Iconsax.camera_copy, size: 16, color: AppColors.lime),
              const SizedBox(width: 6),
              Flexible(child: Text(s.aiSnap, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(13, color: AppColors.lime))),
            ]),
          ]),
        ),
        const Icon(Iconsax.arrow_right_3_copy, size: 20, color: AppColors.text2),
      ]),
    );
  }
}
