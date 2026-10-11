import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/membership_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/client_features.dart';
import '../../models/models.dart';
import 'promo_field.dart';

enum _Phase { form, paying, success }

/// Покупка / продление. В демо — имитация оплаты с анимацией успеха (ТЗ 4.4).
class CheckoutScreen extends StatefulWidget {
  final int planId;
  const CheckoutScreen({super.key, required this.planId});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  _Phase _phase = _Phase.form;
  int? _forProfile;
  PromoQuote? _promo; // s18: проверенный сервером промокод
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));

  @override
  void initState() {
    super.initState();
    // прямой переход по ссылке /checkout/<id> без открытого каталога: тарифов ещё нет — грузим, а не «ошибка»
    final c = context.read<MembershipController>();
    if (c.plans.isEmpty && !c.loading) c.reload();
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _pay(MembershipController c, Plan plan) async {
    if (_phase != _Phase.form) return; // двойное нажатие
    final home = context.read<HomeController>();
    setState(() => _phase = _Phase.paying);
    try {
      // в демо даём «банковской» анимации прокрутиться
      final delay = kDemoMode ? Future<void>.delayed(const Duration(milliseconds: 1600)) : Future<void>.value();
      await c.buy(plan, forProfile: _forProfile, promoCode: _promo?.code);
      await delay;
      home.reload(silent: true); // даже если экран уже закрыт: платёж прошёл, главная должна это показать
      if (!mounted) return;
      setState(() => _phase = _Phase.success);
      _confetti.play();
    } catch (e) {
      if (!mounted) return;
      setState(() => _phase = _Phase.form);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<MembershipController>();
    final session = context.watch<SessionController>();
    final s = S.of(context);
    final plan = c.plans.where((p) => p.id == widget.planId).firstOrNull;
    if (plan == null) {
      final Widget body;
      if (c.plans.isEmpty && c.error == null) {
        // скелетон в форме сводки оплаты: карточка тарифа и кнопка
        body = const Padding(
          padding: EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 0),
          child: Column(children: [Skeleton(height: 210), SizedBox(height: 20), Skeleton(height: 76, radius: 14), Spacer(), Skeleton(height: AppSizes.cta, radius: AppSizes.rField), SizedBox(height: 16)]),
        );
      } else if (c.plans.isEmpty) {
        body = ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload);
      } else {
        body = EmptyState(
          icon: Iconsax.ticket_copy,
          text: s.s14PlanNotFound,
          action: SizedBox(width: 240, child: PrimaryButton(label: s.plansTitle, onTap: () => context.pushReplacement('/plans'))),
        );
      }
      return Scaffold(body: SafeArea(child: Column(children: [AppHeader(s.checkoutTitle), Expanded(child: body)])));
    }
    _forProfile ??= session.profileId;
    final discount = session.discountPercent;
    // промокод и реферальная скидка не суммируются: сумму с промокодом (уже лучшую из двух) считает сервер
    final total = _promo?.amount ?? (plan.price * (100 - discount) / 100).round();

    // пока идёт оплата, «назад» заблокирован: иначе экран закрылся бы посреди платежа без итога (s19)
    return PopScope(
      canPop: _phase != _Phase.paying,
      child: Scaffold(
      body: Stack(children: [
        SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: switch (_phase) {
              _Phase.form => _form(context, c, session, plan, total, discount, s),
              _Phase.paying => _Paying(label: s.paying, amount: formatMoney(total)),
              _Phase.success => _Success(plan: plan, title: s.paySuccess, sub: s.paySuccessSub, onDone: () => context.go('/home')),
            },
          ),
        ),
        ConfettiBurst(controller: _confetti),
      ]),
    ));
  }

  Widget _form(BuildContext context, MembershipController c, SessionController session, Plan plan, int total, int discount, S s) {
    return Column(key: const ValueKey('form'), children: [
      AppHeader(s.checkoutTitle),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 24),
          children: [
            // сводка: тариф, условия, итог крупным Display
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(plan.nameFor(session.lang), style: AppTheme.title(20)),
                const SizedBox(height: 6),
                Text('${plan.unlimited ? s.unlimited : s.visitsN(plan.visits!)} · ${s.daysN(plan.durationDays)}', style: AppTheme.caption.copyWith(fontSize: 14)),
                const SizedBox(height: 16),
                _line(plan.nameFor(session.lang), formatMoney(plan.price)),
                if (_promo != null && _promo!.discount > 0) ...[
                  const SizedBox(height: 10),
                  _line(_promo!.promoApplied ? s.s18PromoApplied(_promo!.code) : s.discountApplied(discount.toString()), '−${formatMoney(_promo!.discount)}', color: AppColors.warm),
                ] else if (discount > 0) ...[const SizedBox(height: 10), _line(s.discountApplied(discount.toString()), '−${formatMoney(plan.price - total)}', color: AppColors.warm)],
                const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(height: 1, color: AppColors.surface3)),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(s.payTotal, style: AppTheme.title(16, color: AppColors.text2)),
                  const SizedBox(width: 12),
                  Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text(formatMoney(total), style: AppTheme.display(34, color: AppColors.lime)))),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            PromoField(planId: plan.id, quote: _promo, onChanged: (q) => setState(() => _promo = q)),
            if (session.hasChildren) ...[
              SectionTitle(s.forProfile, padding: const EdgeInsets.fromLTRB(0, AppSizes.section, 0, 12)),
              for (final p in session.profiles)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListRow(
                    height: 72,
                    leading: Avatar(url: p.avatarUrl, initials: p.initials, size: 56),
                    title: p.isChild || p.firstName.isNotEmpty ? p.firstName : s.s18Me,
                    selected: _forProfile == p.id,
                    showCheck: true,
                    onTap: () => setState(() {
                      if (_forProfile != p.id) _promo = null; // лимиты промокода считаются на человека — проверяем заново
                      _forProfile = p.id;
                    }),
                  ),
                ),
            ],
            SectionTitle(s.s19PayMethod, padding: const EdgeInsets.fromLTRB(0, AppSizes.section, 0, 12)),
            // способ оплаты один, но оформлен как выбор (лайм-обводка + галка)
            ListRow(icon: Iconsax.card_copy, title: kDemoMode ? s.payMethodDemo : s.payMethodMock, selected: true, showCheck: true),
            const SizedBox(height: 10),
            Text(s.payCashHint, style: AppTheme.caption),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 16),
        child: PrimaryButton(label: s.payWith(formatMoney(total)), icon: Iconsax.lock_1_copy, onTap: () => _pay(c, plan)),
      ),
    ]);
  }

  Widget _line(String a, String b, {Color? color}) => Row(children: [
        Expanded(child: Text(a, style: AppTheme.title(15, color: color ?? AppColors.text2))),
        Flexible(child: Text(b, textAlign: TextAlign.end, style: AppTheme.title(15, color: color ?? AppColors.text, w: FontWeight.w500))),
      ]);
}

