import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../core/errors.dart';
import '../core/format.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_sizes.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/common.dart';
import '../core/widgets/pressable.dart';
import '../data/api_client.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import 'models.dart';

/// Способ оплаты по-человечески (касса за день, чек).
String saleMethodLabel(S s, String m) => switch (m) {
      'cash' => s.stMethodCash,
      'kaspi_transfer' || 'transfer' || 'kaspi_manual' => s.stMethodKaspiTransfer,
      'kaspi_qr' => s.stMethodKaspiQr,
      _ => s.stMethodOnline,
    };

IconData saleMethodIcon(String m) => switch (m) {
      'cash' => Iconsax.money_3_copy,
      'kaspi_qr' => Iconsax.scan_barcode_copy,
      'kaspi_transfer' || 'transfer' || 'kaspi_manual' => Iconsax.card_send_copy,
      _ => Iconsax.mobile_copy,
    };

/// Причина красного экрана — короткая и понятная администратору.
String reasonText(S s, ScanResult r) => switch (r.code) {
      'qr_invalid' => s.stReasonQrInvalid,
      'qr_expired' => s.stReasonQrExpired,
      'qr_used' => s.stReasonQrUsed,
      'not_found' || 'client_not_found' => s.stReasonNotFound,
      'no_membership' => s.stReasonNoMembership,
      'expired' => s.stReasonExpired,
      'no_visits' => s.stReasonNoVisits,
      'already_checked_in' => s.stReasonAlready,
      'other_section' => s.stReasonOtherSection,
      'forbidden' => s.stForbidden,
      _ => r.message.isNotEmpty ? r.message : s.errorGeneric,
    };

/// Ошибки staff-API поверх общих.
String staffErrorText(S s, Object e) {
  if (e is ApiException) {
    switch (e.code) {
      case 'bad_credentials':
        return s.stBadCredentials;
      case 'too_many_attempts':
        return s.stTooMany;
      case 'forbidden':
        return e.message.isNotEmpty ? e.message : s.stForbidden;
    }
  }
  return errorText(s, e);
}

void showStaffError(BuildContext context, Object e) => showSnack(context, staffErrorText(S.of(context), e), error: true);

/// «осталось 7 из 12 · до 29 окт» / «безлимит · до …».
String membershipLine(S s, Membership m, String lang) {
  final left = m.unlimited ? s.stUnlimited : '${m.visitsLeft ?? 0} / ${m.visitsTotal ?? 0}';
  final until = m.endsOn == null ? '' : ' · ${s.stUntil(Fmt.dayMonthShort(parseDate(m.endsOn!), lang))}';
  return '$left$until';
}

Color membershipColor(Membership? m) => switch (m?.status) {
      'active' => AppColors.success,
      'exhausted' => AppColors.warm,
      'expired' => AppColors.danger,
      _ => AppColors.text3,
    };

/// Строка клиента: аватар/инициалы, имя, абонемент; бейдж-точка статуса абонемента.
class ClientRow extends StatelessWidget {
  final StaffClient client;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  const ClientRow({super.key, required this.client, this.subtitle, this.trailing, this.onTap, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final m = client.membership;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _Row(
        selected: selected,
        onTap: onTap,
        leading: Avatar(url: client.avatarUrl, initials: client.initials, size: 52),
        dot: membershipColor(m),
        title: client.name.isEmpty ? '—' : client.name,
        subtitle: subtitle ?? (m == null ? s.stNoMembership : '${m.name} · ${membershipLine(s, m, lang)}'),
        trailing: trailing ?? (client.isChild ? const Icon(Iconsax.happyemoji_copy, size: 20, color: AppColors.text2) : null),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final Widget leading;
  final Color? dot;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  const _Row({required this.leading, this.dot, required this.title, required this.subtitle, this.trailing, this.onTap, this.selected = false});

  @override
  Widget build(BuildContext context) {
    final row = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      constraints: const BoxConstraints(minHeight: 76),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(AppSizes.rCard),
        border: Border.all(color: selected ? AppColors.lime : Colors.transparent, width: 1.5),
      ),
      child: Row(children: [
        SizedBox(
          width: 52,
          height: 52,
          child: Stack(clipBehavior: Clip.none, children: [
            leading,
            if (dot != null)
              Positioned(
                right: -1,
                bottom: -1,
                child: Container(width: 16, height: 16, decoration: BoxDecoration(shape: BoxShape.circle, color: dot, border: Border.all(color: AppColors.surface2, width: 3))),
              ),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(17)),
            const SizedBox(height: 2),
            Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 13)),
          ]),
        ),
        if (trailing != null) Padding(padding: const EdgeInsets.only(left: 10), child: trailing),
      ]),
    );
    return onTap == null ? row : Pressable(onTap: onTap, scale: 0.98, child: row);
  }
}

/// Простая строка «иконка · текст · значение» внутри карточки (касса по способам, чек).
class KeyValueRow extends StatelessWidget {
  final IconData? icon;
  final String label;
  final String value;
  final bool strong;
  const KeyValueRow({super.key, this.icon, required this.label, required this.value, this.strong = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(children: [
        if (icon != null) ...[Icon(icon, size: 20, color: AppColors.text2), const SizedBox(width: 10)],
        Expanded(child: Text(label, style: AppTheme.title(15, color: AppColors.text2))),
        Text(value, style: strong ? AppTheme.display(22) : AppTheme.title(15, w: FontWeight.w500)),
      ]),
    );
  }
}

/// Подтверждение действия (отметка вручную, оплата). true — подтвердили.
Future<bool> confirmAction(BuildContext context, {required String title, String? body, required String action, IconData icon = Iconsax.tick_circle_copy}) async {
  final res = await showAppSheet<bool>(
    context,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Container(width: 64, height: 64, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.surface3), child: Icon(icon, size: 30, color: AppColors.lime))),
        const SizedBox(height: 14),
        Text(title, textAlign: TextAlign.center, style: AppTheme.title(20, w: FontWeight.w500)),
        if (body != null) ...[const SizedBox(height: 8), Text(body, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 15))],
        const SizedBox(height: 20),
        PrimaryButton(label: action, onTap: () => Navigator.of(ctx).pop(true)),
        const SizedBox(height: 10),
        SecondaryButton(label: S.of(ctx).cancel, onTap: () => Navigator.of(ctx).pop(false)),
      ]),
    ),
  );
  return res ?? false;
}

/// Метка «Демо-режим» — чтобы тренер на показе не принял демо-данные за настоящие.
class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: AppColors.warm.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(8)),
        child: Text(S.of(context).stDemoBadge, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(12, color: AppColors.warm)),
      );
}
