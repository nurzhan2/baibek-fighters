import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/club_controller.dart';
import '../../controllers/home_controller.dart';
import '../../controllers/membership_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/client_features.dart';
import '../../models/models.dart';
import '../auth/login_screen.dart' show PhoneFormatter;
import '../common/state_views.dart';
import '../plans/promo_field.dart';

String giftStatusLabel(S s, String st) => switch (st) {
      'redeemed' => s.s18GiftStRedeemed,
      'expired' => s.s18GiftStExpired,
      'cancelled' => s.s18GiftStCancelled,
      _ => s.s18GiftStActive,
    };

Color giftStatusColor(String st) => switch (st) {
      'redeemed' => AppColors.success,
      'expired' || 'cancelled' => AppColors.text3,
      _ => AppColors.warm,
    };

/// Покупка абонемента в подарок (s18): кому (имя, телефон), поздравление, промокод → оплата → код и ссылка.
class GiftBuyScreen extends StatefulWidget {
  final int planId;
  const GiftBuyScreen({super.key, required this.planId});

  @override
  State<GiftBuyScreen> createState() => _GiftBuyScreenState();
}

class _GiftBuyScreenState extends State<GiftBuyScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _message = TextEditingController();
  PromoQuote? _promo;
  bool _busy = false;
  Gift? _done;

  @override
  void initState() {
    super.initState();
    final c = context.read<MembershipController>();
    if (c.plans.isEmpty && !c.loading) c.reload();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _message.dispose();
    super.dispose();
  }

  String get _digits => _phone.text.replaceAll(RegExp(r'\D'), '');

  Future<void> _pay(Plan plan) async {
    final s = S.of(context);
    if (_name.text.trim().isEmpty || _digits.length != 10) {
      showSnack(context, s.s18ErrRecipient, error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final delay = kDemoMode ? Future<void>.delayed(const Duration(milliseconds: 1200)) : Future<void>.value();
      final g = await context.read<GiftsController>().buy(
            planId: plan.id,
            name: _name.text.trim(),
            phone: '+7$_digits',
            message: _message.text.trim(),
            promoCode: _promo?.code,
          );
      await delay;
      if (!mounted) return;
      setState(() {
        _busy = false;
        _done = g;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = context.watch<MembershipController>();
    final lang = context.watch<SessionController>().lang;
    final plan = c.plans.where((p) => p.id == widget.planId).firstOrNull;
    if (_done != null) return GiftReadyView(gift: _done!);
    if (plan == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(children: [
            AppHeader(s.s18GiftTitle),
            Expanded(child: c.error != null && c.plans.isEmpty ? ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload) : const SkeletonList()),
          ]),
        ),
      );
    }
    final total = _promo?.promoApplied == true ? _promo!.amount : plan.price;
    return PopScope(
      canPop: !_busy, // пока идёт оплата подарка, «назад» заблокирован — иначе код подарка потерялся бы на экране
      child: Scaffold(
      body: SafeArea(
        child: Column(children: [
          AppHeader(s.s18GiftTitle),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 24), children: [
              _GiftPlanCard(plan: plan, lang: lang),
              const SizedBox(height: 20),
              LabeledField(label: s.s18GiftRecipientName, controller: _name, capitalization: TextCapitalization.words, prefix: const Icon(Iconsax.user_copy, size: 20, color: AppColors.hint)),
              const SizedBox(height: 14),
              LabeledField(
                label: s.s18GiftRecipientPhone,
                controller: _phone,
                hint: '700 123 45 67',
                keyboard: TextInputType.phone,
                formatters: [PhoneFormatter()],
                prefix: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 6, 14), child: Text('+7', style: AppTheme.title(16, color: AppColors.text2))),
              ),
              const SizedBox(height: 14),
              LabeledField(label: s.s18GiftMessage, controller: _message, hint: s.s18GiftMessageHint, maxLines: 3, capitalization: TextCapitalization.sentences),
              const SizedBox(height: 14),
              PromoField(planId: plan.id, quote: _promo, onChanged: (q) => setState(() => _promo = q)),
              const SizedBox(height: 14),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Iconsax.info_circle_copy, size: 18, color: AppColors.text2),
                const SizedBox(width: 8),
                Expanded(child: Text(s.s18GiftHow, style: AppTheme.caption.copyWith(height: 1.4))),
              ]),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 16),
            child: PrimaryButton(label: s.payWith(formatMoney(total)), icon: Iconsax.gift_copy, loading: _busy, onTap: () => _pay(plan)),
          ),
        ]),
      ),
    ));
  }
}