/// Состояние оплаты: лаймовое кольцо с суммой Display внутри.
class _Paying extends StatelessWidget {
  final String label;
  final String amount;
  const _Paying({required this.label, required this.amount});

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey('paying'),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 200,
          height: 200,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox(width: 200, height: 200, child: CircularProgressIndicator(strokeWidth: 8, color: AppColors.lime, backgroundColor: AppColors.surface2)),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 28), child: FittedBox(child: Text(amount, style: AppTheme.display(40)))),
          ]),
        ),
        const SizedBox(height: 28),
        Text(label, style: AppTheme.title(18, color: AppColors.text2)),
      ]),
    );
  }
}

class _Success extends StatelessWidget {
  final Plan plan;
  final String title;
  final String sub;
  final VoidCallback onDone;
  const _Success({required this.plan, required this.title, required this.sub, required this.onDone});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      key: const ValueKey('success'),
      padding: const EdgeInsets.all(AppSizes.pad),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Spacer(),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: Curves.elasticOut,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.lime),
            child: Icon(Icons.check_circle_rounded, size: 64, color: AppColors.onLime),
          ),
        ),
        const SizedBox(height: 32),
        Text(title.toUpperCase(), textAlign: TextAlign.center, style: AppTheme.display(56)),
        const SizedBox(height: 10),
        Text(sub, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 16, height: 1.4)),
        const SizedBox(height: 18),
        Text(plan.nameFor(Localizations.localeOf(context).languageCode), textAlign: TextAlign.center, style: AppTheme.title(18, color: AppColors.lime, w: FontWeight.w500)),
        const Spacer(),
        PrimaryButton(label: s.done, onTap: onDone),
      ]),
    );
  }
}
