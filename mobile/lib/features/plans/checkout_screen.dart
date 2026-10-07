import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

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
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _pay(MembershipController c, Plan plan) async {
    setState(() => _phase = _Phase.paying);
    try {
      // в демо даём «банковской» анимации прокрутиться
      final delay = kDemoMode ? Future<void>.delayed(const Duration(milliseconds: 1600)) : Future<void>.value();
      await c.buy(plan, forProfile: _forProfile);
      await delay;
      if (!mounted) return;
      setState(() => _phase = _Phase.success);
      _confetti.play();
      context.read<HomeController>().reload(silent: true);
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
      return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.error_outline_rounded, text: s.errorGeneric));
    }
    _forProfile ??= session.profileId;
    final discount = session.discountPercent;
    final total = (plan.price * (100 - discount) / 100).round();

    return Scaffold(
      appBar: _phase == _Phase.form ? AppBar(title: Text(s.checkoutTitle)) : null,
      body: Stack(children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          child: switch (_phase) {
            _Phase.form => _form(context, c, session, plan, total, discount, s),
            _Phase.paying => _Paying(label: s.paying),
            _Phase.success => _Success(plan: plan, title: s.paySuccess, sub: s.paySuccessSub, onDone: () => context.go('/home')),
          },
        ),
        ConfettiBurst(controller: _confetti),
      ]),
    );
  }

  Widget _form(BuildContext context, MembershipController c, SessionController session, Plan plan, int total, int discount, S s) {
    return ListView(
      key: const ValueKey('form'),
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 40),
      children: [
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(plan.name, style: AppTheme.head(20)),
            const SizedBox(height: 8),
            Text('${plan.unlimited ? s.unlimited : s.visitsN(plan.visits!)} · ${s.daysN(plan.durationDays)}', style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          ]),
        ),
        if (session.hasChildren) ...[
          const SizedBox(height: 18),
          Text(s.forProfile, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final p in session.profiles)
              Pressable(
                onTap: () => setState(() => _forProfile = p.id),
                scale: 0.94,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.fromLTRB(6, 5, 16, 5),
                  decoration: BoxDecoration(color: _forProfile == p.id ? AppColors.primary : AppColors.card, borderRadius: BorderRadius.circular(30), border: Border.all(color: _forProfile == p.id ? AppColors.primary : AppColors.border)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [Avatar(url: p.avatarUrl, initials: p.initials, size: 34), const SizedBox(width: 8), Text(p.firstName, style: const TextStyle(fontWeight: FontWeight.w700))]),
                ),
              ),
          ]),
        ],
        const SizedBox(height: 18),
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(children: [
            _line(plan.name, formatMoney(plan.price)),
            if (discount > 0) ...[const SizedBox(height: 10), _line(s.discountApplied(discount.toString()), '−${formatMoney(plan.price - total)}', color: AppColors.gold)],
            const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(height: 1)),
            Row(children: [Expanded(child: Text(s.payTotal, style: AppTheme.head(17))), Text(formatMoney(total), style: AppTheme.head(24, color: AppColors.primary))]),
          ]),
        ),
        const SizedBox(height: 18),
        AppCard(
          padding: const EdgeInsets.all(16),
          borderColor: AppColors.primary,
          child: Row(children: [
            Container(width: 44, height: 44, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primary), child: const Icon(Icons.credit_card_rounded)),
            const SizedBox(width: 14),
            Expanded(child: Text(kDemoMode ? s.payMethodDemo : s.payMethodMock, style: const TextStyle(fontWeight: FontWeight.w700))),
            const Icon(Icons.check_circle_rounded, color: AppColors.primary),
          ]),
        ),
        const SizedBox(height: 10),
        Text(s.payCashHint, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        const SizedBox(height: 24),
        PrimaryButton(label: s.payWith(formatMoney(total)), icon: Icons.lock_rounded, onTap: () => _pay(c, plan)),
      ],
    );
  }

  Widget _line(String a, String b, {Color? color}) => Row(children: [
        Expanded(child: Text(a, style: TextStyle(color: color ?? AppColors.textSecondary, fontWeight: FontWeight.w600))),
        Text(b, style: TextStyle(fontWeight: FontWeight.w800, color: color)),
      ]);
}

class _Paying extends StatelessWidget {
  final String label;
  const _Paying({required this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const ValueKey('paying'),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(width: 90, height: 90, child: CircularProgressIndicator(strokeWidth: 6, color: AppColors.primary)),
        const SizedBox(height: 28),
        Text(label, style: AppTheme.head(18)),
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
    return SafeArea(
      key: const ValueKey('success'),
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.pad),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Spacer(),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.success, boxShadow: [BoxShadow(color: AppColors.success.withValues(alpha: 0.5), blurRadius: 50, spreadRadius: 4)]),
              child: const Icon(Icons.check_rounded, size: 92),
            ),
          ),
          const SizedBox(height: 32),
          Text(title, style: AppTheme.head(30)),
          const SizedBox(height: 10),
          Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, fontSize: 16, height: 1.4)),
          const SizedBox(height: 18),
          Text(plan.name, style: AppTheme.head(18, color: AppColors.gold)),
          const Spacer(),
          PrimaryButton(label: s.done, onTap: onDone),
        ]),
      ),
    );
  }
}
