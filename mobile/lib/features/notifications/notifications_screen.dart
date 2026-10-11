import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/notifications_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../common/state_views.dart';
import '../common/ui_helpers.dart';

/// Лента уведомлений (ТЗ 4.5).
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    context.read<NotificationsController>().load();
  }

  /// Иконка по типу уведомления; цвет — только смысловой (тревога/успех/инфо), остальное лайм.
  (IconData, Color) _style(String kind) => switch (kind) {
    'low_visits' => (Iconsax.battery_empty_copy, AppColors.warm),
    'ending' => (Iconsax.timer_1_copy, AppColors.warm),
    'expired' => (Iconsax.calendar_remove_copy, AppColors.danger),
    'class' => (Iconsax.alarm_copy, AppColors.lime),
    'inactive' => (Iconsax.flash_1_copy, AppColors.warm),
    'schedule' => (Iconsax.calendar_edit_copy, AppColors.info),
    'cancellation' => (Iconsax.calendar_remove_copy, AppColors.danger),
    'waitlist' => (Iconsax.user_tick_copy, AppColors.success),
    'achievement' => (Iconsax.cup_copy, AppColors.warm),
    'referral' => (Iconsax.user_add_copy, AppColors.warm),
    'membership' => (Iconsax.tick_circle_copy, AppColors.success),
    _ => (Iconsax.notification_bing_copy, AppColors.lime),
  };

  String _time(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = context.watch<NotificationsController>();
    final lang = context.watch<SessionController>().lang;
    final s = S.of(context);

    // Плоский список: заголовок дня → его уведомления (items приходят от новых к старым).
    final rows = <Object>[];
    String? lastDay;
    for (final n in c.items) {
      final iso = isoDate(toAlmaty(n.createdAt));
      if (iso != lastDay) {
        rows.add(dayLabel(s, iso, lang));
        lastDay = iso;
      }
      rows.add(n);
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(
              s.notifTitle,
              trailing: c.unread > 0
                  ? RoundButton(
                      icon: Iconsax.tick_circle_copy,
                      tooltip: s.markAllRead,
                      onTap: () {
                        c.readAll();
                        context.read<HomeController>().reload(silent: true);
                      },
                    )
                  : null,
            ),
            Expanded(
              child: c.loading && c.items.isEmpty
                  ? const SkeletonList(count: 6, height: 84, circle: 48, padding: EdgeInsets.fromLTRB(AppSizes.pad, 14, AppSizes.pad, 0))
                  : RefreshIndicator(
                      color: AppColors.lime,
                      backgroundColor: AppColors.surface2,
                      onRefresh: () => refreshKeepingData(context, () => c.load(silent: true), error: () => c.error, hasData: () => c.items.isNotEmpty),
                      child: c.error != null && c.items.isEmpty
                          ? ScrollableFill(
                              child: ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.load),
                            )
                          : c.items.isEmpty
                          ? ScrollableFill(
                              child: EmptyState(icon: Iconsax.notification_copy, text: s.noNotifs, sub: s.noNotifsSub),
                            )
                          : ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40),
                              itemCount: rows.length,
                              itemBuilder: (_, i) {
                                final r = rows[i];
                                if (r is String) return SectionTitle(r, padding: const EdgeInsets.fromLTRB(0, 14, 0, 10));
                                final n = r as AppNotification;
                                final (icon, color) = _style(n.kind);
                                final renew = n.data['action'] == 'renew' || n.kind == 'expired';
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: AppCard(
                                    onTap: () {
                                      c.markRead(n);
                                      context.read<HomeController>().reload(silent: true);
                                    },
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        IconBadge(icon, size: 48, color: color),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                n.title,
                                                style: AppTheme.title(16, w: n.read ? FontWeight.w400 : FontWeight.w500, color: n.read ? AppColors.text2 : AppColors.text),
                                              ),
                                              if (n.body.isNotEmpty)
                                                Padding(
                                                  padding: const EdgeInsets.only(top: 4),
                                                  child: Text(n.body, style: AppTheme.caption.copyWith(fontSize: 14, height: 1.35)),
                                                ),
                                              const SizedBox(height: 6),
                                              Text(
                                                _time(toAlmaty(n.createdAt)),
                                                style: AppTheme.title(12, color: AppColors.text3, w: FontWeight.w400),
                                              ),
                                              if (renew) ...[const SizedBox(height: 12), PrimaryButton(label: s.renew, height: 44, onTap: () => context.push('/plans'))],
                                            ],
                                          ),
                                        ),
                                        // лаймовая точка — непрочитанное
                                        if (!n.read)
                                          Padding(
                                            padding: const EdgeInsets.only(left: 10, top: 6),
                                            child: Container(
                                              width: 10,
                                              height: 10,
                                              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.lime),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