/// Сводка тарифа-подарка: подарочная «упаковка» — лайм-градиент с крупным силуэтом коробки.
class _GiftPlanCard extends StatelessWidget {
  final Plan plan;
  final String lang;
  const _GiftPlanCard({required this.plan, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(minHeight: 150),
      decoration: BoxDecoration(gradient: AppColors.limeGrad, borderRadius: BorderRadius.circular(22), border: Border.all(color: AppColors.limeStroke, width: 1.5)),
      child: Stack(children: [
        Positioned(right: -24, bottom: -30, child: Icon(Iconsax.gift_copy, size: 170, color: AppColors.onLime.withValues(alpha: 0.12))),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(plan.nameFor(lang), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(18, color: AppColors.onLime, w: FontWeight.w500)),
            const SizedBox(height: 4),
            Text('${plan.unlimited ? s.unlimited : s.visitsN(plan.visits!)} · ${s.daysN(plan.durationDays)}', style: AppTheme.title(14, color: AppColors.onLime)),
            const SizedBox(height: 18),
            Text(formatMoney(plan.price), style: AppTheme.display(34, color: AppColors.onLime)),
          ]),
        ),
      ]),
    );
  }
}

/// Подарок оплачен: код крупно, «скопировать», «в WhatsApp» получателю, срок активации.
class GiftReadyView extends StatefulWidget {
  final Gift gift;
  const GiftReadyView({super.key, required this.gift});

  @override
  State<GiftReadyView> createState() => _GiftReadyViewState();
}

class _GiftReadyViewState extends State<GiftReadyView> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _confetti.play();
    });
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  String _shareText(S s) {
    final g = widget.gift;
    final text = s.s18GiftShareText(g.planName, g.code, g.link);
    return g.message.isEmpty ? text : '${g.message}\n\n$text';
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final g = widget.gift;
    final lang = context.watch<SessionController>().lang;
    return Scaffold(
      body: Stack(children: [
        SafeArea(
          child: ListView(padding: const EdgeInsets.all(AppSizes.pad), children: [
            const SizedBox(height: 24),
            Center(
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.limeGrad),
                child: Icon(Iconsax.gift_copy, size: 56, color: AppColors.onLime),
              ),
            ),
            const SizedBox(height: 24),
            Text(s.s18GiftReadyTitle.toUpperCase(), textAlign: TextAlign.center, style: AppTheme.display(48)),
            const SizedBox(height: 8),
            Text(s.s18GiftReadySub(g.recipientName), textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 16)),
            const SizedBox(height: 24),
            AppCard(
              padding: const EdgeInsets.all(18),
              child: Column(children: [
                Text(s.s18GiftCode, style: AppTheme.caption),
                const SizedBox(height: 6),
                SelectableText(g.code, style: AppTheme.display(44, color: AppColors.lime, letter: 3)),
                const SizedBox(height: 6),
                Text(g.planName, textAlign: TextAlign.center, style: AppTheme.title(16)),
                if (g.expiresOn.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(s.s18GiftActivateUntil(Fmt.full(parseDate(g.expiresOn), lang)), style: AppTheme.caption),
                ],
              ]),
            ),
            const SizedBox(height: 16),
            if (g.recipientPhone.isNotEmpty)
              PrimaryButton(
                label: s.s18SendWhatsapp,
                icon: Iconsax.message_copy,
                onTap: () => openExternal(context, '${whatsappUrl(g.recipientPhone)}?text=${Uri.encodeComponent(_shareText(s))}'),
              ),
            const SizedBox(height: 10),
            SecondaryButton(
              label: s.s18Copy,
              icon: Iconsax.copy_copy,
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: _shareText(s)));
                if (context.mounted) showSnack(context, s.s18Copied);
              },
            ),
            const SizedBox(height: 10),
            SecondaryButton(label: s.done, onTap: () => context.go('/home')),
          ]),
        ),
        ConfettiBurst(controller: _confetti),
      ]),
    );
  }
}

/// Подарки: «Мне подарили» (активировать), «Я подарил» (статусы), вход «Активировать по коду».
class GiftsScreen extends StatefulWidget {
  final bool openRedeem;
  const GiftsScreen({super.key, this.openRedeem = false});

