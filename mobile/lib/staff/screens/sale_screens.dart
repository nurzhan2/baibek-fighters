import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../controllers.dart';
import '../models.dart';
import '../repository.dart';
import '../widgets.dart';
import 'client_screens.dart';

/// Продажа / продление абонемента: клиент → тариф → способ оплаты → сумма → чек; клиенту уходит пуш.
class SaleScreen extends StatefulWidget {
  final StaffClient? client;
  const SaleScreen({super.key, this.client});

  @override
  State<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends State<SaleScreen> {
  // создаём сразу (не лениво): ленивое поле, впервые тронутое в dispose, читало бы context уже снятого экрана
  late final DataController<List<SalePlan>> _plans;

  @override
  void initState() {
    super.initState();
    _plans = DataController(context.read<StaffRepository>().plans);
    // без права продажи тарифы не запрашиваем: экран всё равно покажет отказ
    if (context.read<StaffSession>().can(Perm.sell)) _plans.reload();
  }
  late StaffClient? _client = widget.client;
  SalePlan? _plan;
  String _method = SaleMethod.cash;
  final _amount = TextEditingController();
  final _comment = TextEditingController();
  bool _busy = false;

  /// Одна продажа = один request_id: повтор после обрыва связи вернёт тот же чек, а не второй платёж.
  String _requestId = newRequestId();

  @override
  void dispose() {
    _plans.dispose();
    _amount.dispose();
    _comment.dispose();
    super.dispose();
  }

  int? get _sum => int.tryParse(_amount.text.replaceAll(RegExp(r'\D'), ''));
  bool get _ready => _client != null && _plan != null && _sum != null;

  void _pickPlan(SalePlan p) {
    HapticFeedback.selectionClick();
    setState(() {
      // другой тариф — другая продажа: прежний request_id вернул бы чек прошлой попытки
      if (_plan?.id != p.id) _requestId = newRequestId();
      _plan = p;
      _amount.text = formatNum(p.price);
    });
  }

  Future<void> _pickClient() async {
    final picked = await Navigator.of(context).push<StaffClient>(MaterialPageRoute(
      builder: (ctx) => ClientsScreen(onPick: (c) => Navigator.of(ctx).pop(c)),
    ));
    if (picked != null && mounted) {
      setState(() {
        if (_client?.id != picked.id) _requestId = newRequestId(); // другой клиент — другая продажа
        _client = picked;
      });
    }
  }

  Future<void> _submit() async {
    final s = S.of(context);
    if (!_ready || _busy) return;
    final ok = await confirmAction(
      context,
      title: s.stSellConfirm,
      body: s.stSellConfirmSub(_plan!.name, formatMoney(_sum!), saleMethodLabel(s, _method)),
      action: s.stSellDo(formatMoney(_sum!)),
      icon: saleMethodIcon(_method),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await context.read<StaffRepository>().sell(
            profileId: _client!.id,
            planId: _plan!.id,
            method: _method,
            amount: _sum,
            comment: _comment.text.trim(),
            requestId: _requestId,
          );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      _requestId = newRequestId();
      context.pushReplacement('/receipt', extra: r);
    } catch (e) {
      // сеть — request_id прежний: «Принять оплату» ещё раз безопасно
      if (mounted) showStaffError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    // прямой переход /sell без права «продажа» (тренер) — не форма, а понятный отказ
    if (!context.select<StaffSession, bool>((c) => c.can(Perm.sell))) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(child: Column(children: [AppHeader(s.stSellTitle), Expanded(child: EmptyState(icon: Iconsax.lock_1_copy, text: s.stForbidden))])),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(children: [
          AppHeader(s.stSellTitle),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
              Text(s.stSellClient, style: AppTheme.title(14)),
              const SizedBox(height: 8),
              if (_client == null)
                SecondaryButton(label: s.stSellChooseClient, icon: Iconsax.user_search_copy, onTap: _pickClient)
              else
                ClientRow(client: _client!, onTap: widget.client == null ? _pickClient : null, trailing: widget.client == null ? const Icon(Iconsax.repeat_copy, size: 20, color: AppColors.text2) : null),
              const SizedBox(height: 10),
              Text(s.stSellPlan, style: AppTheme.title(14)),
              const SizedBox(height: 8),
              ListenableBuilder(
                listenable: _plans,
                builder: (context, _) {
                  final plans = _plans.data;
                  if (plans == null && _plans.error != null) return ErrorState(message: staffErrorText(s, _plans.error!), retryLabel: s.retry, onRetry: _plans.reload);
                  if (plans == null) return const Column(children: [Skeleton(height: 72), SizedBox(height: 8), Skeleton(height: 72)]);
                  if (plans.isEmpty) return AppCard(child: Text(s.s14NoSalePlans, style: AppTheme.caption.copyWith(fontSize: 14)));
                  return Column(children: [for (final p in plans) _PlanTile(plan: p, selected: _plan?.id == p.id, onTap: () => _pickPlan(p))]);
                },
              ),
              const SizedBox(height: 10),
              Text(s.stSellMethod, style: AppTheme.title(14)),
              const SizedBox(height: 8),
              Row(children: [
                for (final m in SaleMethod.all) ...[
                  Expanded(child: _MethodTile(method: m, selected: _method == m, onTap: () => setState(() => _method = m))),
                  if (m != SaleMethod.all.last) const SizedBox(width: 8),
                ],
              ]),
              const SizedBox(height: 16),
              LabeledField(
                label: s.stSellAmount,
                controller: _amount,
                keyboard: TextInputType.number,
                formatters: [FilteringTextInputFormatter.digitsOnly],
                prefix: const Icon(Iconsax.money_3_copy, size: 20),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              LabeledField(label: s.stSellComment, controller: _comment, hint: s.stSellCommentHint, prefix: const Icon(Iconsax.note_1_copy, size: 20)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 12),
            child: PrimaryButton(
              label: _sum == null ? s.stSellTitle : s.stSellDo(formatMoney(_sum!)),
              icon: Iconsax.card_tick_copy,
              loading: _busy,
              onTap: _ready ? _submit : null,
            ),
          ),
        ]),
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  final SalePlan plan;
  final bool selected;
  final VoidCallback onTap;
  const _PlanTile({required this.plan, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final sub = [
      plan.visits == null ? s.stUnlimited : s.stVisitsN(plan.visits!),
      s.stDaysN(plan.durationDays),
      if (plan.sections.length > 1) plan.sections.join(' + '),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Pressable(
        onTap: onTap,
        scale: 0.98,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surface2,
            borderRadius: BorderRadius.circular(AppSizes.rCard),
            border: Border.all(color: selected ? AppColors.lime : Colors.transparent, width: 1.5),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(plan.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(16, w: FontWeight.w500)),
                const SizedBox(height: 3),
                Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 13)),
                if (plan.promoLabel.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: StatusPill(plan.promoLabel, color: AppColors.warm)),
              ]),
            ),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (plan.oldPrice != null) Text(formatMoney(plan.oldPrice!), style: AppTheme.caption.copyWith(fontSize: 12, decoration: TextDecoration.lineThrough)),
              Text(formatMoney(plan.price), style: AppTheme.display(22)),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  final String method;
  final bool selected;
  final VoidCallback onTap;
  const _MethodTile({required this.method, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onLime : AppColors.text;
    return Pressable(
      onTap: onTap,
      scale: 0.95,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          gradient: selected ? AppColors.limeGrad : null,
          color: selected ? null : AppColors.surface3,
          borderRadius: BorderRadius.circular(AppSizes.rField),
          border: selected ? Border.all(color: AppColors.limeStroke, width: 1.5) : null,
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(saleMethodIcon(method), size: 22, color: fg),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, child: Text(saleMethodLabel(S.of(context), method), maxLines: 1, style: AppTheme.title(13, color: fg, w: FontWeight.w500))),
        ]),
      ),
    );
  }
}

