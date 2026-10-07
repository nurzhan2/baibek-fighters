import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
import '../../l10n/app_localizations.dart';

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

  (IconData, Color) _style(String kind) => switch (kind) {
        'low_visits' => (Icons.battery_2_bar_rounded, AppColors.warning),
        'ending' => (Icons.hourglass_bottom_rounded, AppColors.warning),
        'expired' => (Icons.event_busy_rounded, AppColors.danger),
        'class' => (Icons.alarm_rounded, AppColors.primary),
        'inactive' => (Icons.local_fire_department_rounded, AppColors.flame),
        'schedule' => (Icons.edit_calendar_rounded, AppColors.frozen),
        'cancellation' => (Icons.event_busy_rounded, AppColors.danger),
        'waitlist' => (Icons.how_to_reg_rounded, AppColors.success),
        'freeze' => (Icons.ac_unit_rounded, AppColors.frozen),
        'achievement' => (Icons.emoji_events_rounded, AppColors.gold),
        'referral' => (Icons.group_add_rounded, AppColors.gold),
        'membership' => (Icons.check_circle_rounded, AppColors.success),
        _ => (Icons.campaign_rounded, AppColors.primary),
      };

  @override
  Widget build(BuildContext context) {
    final c = context.watch<NotificationsController>();
    final lang = context.watch<SessionController>().lang;
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.notifTitle),
        actions: [
          if (c.unread > 0)
            TextButton(
              onPressed: () {
                c.readAll();
                context.read<HomeController>().reload(silent: true);
              },
              child: Text(s.markAllRead, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
      body: c.loading && c.items.isEmpty
          ? const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Column(children: [Skeleton(height: 84), SizedBox(height: 10), Skeleton(height: 84)]))
          : c.error != null && c.items.isEmpty
              ? ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.load)
              : c.items.isEmpty
                  ? EmptyState(icon: Icons.notifications_none_rounded, text: s.noNotifs, sub: s.noNotifsSub)
                  : RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: () => c.load(silent: true),
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 40),
                        itemCount: c.items.length,
                        itemBuilder: (_, i) {
                          final n = c.items[i];
                          final (icon, color) = _style(n.kind);
                          final renew = n.data['action'] == 'renew' || n.kind == 'expired';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: AppCard(
                              onTap: () {
                                c.markRead(n);
                                context.read<HomeController>().reload(silent: true);
                              },
                              padding: const EdgeInsets.all(14),
                              borderColor: n.read ? null : color.withValues(alpha: 0.6),
                              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.15)), child: Icon(icon, color: color)),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(children: [
                                      Expanded(child: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w600 : FontWeight.w800, fontSize: 15))),
                                      if (!n.read) Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
                                    ]),
                                    if (n.body.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(n.body, style: const TextStyle(color: AppColors.textSecondary, height: 1.35))),
                                    const SizedBox(height: 6),
                                    Text(Fmt.dateTime(toAlmaty(n.createdAt), lang), style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                                    if (renew) ...[
                                      const SizedBox(height: 10),
                                      Pressable(
                                        onTap: () => context.push('/plans'),
                                        scale: 0.95,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                                          decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
                                          child: Text(s.renew, style: AppTheme.head(13, w: FontWeight.w700)),
                                        ),
                                      ),
                                    ],
                                  ]),
                                ),
                              ]),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
