import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
      onTap: () => context.push('/assistant'),
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        CalorieRing(eaten: eaten, norm: ready ? norm!.kcal : 0, size: 84, stroke: 9, compact: true),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.aiCalToday.toUpperCase(), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            if (day == null)
              Text(s.assistantTitle, style: AppTheme.head(18))
            else if (ready)
              Text(s.aiKcalOf(formatNum(eaten), formatNum(norm!.kcal)), style: AppTheme.head(17))
            else
              Text(s.aiProfileIncomplete, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, height: 1.3)),
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.photo_camera_rounded, size: 15, color: AppColors.primary),
              const SizedBox(width: 6),
              Flexible(child: Text(s.aiSnap, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13))),
            ]),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
      ]),
    );
  }
}