/// Чек-запись после продажи.
class ReceiptScreen extends StatelessWidget {
  final Receipt receipt;
  const ReceiptScreen({super.key, required this.receipt});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final r = receipt;
    final m = r.membership;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: TintBackground(
        child: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 24, AppSizes.pad, 16), children: [
                Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.4, end: 1),
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutBack,
                    builder: (_, v, child) => Transform.scale(scale: v, child: child),
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.limeGrad, border: Border.all(color: AppColors.limeStroke, width: 1.5)),
                      child: Icon(Icons.check_rounded, size: 60, color: AppColors.onLime),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(s.stReceiptDone.toUpperCase(), textAlign: TextAlign.center, style: AppTheme.display(34)),
                const SizedBox(height: 6),
                Text(s.stReceiptPush, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 14)),
                const SizedBox(height: 22),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(s.stReceiptNo(r.number), style: AppTheme.title(16, w: FontWeight.w500))),
                      if (r.createdAt != null) Text(Fmt.dateTime(toAlmaty(r.createdAt!), lang), style: AppTheme.caption.copyWith(fontSize: 13)),
                    ]),
                    const Divider(height: 22),
                    KeyValueRow(icon: Iconsax.user_copy, label: s.stSellClient, value: r.client.name),
                    KeyValueRow(icon: Iconsax.ticket_copy, label: s.stSellPlan, value: r.plan ?? '—'),
                    if (m != null) KeyValueRow(icon: Iconsax.calendar_1_copy, label: m.unlimited ? s.stUnlimited : s.stVisitsN(m.visitsTotal ?? 0), value: m.endsOn == null ? '—' : s.stUntil(Fmt.dayMonthShort(parseDate(m.endsOn!), lang))),
                    KeyValueRow(icon: saleMethodIcon(r.method), label: s.stSellMethod, value: saleMethodLabel(s, r.method)),
                    if (r.staff != null) KeyValueRow(icon: Iconsax.profile_circle_copy, label: s.stReceiptStaff, value: r.staff!),
                    if (r.comment.isNotEmpty) KeyValueRow(icon: Iconsax.note_1_copy, label: s.stSellComment, value: r.comment),
                    const Divider(height: 22),
                    KeyValueRow(label: s.stTotal, value: formatMoney(r.amount), strong: true),
                  ]),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 12),
              child: Column(children: [
                PrimaryButton(label: s.done, onTap: () => context.pop()),
                const SizedBox(height: 10),
                SecondaryButton(label: s.stOpenCard, onTap: () => context.pushReplacement('/client/${r.client.id}')),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
