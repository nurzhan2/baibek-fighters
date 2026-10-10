import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../controllers/session_controller.dart';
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
    if (ok == true) await c.clearChat();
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
                  padding: const EdgeInsets.fromLTRB(AppSizes.pad, 6, AppSizes.pad, 2),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: AiDisclaimer(text: s.aiDisclaimerShort)),
                    if (c.status.dailyLimit > 0)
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
                Expanded(child: IndexedStack(index: _tab, children: const [DiaryTab(), PlansTab(), ChatTab()])),
              ]),
      ),
    );
  }
}
