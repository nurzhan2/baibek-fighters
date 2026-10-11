import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import 'ai_widgets.dart';
import 'chat_tab.dart';
import 'diary_tab.dart';
import 'plans_tab.dart';

/// Раздел «Помощник»: дневник питания, планы, чат (ТЗ 4.10). Вкладка shell — без кнопки «назад».
/// Скрыт, если ИИ выключен на сервере.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  // Переключатель — чипы, поэтому TabController не нужен; IndexedStack сохраняет ввод в чате и прокрутку.
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    final c = context.read<AiController>();
    c.reload(silent: c.loaded);
  }

  Future<void> _clear(AiController c, S s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.aiClearConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.delete, style: const TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await c.clearChat();
    } catch (e) {
      if (mounted) showError(context, e); // раньше сбой сети тут был необработанным исключением
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final enabled = context.watch<SessionController>().config.aiEnabled;
    final c = context.watch<AiController>();
    final chat = _tab == 2;
    return Scaffold(
      backgroundColor: AppColors.bg,
      resizeToAvoidBottomInset: false, // клавиатуру учитывает сам shell, а таб-бар плавает над контентом
      body: SafeArea(
        bottom: false,
        child: !enabled
            ? EmptyState(icon: Iconsax.magicpen_copy, text: s.errAiDisabled)
            : Column(children: [
                DisplayTitle(
                  s.assistantTitle,
                  trailing: chat && c.messages.isNotEmpty ? RoundButton(icon: Iconsax.trash_copy, tooltip: s.aiClearChat, onTap: () => _clear(c, s)) : null,
                ),
                FilterChips<int>(
                  items: [(0, s.aiTabDiary), (1, s.aiTabPlans), (2, s.aiTabChat)],
                  selected: _tab,
                  onChanged: (v) => setState(() => _tab = v),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSizes.pad, 10, AppSizes.pad, 0),
                  child: c.hasAccess ? _SubscriptionLine(c: c) : _LockedBanner(onTap: () => openPaywall(context)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSizes.pad, 8, AppSizes.pad, 2),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: AiDisclaimer(text: s.aiDisclaimerShort)),
                    if (c.hasAccess && c.status.dailyLimit > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 10),
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 130), // крупный шрифт не должен выдавливать дисклеймер
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(8)),
                          child: Text(s.aiRequestsLeft('${c.status.remaining}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(12, color: c.limitReached ? AppColors.warm : AppColors.text2, w: FontWeight.w400)),
                        ),
                      ),
                  ]),
                ),
                Expanded(
                  child: c.loaded
                      ? IndexedStack(index: _tab, children: const [DiaryTab(), PlansTab(), ChatTab()])
                      : c.error != null && !c.loading
                          ? ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload)
                          : const _AssistantSkeleton(),
                ),
              ]),
      ),
    );
  }
}

/// Без подписки: заметная, но спокойная плашка со входом на пейволл.
class _LockedBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _LockedBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard), border: Border.all(color: AppColors.lime.withValues(alpha: 0.6), width: 1.2)),
        child: Row(children: [
          IconBadge(Iconsax.lock_copy, size: 40, color: AppColors.lime),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.aiLockedTitle, style: AppTheme.title(16, w: FontWeight.w500)),
              Text(s.aiLockedSub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 12, height: 1.3)),
            ]),
          ),
          const SizedBox(width: 6),
          const Icon(Iconsax.arrow_right_3_copy, size: 18, color: AppColors.text2),
        ]),
      ),
    );
  }
}

/// С подпиской: «ИИ-подписка до 11.11.2026 · продлевается / отменена» и ссылка в настройки магазина.
class _SubscriptionLine extends StatelessWidget {
  final AiController c;
  const _SubscriptionLine({required this.c});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final sub = c.status.subscription;
    final until = sub.expiresAt;
    final date = until == null ? '' : DateFormat('dd.MM.yyyy').format(until);
    final text = until == null ? s.aiPayActive : (sub.canceled ? s.aiSubLineCanceled(date) : s.aiSubLineRenews(date));
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Icon(Iconsax.verify_copy, size: 16, color: AppColors.lime),
      const SizedBox(width: 8),
      Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 12, color: AppColors.text2))),
      const SizedBox(width: 8),
      Pressable(
        onTap: () => openExternal(context, manageSubscriptionUrl()),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 150, minHeight: 36),
          child: Align(
            alignment: Alignment.centerRight,
            child: Text(s.aiSubManage, textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(12, color: AppColors.lime, w: FontWeight.w400).copyWith(decoration: TextDecoration.underline, decorationColor: AppColors.lime)),
          ),
        ),
      ),
    ]);
  }
}

/// Скелетон до первого ответа: строка подписки, две плитки, CTA и строки приёмов пищи.
class _AssistantSkeleton extends StatelessWidget {
  const _AssistantSkeleton();

  @override
  Widget build(BuildContext context) {
    return const SingleChildScrollView(
      physics: NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(AppSizes.pad, 10, AppSizes.pad, 0),
      child: Column(children: [
        Row(children: [
          Expanded(child: Skeleton(height: 160, radius: AppSizes.rTile)),
          SizedBox(width: AppSizes.gap),
          Expanded(child: Skeleton(height: 160, radius: AppSizes.rTile)),
        ]),
        SizedBox(height: 20),
        Skeleton(height: AppSizes.cta, radius: AppSizes.rField),
        SizedBox(height: 20),
        Skeleton(height: 76, radius: 14),
      ]),
    );
  }
}
