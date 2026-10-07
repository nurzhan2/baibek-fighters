import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../controllers/extras_controller.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';

/// Реферальная программа (ТЗ 4.9): свой код, статистика, ввод кода друга.
class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  final _code = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    context.read<ExtrasController>().loadReferral();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    setState(() => _busy = true);
    try {
      final percent = await context.read<ExtrasController>().applyReferral(_code.text);
      if (mounted) showSnack(context, S.of(context).codeApplied(percent.toString()));
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ExtrasController>();
    final s = S.of(context);
    final r = c.referral;
    return Scaffold(
      appBar: AppBar(title: Text(s.referralTitle)),
      body: r == null
          ? (c.error != null ? ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.loadReferral) : const Center(child: CircularProgressIndicator(color: AppColors.primary)))
          : ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 40), children: [
              AppCard(
                padding: const EdgeInsets.all(22),
                radius: 26,
                gradient: const LinearGradient(colors: [Color(0xFF3A0A0C), AppColors.card], begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderColor: AppColors.primary.withValues(alpha: 0.4),
                child: Column(children: [
                  const Icon(Icons.group_add_rounded, size: 46, color: AppColors.gold),
                  const SizedBox(height: 12),
                  Text(s.referralSub(r.friendDiscountPercent.toString(), r.referrerBonusVisits.toString()), textAlign: TextAlign.center, style: const TextStyle(height: 1.45, fontSize: 15)),
                  const SizedBox(height: 22),
                  Text(s.yourCode.toUpperCase(), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Pressable(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: s.shareText(r.code)));
                      showSnack(context, s.codeCopied);
                    },
                    scale: 0.96,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
                      decoration: BoxDecoration(border: Border.all(color: AppColors.gold, width: 1.6), borderRadius: BorderRadius.circular(18), color: AppColors.gold.withValues(alpha: 0.08)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(r.code, style: AppTheme.head(30, color: AppColors.gold).copyWith(letterSpacing: 4)),
                        const SizedBox(width: 12),
                        const Icon(Icons.copy_rounded, color: AppColors.gold),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: s.copyCode,
                    icon: Icons.share_rounded,
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: s.shareText(r.code)));
                      showSnack(context, s.codeCopied);
                    },
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: _stat(s.invitedN, '${r.invited}', Icons.person_add_alt_1_rounded)),
                  const SizedBox(width: 10),
                  Expanded(child: _stat(s.rewardedN, '${r.rewarded}', Icons.verified_rounded)),
                  const SizedBox(width: 10),
                  Expanded(child: _stat(s.bonusEarned, '+${r.bonusVisitsEarned}', Icons.add_circle_rounded)),
                ]),
              ),
              const SizedBox(height: 22),
              Text(s.haveFriendCode, style: AppTheme.head(17)),
              const SizedBox(height: 10),
              if (r.appliedCode)
                AppCard(color: AppColors.success.withValues(alpha: 0.1), borderColor: AppColors.success.withValues(alpha: 0.5), child: Row(children: [const Icon(Icons.check_circle_rounded, color: AppColors.success), const SizedBox(width: 10), Expanded(child: Text(s.codeAlreadyApplied, style: const TextStyle(fontWeight: FontWeight.w700)))]))
              else
                Row(children: [
                  Expanded(child: TextField(controller: _code, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(hintText: 'XXXXXXX'))),
                  const SizedBox(width: 10),
                  SizedBox(width: 130, child: PrimaryButton(label: s.applyCode, loading: _busy, onTap: _apply)),
                ]),
            ]),
    );
  }

  Widget _stat(String label, String value, IconData icon) => AppCard(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(height: 6),
          Text(value, style: AppTheme.head(22)),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
        ]),
      );
}
