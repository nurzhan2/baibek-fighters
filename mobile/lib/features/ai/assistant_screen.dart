import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../l10n/app_localizations.dart';
import 'ai_widgets.dart';
import 'chat_tab.dart';
import 'diary_tab.dart';
import 'plans_tab.dart';

/// Раздел «Помощник»: дневник питания, планы, чат (ТЗ 4.10). Скрыт, если ИИ выключен на сервере.
class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() => setState(() {}));
    final c = context.read<AiController>();
    c.reload(silent: c.loaded);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final enabled = context.watch<SessionController>().config.aiEnabled;
    final c = context.watch<AiController>();
    final chat = _tabs.index == 2;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.assistantTitle),
        actions: [
          if (chat && c.messages.isNotEmpty)
            IconButton(
              tooltip: s.aiClearChat,
              icon: const Icon(Icons.delete_sweep_rounded),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: AppColors.card,
                    content: Text(s.aiClearConfirm),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
                      TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.delete, style: const TextStyle(color: AppColors.danger))),
                    ],
                  ),
                );
                if (ok == true) await c.clearChat();
              },
            ),
        ],
      ),
      body: !enabled
          ? EmptyState(icon: Icons.auto_awesome_rounded, text: s.errAiDisabled)
          : Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                child: Container(
                  decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(30), border: Border.all(color: AppColors.border)),
                  child: TabBar(
                    controller: _tabs,
                    dividerColor: Colors.transparent,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(30)),
                    labelStyle: AppTheme.head(14, w: FontWeight.w700),
                    unselectedLabelColor: AppColors.textSecondary,
                    labelColor: Colors.white,
                    splashFactory: NoSplash.splashFactory,
                    padding: const EdgeInsets.all(4),
                    tabs: [Tab(height: 40, text: s.aiTabDiary), Tab(height: 40, text: s.aiTabPlans), Tab(height: 40, text: s.aiTabChat)],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSizes.pad + 4, 10, AppSizes.pad + 4, 0),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: AiDisclaimer(text: s.aiDisclaimerShort)),
                  if (c.status.dailyLimit > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: StatusPill(s.aiRequestsLeft('${c.status.remaining}'), color: c.limitReached ? AppColors.warning : AppColors.textSecondary),
                    ),
                ]),
              ),
              const SizedBox(height: 4),
              Expanded(child: TabBarView(controller: _tabs, children: const [DiaryTab(), PlansTab(), ChatTab()])),
            ]),
    );
  }
}
