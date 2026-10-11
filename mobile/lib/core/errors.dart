import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../l10n/app_localizations.dart';
import 'theme/app_colors.dart';
import 'theme/app_sizes.dart';

/// Человекочитаемый текст ошибки на языке интерфейса; для неизвестных кодов — сообщение сервера.
String errorText(S s, Object e) {
  if (e is ApiException) {
    if (e.isNetwork) return s.errorNetwork;
    switch (e.code) {
      case 'otp_invalid':
        return s.errOtpInvalid;
      case 'phone_invalid':
        return s.errPhoneInvalid;
      case 'otp_too_often':
        return s.errOtpTooOften;
      case 'no_membership':
        return s.errNoMembership;
      case 'already_booked':
        return s.errAlreadyBooked;
      case 'class_cancelled':
        return s.errClassCancelled;
      case 'class_started':
        return s.errClassStarted;
      case 'too_late_to_cancel':
        return s.errTooLate;
      case 'referral_invalid':
        return s.errReferralInvalid;
      case 'already_rated':
        return s.errAlreadyRated;
      case 'provider_unavailable':
        return s.errProviderUnavailable;
      case 'membership_inactive':
        return s.errMembershipInactive;
      case 'already_checked_in':
        return s.errAlreadyCheckedIn;
      case 'ai_disabled':
        return s.errAiDisabled;
      case 'ai_limit':
        return s.errAiLimit;
      case 'ai_provider_error':
        return s.errAiProvider;
      case 'profile_incomplete':
        return s.errProfileIncomplete;
      case 'bad_image':
        return s.errBadImage;
      case 'ai_subscription_required':
        return s.errAiSubscriptionRequired;
      case 'ai_plan_limit':
        return s.errAiPlanLimit;
      case 'no_equipment':
        return s.errNoEquipment;
      case 'iap_invalid':
        return s.errIapInvalid;
      case 'iap_taken':
        return s.errIapTaken;
      case 'iap_store_error':
        return s.errIapStore;
      case 'iap_not_configured':
        return s.errIapNotConfigured;
      case 'consent_required':
        return s.errConsentRequired;
      case 'parent_consent_required':
        return s.errParentConsentRequired;
      case 'iap_nothing_to_restore':
        return s.aiPayNothing;
      // s18: промокоды, подарки, турниры
      case 'promo_not_found':
        return s.errPromoNotFound;
      case 'promo_expired':
        return s.errPromoExpired;
      case 'promo_not_started':
        return s.errPromoNotStarted;
      case 'promo_inactive':
        return s.errPromoInactive;
      case 'promo_not_applicable':
        return s.errPromoNotApplicable;
      case 'promo_exhausted':
        return s.errPromoExhausted;
      case 'promo_used':
        return s.errPromoUsed;
      case 'promo_new_only':
        return s.errPromoNewOnly;
      case 'gift_not_found':
        return s.errGiftNotFound;
      case 'gift_redeemed':
        return s.errGiftRedeemed;
      case 'gift_expired':
        return s.errGiftExpired;
      case 'apply_closed':
        return s.errApplyClosed;
      case 'entry_confirmed':
        return s.errEntryConfirmed;
      case 'tournament_not_found':
      case 'entry_not_found':
        return s.errTournamentNotFound;
      case 'gift_plan_missing':
        return s.errGiftPlanMissing;
      case 'too_many_children':
        return s.errTooManyChildren;
    }
    return e.message.isNotEmpty ? e.message : s.errorGeneric;
  }
  return s.errorGeneric;
}

void showSnack(BuildContext context, String text, {bool error = false}) {
  // из листа (bottom sheet/диалог) обычный SnackBar прячется ЗА листом — показываем тост в корневом Overlay поверх всего
  if (ModalRoute.of(context) is PopupRoute) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay != null) {
      late OverlayEntry entry;
      entry = OverlayEntry(
        builder: (ctx) => Positioned(
          left: 16,
          right: 16,
          bottom: MediaQuery.viewInsetsOf(ctx).bottom + 24,
          child: IgnorePointer(
            child: Material(
              color: AppColors.surface3,
              elevation: 6,
              borderRadius: BorderRadius.circular(AppSizes.rField),
              child: Padding(padding: const EdgeInsets.all(16), child: Text(text, style: const TextStyle(color: AppColors.text))),
            ),
          ),
        ),
      );
      overlay.insert(entry);
      Future<void>.delayed(Duration(seconds: error ? 4 : 2), () {
        if (entry.mounted) entry.remove();
      });
      return;
    }
  }
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(text), duration: Duration(seconds: error ? 4 : 2)));
}

void showError(BuildContext context, Object e) => showSnack(context, errorText(S.of(context), e), error: true);
