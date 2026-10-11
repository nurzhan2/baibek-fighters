import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../controllers/session_controller.dart';
import '../../controllers/subscription_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../data/api_client.dart';
import '../../l10n/app_localizations.dart';
import '../about/about_screen.dart';
import 'ai_widgets.dart';

/// Цена варианта: из стора, а если стор ничего не отдал — из статуса сервера в формате «2 490 ₸».
String planPrice(PlanOption o) => o.storePrice ?? (o.fallbackPrice > 0 ? formatMoney(o.fallbackPrice) : '—');

/// Пейволл подписки ИИ (docs/API.md §9b): что даёт ИИ, два тарифа, автопродление, восстановление, условия и политика.
class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  late final SubscriptionController _sub = context.read<SubscriptionController>();
  int _seen = 0;

  @override
  void initState() {
    super.initState();
    _seen = _sub.outcomeSeq;
    _sub.addListener(_onSub);
    // цены стора и свежий статус (пробный лимит, цены сервера) нужны при каждом открытии
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _sub.loadProducts();
      context.read<AiController>().refreshStatus();
    });
  }

  @override
  void dispose() {
    _sub.removeListener(_onSub);
    super.dispose();
  }

  void _onSub() {
    if (!mounted || _sub.outcomeSeq == _seen) return;
    _seen = _sub.outcomeSeq;
    final s = S.of(context);
    final o = _sub.outcome;
    switch (o) {
      case PurchaseOutcome.success:
      case PurchaseOutcome.restored:
        showSnack(context, o == PurchaseOutcome.success ? s.aiPaySuccess : s.aiPayRestored);
        if (context.canPop()) context.pop();
      case PurchaseOutcome.nothingToRestore:
        showSnack(context, s.aiPayNothing);
      case PurchaseOutcome.canceled:
        showSnack(context, s.aiPayCanceled);
      case PurchaseOutcome.pending:
        showSnack(context, s.aiPayPending);
      case PurchaseOutcome.storeUnavailable:
        showSnack(context, s.aiPayStoreUnavailable, error: true);
      case PurchaseOutcome.serverError:
        showSnack(context, _sub.outcomeDetail.startsWith('iap_') ? errorText(s, ApiException(400, _sub.outcomeDetail, '')) : s.aiPayServerError, error: true);
      case PurchaseOutcome.failed:
      case null:
        showSnack(context, s.aiPayFailed, error: true);
    }
  }

  void _openDoc(String key, String url) {
    final session = context.read<SessionController>();
    final hasText = session.config.doc(kGymDocs[key]!, session.lang).trim().isNotEmpty;
    // сначала свои документы зала из админки; нет текста — ссылки с сервера; совсем ничего — экран «документ не заполнен»
    if (!hasText && url.isNotEmpty) {
      openExternal(context, url);
    } else {
      context.push('/doc/$key');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final sub = context.watch<SubscriptionController>();
    final ai = context.watch<AiController>();
    final options = sub.options;
    final selected = options.firstWhere((o) => o.id == sub.selected, orElse: () => options.last);
    final status = ai.status;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          AppHeader(s.aiPayTitle, onBack: () => context.canPop() ? context.pop() : context.go('/assistant')),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 24),
              children: [
                _Hero(s: s),
                const SizedBox(height: 14),
                if (!ai.hasAccess) _FreeNote(left: status.free.foodPhotosLeft, s: s),
                const SizedBox(height: 14),
                _Benefits(s: s),
                const SizedBox(height: 20),
                if (ai.hasAccess)
                  _ActiveNote(s: s)
                else ...[
                  for (final o in options) ...[
                    _PlanCard(option: o, selected: o.id == selected.id, s: s, onTap: () => sub.select(o.id)),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    s.aiPayDisclosure(planPrice(selected), selected.isYear ? s.aiPeriodYear : s.aiPeriodMonth),
                    // условия автопродления обязаны читаться (требование сторов): text2, не text3
                    style: AppTheme.caption.copyWith(fontSize: 12, height: 1.4, color: AppColors.text2),
                  ),
                ],
                const SizedBox(height: 14),
                Center(child: _LinkText(label: s.aiPayRestore, onTap: sub.busy ? null : sub.restore, loading: sub.restoring)),
                const SizedBox(height: 6),
                Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 18, runSpacing: 2, children: [
                  _LinkText(label: s.aiPayTerms, onTap: () => _openDoc('offer', status.legal.termsUrl), small: true),
                  _LinkText(label: s.aiPayPrivacy, onTap: () => _openDoc('privacy', status.legal.privacyUrl), small: true),
                ]),
              ],
            ),
          ),
          // CTA закреплён внизу: на низких экранах и при крупном шрифте он всегда под рукой
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 12),
            child: ai.hasAccess
                ? SecondaryButton(label: s.aiSubManage, icon: Iconsax.setting_2_copy, onTap: () => openExternal(context, manageSubscriptionUrl()))
                : PrimaryButton(label: s.aiPayCta, icon: Iconsax.magicpen_copy, loading: sub.busy && !sub.restoring, onTap: sub.busy ? null : sub.buy),
          ),
        ]),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final S s;
  const _Hero({required this.s});

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      IconBadge(Iconsax.magicpen_copy, size: 64, color: AppColors.lime),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.aiPayTitle.toUpperCase(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.display(30)),
          const SizedBox(height: 4),
          Text(s.aiPaySub, style: AppTheme.caption.copyWith(fontSize: 14, height: 1.3)),
        ]),
      ),
    ]);
  }
}