  @override
  State<GiftsScreen> createState() => _GiftsScreenState();
}

class _GiftsScreenState extends State<GiftsScreen> {
  @override
  void initState() {
    super.initState();
    final c = context.read<GiftsController>();
    c.reload(silent: c.loaded);
    if (widget.openRedeem) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        // один подарок на номер — сразу подставляем его код
        final got = context.read<GiftsController>();
        if (!got.loaded) await got.reload(silent: true);
        if (!mounted) return;
        showRedeemSheet(context, code: got.data.received.length == 1 ? got.data.received.first.code : null);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = context.watch<GiftsController>();
    final lang = context.watch<SessionController>().lang;
    final d = c.data;
    Widget body;
    if (!c.loaded && c.loading) {
      body = const SkeletonList();
    } else if (!c.loaded && c.error != null) {
      body = ScrollableFill(child: ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload));
    } else {
      body = ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 32), children: [
        ListRow(
          leading: Container(decoration: BoxDecoration(gradient: AppColors.limeGrad), child: Icon(Iconsax.gift_copy, color: AppColors.onLime, size: 24)),
          title: s.s18RedeemGift,
          subtitle: s.s18RedeemHint,
          trailing: const Icon(Iconsax.arrow_right_3_copy, size: 20, color: AppColors.text2),
          onTap: () => showRedeemSheet(context),
        ),
        const SizedBox(height: 10),
        ListRow(
          icon: Iconsax.ticket_copy,
          title: s.s18GiftPlan,
          subtitle: s.s18GiftPlanSub,
          trailing: const Icon(Iconsax.arrow_right_3_copy, size: 20, color: AppColors.text2),
          onTap: () => context.push('/plans'),
        ),
        if (d.received.isNotEmpty) ...[
          SectionTitle(s.s18GiftsReceived, padding: const EdgeInsets.fromLTRB(0, AppSizes.section, 0, 12)),
          for (final g in d.received) ...[
            ListRow(
              icon: Iconsax.gift_copy,
              title: g.planName,
              subtitle: g.fromName.isEmpty ? g.code : s.s18RedeemFrom(g.fromName),
              pill: s.s18RedeemDo,
              onTap: () => showRedeemSheet(context, code: g.code),
            ),
            const SizedBox(height: 10),
          ],
        ],
        SectionTitle(s.s18GiftsSent, padding: const EdgeInsets.fromLTRB(0, AppSizes.section, 0, 12)),
        if (d.sent.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              const IconBadge(Iconsax.gift_copy, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.s18GiftsEmpty, style: AppTheme.title(17)),
                  const SizedBox(height: 2),
                  Text(s.s18GiftsEmptySub, style: AppTheme.caption),
                ]),
              ),
            ]),
          )
        else
          for (final g in d.sent) ...[
            _SentGiftRow(gift: g, lang: lang),
            const SizedBox(height: 10),
          ],
      ]);
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          AppHeader(s.s18GiftsTitle),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.lime,
              backgroundColor: AppColors.surface2,
              onRefresh: () => refreshKeepingData(context, () => c.reload(silent: true), error: () => c.error, hasData: () => c.loaded),
              child: body,
            ),
          ),
        ]),
      ),
    );
  }
}

class _SentGiftRow extends StatelessWidget {
  final Gift gift;
  final String lang;
  const _SentGiftRow({required this.gift, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final g = gift;
    return AppCard(
      padding: const EdgeInsets.all(14),
      onTap: g.status == 'active' ? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GiftReadyView(gift: g))) : null,
      child: Row(children: [
        const IconBadge(Iconsax.gift_copy, size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(g.planName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(17)),
            const SizedBox(height: 2),
            Text('${s.s18GiftTo(g.recipientName)} · ${g.code}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption),
            const SizedBox(height: 6),
            StatusPill(giftStatusLabel(s, g.status), color: giftStatusColor(g.status)),
          ]),
        ),
        if (g.amount != null) Text(formatMoney(g.amount!), style: AppTheme.title(15, color: AppColors.text2)),
      ]),
    );
  }
}

/// Активация подарка по коду: ввод → «Проверить» (что внутри и от кого) → кому активировать → «Активировать».
Future<void> showRedeemSheet(BuildContext context, {String? code}) =>
    showAppSheet<void>(context, builder: (_) => _RedeemSheet(initialCode: code));

