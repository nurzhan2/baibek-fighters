import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

String statusLabel(S s, Membership m) => switch (m.status) {
      'active' => s.statusActive,
      'frozen' => s.statusFrozen,
      'expired' => s.statusExpired,
      'exhausted' => s.statusExhausted,
      _ => s.statusClosed,
    };

Color statusColor(Membership m) => switch (m.status) {
      'active' => AppColors.success,
      'frozen' => AppColors.frozen,
      'exhausted' => AppColors.warning,
      'expired' => AppColors.danger,
      _ => AppColors.textSecondary,
    };

/// «Сегодня» / «Завтра» / «пн, 12 окт».
String dayLabel(S s, String iso, String lang) {
  final d = parseDate(iso);
  final today = almatyToday();
  if (d == today) return s.today;
  if (d == today.add(const Duration(days: 1))) return s.tomorrow;
  return '${Fmt.weekdayShort(d, lang)}, ${Fmt.dayMonthShort(d, lang)}';
}

/// «через 2 ч 15 мин» / «через 40 мин» / «уже начинается».
String untilText(S s, Duration d) {
  final total = d.inMinutes;
  if (total <= 0) return s.startingNow;
  final h = total ~/ 60;
  final m = total % 60;
  return h > 0 ? s.inHoursMin(h.toString(), m.toString()) : s.inMin(m.toString());
}

String experienceLabel(S s, String? v) => switch (v) {
      'newbie' => s.expNewbie,
      '1_3' => s.exp1_3,
      '3_plus' => s.exp3plus,
      'pro' => s.expPro,
      _ => s.notSet,
    };

String goalLabel(S s, String? v) => switch (v) {
      'lose_weight' => s.goalLose,
      'get_fit' => s.goalFit,
      'learn' => s.goalLearn,
      'compete' => s.goalCompete,
      _ => s.notSet,
    };

String methodLabel(S s, String m) => switch (m) {
      'cash' => s.methodCash,
      'transfer' => s.methodTransfer,
      'kaspi' || 'kaspi_manual' => s.methodKaspi,
      _ => s.methodOnline,
    };
