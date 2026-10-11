import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/extras_controller.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../common/state_views.dart';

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
    if (_busy || _code.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final percent = await context.read<ExtrasController>().applyReferral(
        _code.text,
      );
      if (mounted) {
        showSnack(context, S.of(context).codeApplied(percent.toString()));
      }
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
    void copy() {
      if (r == null) return;
      Clipboard.setData(ClipboardData(text: s.shareText(r.code)));
      showSnack(context, s.codeCopied);
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(s.referralTitle),
            Expanded(
              child: r == null
                  ? (c.error != null
                        ? ErrorState(
                            message: errorText(s, c.error!),
                            retryLabel: s.retry,
                            onRetry: c.loadReferral,
                          )
                        : const _ReferralSkeleton())
                  : RefreshIndicator(
                      color: AppColors.lime,
                      backgroundColor: AppColors.surface2,
                      onRefresh: () => refreshKeepingData(context, c.loadReferral, error: () => c.error),
                      child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        AppSizes.pad,
                        4,
                        AppSizes.pad,
                        40,
                      ),
                      children: [
                        Text(
                          s.referralSub(
                            r.friendDiscountPercent.toString(),
                            r.referrerBonusVisits.toString(),
                          ),
                          style: AppTheme.caption.copyWith(
                            fontSize: 15,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 18),
                        // код крупно Display на surface2; тап копирует
                        AppCard(
                          onTap: copy,
                          padding: const EdgeInsets.symmetric(
                            vertical: 24,
                            horizontal: 16,
                          ),
                          child: Column(
                            children: [
                              Text(
                                s.yourCode,
                                style: AppTheme.caption.copyWith(fontSize: 14),
                              ),
                              const SizedBox(height: 8),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  r.code,
                                  style: AppTheme.display(48, letter: 4),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: PrimaryButton(
                                label: s.copyCode,
                                icon: Iconsax.copy_copy,
                                onTap: copy,
                              ),
                            ),
                            const SizedBox(width: 10),
                            // системного шеринга в проекте нет — «поделиться» кладёт готовый текст приглашения в буфер
                            SizedBox(
                              width: 56,
                              child: Semantics(
                                button: true,
                                label: s.s14Share,
                                excludeSemantics: true,
                                child: Pressable(
                                onTap: copy,
                                scale: 0.94,
                                child: Container(
                                  height: AppSizes.cta,
                                  decoration: BoxDecoration(
                                    color: AppColors.surface3,
                                    borderRadius: BorderRadius.circular(
                                      AppSizes.rField,
                                    ),
                                  ),
                                  child: const Icon(
                                    Iconsax.share_copy,
                                    color: AppColors.text,
                                  ),
                                ),
                              ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: StatTile(
                                color: AppColors.warm,
                                icon: Iconsax.user_add_copy,
                                label: s.invitedN,
                                value: '${r.invited}',
                                sub: '${s.rewardedN}: ${r.rewarded}',
                                height: 170,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: StatTile(
                                color: AppColors.hot,
                                icon: Iconsax.gift_copy,
                                label: s.bonusEarned,
                                value: '+${r.bonusVisitsEarned}',
                                height: 170,
                              ),
                            ),
                          ],
                        ),
                        SectionTitle(
                          s.haveFriendCode,
                          padding: const EdgeInsets.fromLTRB(
                            0,
                            AppSizes.section,
                            0,
                            12,
                          ),
                        ),
                        if (r.appliedCode)
                          ListRow(
                            icon: Iconsax.tick_circle_copy,
                            title: s.codeAlreadyApplied,
                            height: 68,
                          )
                        else ...[
                          AppField(
                            label: s.haveFriendCode,
                            controller: _code,
                            prefix: const Icon(
                              Iconsax.ticket_copy,
                              size: 20,
                              color: AppColors.text3,
                            ),
                            hint: 'XXXXXXX',
                            capitalization: TextCapitalization.characters,
                          ),
                          const SizedBox(height: 12),
                          PrimaryButton(
                            label: s.applyCode,
                            loading: _busy,
                            onTap: _apply,
                          ),
                        ],
                      ],
                    ),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Скелетон в форме экрана: текст условий, карточка кода, кнопки, две плитки.
class _ReferralSkeleton extends StatelessWidget {
  const _ReferralSkeleton();

  @override
  Widget build(BuildContext context) {
    return const SingleChildScrollView(
      physics: NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 0),
      child: Column(children: [
        Skeleton(height: 14, radius: 6),
        SizedBox(height: 8),
        FractionallySizedBox(widthFactor: 0.7, child: Skeleton(height: 14, radius: 6)),
        SizedBox(height: 18),
        Skeleton(height: 124),
        SizedBox(height: 12),
        Skeleton(height: AppSizes.cta, radius: AppSizes.rField),
        SizedBox(height: 20),
        Row(children: [
          Expanded(child: Skeleton(height: 170, radius: AppSizes.rTile)),
          SizedBox(width: 12),
          Expanded(child: Skeleton(height: 170, radius: AppSizes.rTile)),
        ]),
      ]),
    );
  }
}