class _RedeemSheet extends StatefulWidget {
  final String? initialCode;
  const _RedeemSheet({this.initialCode});

  @override
  State<_RedeemSheet> createState() => _RedeemSheetState();
}

class _RedeemSheetState extends State<_RedeemSheet> {
  late final _code = TextEditingController(text: widget.initialCode ?? '');
  Gift? _gift;
  int? _profile;
  bool _busy = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    if ((widget.initialCode ?? '').isNotEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (!mounted) return;
    if (_code.text.trim().length < 8) {
      showSnack(context, S.of(context).errGiftNotFound, error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final g = await context.read<GiftsController>().preview(_code.text);
      if (!mounted) return;
      if (g.status != 'active') {
        showSnack(context, giftStatusLabel(S.of(context), g.status), error: true);
        setState(() => _busy = false);
        return;
      }
      setState(() {
        _gift = g;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e);
    }
  }

  Future<void> _redeem() async {
    final session = context.read<SessionController>();
    setState(() => _busy = true);
    try {
      await context.read<GiftsController>().redeem(_gift!.code, _profile ?? session.profileId);
      if (!mounted) return;
      context.read<HomeController>().reload(silent: true);
      context.read<MembershipController>().reload(silent: true);
      HapticFeedback.mediumImpact();
      setState(() {
        _busy = false;
        _done = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.watch<SessionController>();
    final g = _gift;
    _profile ??= session.profileId;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_done) ...[
          const SizedBox(height: 8),
          Center(child: Container(width: 88, height: 88, decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.limeGrad), child: Icon(Iconsax.tick_circle_copy, size: 44, color: AppColors.onLime))),
          const SizedBox(height: 16),
          Text(s.s18RedeemDone, textAlign: TextAlign.center, style: AppTheme.title(22)),
          const SizedBox(height: 6),
          Text(s.s18RedeemDoneSub, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 15)),
          const SizedBox(height: 20),
          PrimaryButton(label: s.done, onTap: () {
            Navigator.of(context).pop();
            context.go('/home');
          }),
        ] else ...[
          Text(s.s18RedeemGift, textAlign: TextAlign.center, style: AppTheme.title(22)),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-]')), LengthLimitingTextInputFormatter(9)],
            style: AppTheme.display(30, letter: 3),
            onChanged: (_) {
              if (_gift != null) setState(() => _gift = null);
            },
            onSubmitted: (_) => _check(),
            decoration: InputDecoration(hintText: 'XXXX-XXXX', helperText: s.s18RedeemHint),
          ),
          const SizedBox(height: 16),
          if (g == null)
            PrimaryButton(label: s.s18RedeemCheck, loading: _busy, onTap: _check)
          else ...[
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Iconsax.gift_copy, color: AppColors.lime),
                  const SizedBox(width: 10),
                  Expanded(child: Text(g.planName, style: AppTheme.title(18))),
                ]),
                if (g.visits != null || g.durationDays != null) ...[
                  const SizedBox(height: 6),
                  Text([if (g.visits != null) s.visitsN(g.visits!), if (g.durationDays != null) s.daysN(g.durationDays!)].join(' · '), style: AppTheme.caption),
                ],
                if (g.fromName.isNotEmpty) ...[const SizedBox(height: 10), Text(s.s18RedeemFrom(g.fromName), style: AppTheme.title(15, color: AppColors.text2))],
                if (g.message.isNotEmpty) ...[const SizedBox(height: 8), Text('«${g.message}»', style: AppTheme.title(15).copyWith(fontStyle: FontStyle.italic))],
              ]),
            ),
            if (session.hasChildren) ...[
              SectionTitle(s.s18RedeemFor, padding: const EdgeInsets.fromLTRB(0, 18, 0, 10)),
              for (final p in session.profiles)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListRow(
                    height: 64,
                    leading: Avatar(url: p.avatarUrl, initials: p.initials, size: 52),
                    title: p.isChild ? (p.firstName.isEmpty ? '—' : p.firstName) : s.s18Me,
                    selected: _profile == p.id,
                    showCheck: true,
                    onTap: () => setState(() => _profile = p.id),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            PrimaryButton(label: s.s18RedeemDo, icon: Iconsax.tick_circle_copy, loading: _busy, onTap: _redeem),
          ],
        ],
      ]),
    );
  }
}