class _FreeNote extends StatelessWidget {
  final int left;
  final S s;
  const _FreeNote({required this.left, required this.s});

  @override
  Widget build(BuildContext context) {
    final has = left > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(AppSizes.rField)),
      child: Row(children: [
        Icon(has ? Iconsax.camera_copy : Iconsax.lock_copy, size: 18, color: has ? AppColors.lime : AppColors.warm),
        const SizedBox(width: 10),
        Expanded(child: Text(has ? s.aiPayFreeLeft(left) : s.aiPayFreeOver, style: AppTheme.title(14, color: has ? AppColors.text : AppColors.warm, w: FontWeight.w400))),
      ]),
    );
  }
}

class _Benefits extends StatelessWidget {
  final S s;
  const _Benefits({required this.s});

  @override
  Widget build(BuildContext context) {
    final rows = [
      (Iconsax.camera_copy, s.aiBenefitPhoto, s.aiBenefitPhotoSub),
      (Iconsax.weight_1_copy, s.aiBenefitWorkout, s.aiBenefitWorkoutSub),
      (Iconsax.menu_board_copy, s.aiBenefitNutrition, s.aiBenefitNutritionSub),
      (Iconsax.message_text_copy, s.aiBenefitChat, s.aiBenefitChatSub),
    ];
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            IconBadge(rows[i].$1, size: 44, color: AppColors.lime),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(rows[i].$2, style: AppTheme.title(16, w: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(rows[i].$3, style: AppTheme.caption.copyWith(fontSize: 13, height: 1.3)),
              ]),
            ),
          ]),
        ],
      ]),
    );
  }
}

/// Карточка тарифа: выбран — лаймовая обводка; у годового — бейдж «Выгода N %».
class _PlanCard extends StatelessWidget {
  final PlanOption option;
  final bool selected;
  final S s;
  final VoidCallback onTap;
  const _PlanCard({required this.option, required this.selected, required this.s, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = option.isYear ? s.aiPayYearly : s.aiPayMonthly;
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface2,
          borderRadius: BorderRadius.circular(AppSizes.rCard),
          border: Border.all(color: selected ? AppColors.lime : Colors.transparent, width: 1.5),
        ),
        child: Row(children: [
          _Radio(on: selected),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(name, style: AppTheme.title(18, w: FontWeight.w500)),
                if (option.isYear && option.savePercent > 0) _SaveBadge(text: s.aiSaveBadge('${option.savePercent}')),
              ]),
              const SizedBox(height: 4),
              Text(option.isYear ? s.aiPayPerYear : s.aiPayPerMonth, style: AppTheme.caption.copyWith(fontSize: 13)),
            ]),
          ),
          const SizedBox(width: 10),
          Flexible(child: Text(planPrice(option), textAlign: TextAlign.end, maxLines: 2, style: AppTheme.display(24))),
        ]),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  final bool on;
  const _Radio({required this.on});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: on ? AppColors.lime : AppColors.text3, width: 2)),
      alignment: Alignment.center,
      child: on ? Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.limeGrad)) : null,
    );
  }
}

class _SaveBadge extends StatelessWidget {
  final String text;
  const _SaveBadge({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(gradient: AppColors.limeGrad, borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: AppTheme.title(12, color: AppColors.onLime, w: FontWeight.w500)),
    );
  }
}

class _ActiveNote extends StatelessWidget {
  final S s;
  const _ActiveNote({required this.s});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(children: [
        Icon(Iconsax.tick_circle_copy, color: AppColors.lime),
        const SizedBox(width: 12),
        Expanded(child: Text(s.aiPayActive, style: AppTheme.title(16, w: FontWeight.w500))),
      ]),
    );
  }
}

class _LinkText extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool small;
  final bool loading;
  const _LinkText({required this.label, required this.onTap, this.small = false, this.loading = false});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44), // зона нажатия не меньше 44
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (loading) ...[SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.lime)), const SizedBox(width: 8)],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: AppTheme.title(small ? 13 : 15, color: small ? AppColors.text2 : AppColors.text, w: FontWeight.w400).copyWith(decoration: TextDecoration.underline, decorationColor: AppColors.text3),
            ),
          ),
        ]),
      ),
    );
  }
}
