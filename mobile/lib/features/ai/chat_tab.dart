import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ai_models.dart';
import 'ai_widgets.dart';

/// Чат-тренер: вопросы о питании, восстановлении, технике (ТЗ 4.10).
class ChatTab extends StatefulWidget {
  const ChatTab({super.key});

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    });
  }

  Future<void> _send([String? preset]) async {
    final c = context.read<AiController>();
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || c.sending) return;
    _input.clear();
    final f = c.sendChat(text);
    _toEnd();
    try {
      await f;
      _toEnd();
    } catch (e) {
      if (!mounted) return;
      _input.text = text; // вернуть текст, чтобы не набирать заново
      showAiError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<AiController>();
    final s = S.of(context);
    final msgs = c.messages;
    final empty = msgs.isEmpty && !c.sending;
    // без подписки чат закрыт: история (если была) видна, писать нельзя — вместо поля ввода плашка с пейволлом
    final locked = !c.hasAccess;
    // Таб-бар-остров плавает над контентом: поле ввода стоит над ним (tabBarInset уже включает safe-area и воздух).
    final navInset = tabBarInset(context);
    return Column(children: [
      Expanded(
        child: empty
            ? _Empty(text: locked ? s.aiChatLocked : s.aiChatEmpty)
            : ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(AppSizes.pad, 12, AppSizes.pad, 12),
                itemCount: msgs.length + (c.sending ? 1 : 0),
                itemBuilder: (_, i) => i == msgs.length ? const _Typing() : _Bubble(m: msgs[i]),
              ),
      ),
      // Чипы-подсказки: пока диалог пуст, один тап = готовый вопрос.
      if (empty && !locked)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: FilterChips<String>(items: [for (final q in [s.aiSuggest1, s.aiSuggest2, s.aiSuggest3]) (q, q)], selected: '', onChanged: _send),
        ),
      if (locked)
        Padding(
          padding: EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, navInset - 6),
          child: PrimaryButton(label: s.aiUnlock, icon: Iconsax.lock_copy, onTap: () => openPaywall(context)),
        )
      else
      Padding(
        padding: EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, navInset - 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rField), border: Border.all(color: AppColors.stroke)),
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 4,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: AppTheme.title(16, w: FontWeight.w400),
                cursorColor: AppColors.lime,
                decoration: InputDecoration(
                  hintText: s.aiChatHint,
                  counterText: '',
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Opacity(
            opacity: c.sending || c.limitReached ? 0.45 : 1,
            child: RoundButton(icon: Iconsax.arrow_up_3_copy, color: AppColors.lime, glow: true, size: 56, tooltip: s.send, onTap: c.sending || c.limitReached ? null : _send),
          ),
        ]),
      ),
    ]);
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty({required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconBadge(Iconsax.magicpen_copy, size: 84, color: AppColors.lime),
          const SizedBox(height: 18),
          Text(text, textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 15, height: 1.4)),
        ]),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMessage m;
  const _Bubble({required this.m});

  @override
  Widget build(BuildContext context) {
    final me = m.isUser;
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: me ? AppColors.lime : AppColors.surface2,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(me ? 20 : 6),
            bottomRight: Radius.circular(me ? 6 : 20),
          ),
        ),
        // у пользователя лайм — текст всегда чёрный (onLime), у бота белый
        child: SelectableText(m.content, style: AppTheme.title(15, color: me ? AppColors.onLime : AppColors.text, w: FontWeight.w400).copyWith(height: 1.4)),
      ),
    );
  }
}

class _Typing extends StatefulWidget {
  const _Typing();

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  /// Точки вспыхивают по очереди: 0..1 в своём окне цикла.
  double _pulse(int i) {
    final t = _a.value * 3 - i;
    return (t >= 0 && t < 1) ? 1 - (t - 0.5).abs() * 2 : 0;
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: const BoxDecoration(
          color: AppColors.surface2,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(20), topRight: Radius.circular(20), bottomRight: Radius.circular(20), bottomLeft: Radius.circular(6)),
        ),
        child: AnimatedBuilder(
          animation: _a,
          builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.text2.withValues(alpha: 0.3 + 0.7 * _pulse(i))),
              ),
          ]),
        ),
      ),
    );
  }
}
