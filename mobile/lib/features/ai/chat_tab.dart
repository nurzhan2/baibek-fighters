import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/ai_controller.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ai_models.dart';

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
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<AiController>();
    final s = S.of(context);
    final msgs = c.messages;
    return Column(children: [
      Expanded(
        child: msgs.isEmpty && !c.sending
            ? _Empty(onPick: _send)
            : ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(AppSizes.pad, 12, AppSizes.pad, 12),
                itemCount: msgs.length + (c.sending ? 1 : 0),
                itemBuilder: (_, i) => i == msgs.length ? const _Typing() : _Bubble(m: msgs[i]),
              ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 4,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(hintText: s.aiChatHint, counterText: '', contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14)),
              ),
            ),
            const SizedBox(width: 10),
            RoundButton(icon: Icons.arrow_upward_rounded, color: AppColors.primary, glow: true, size: 50, onTap: c.sending || c.limitReached ? null : _send),
          ]),
        ),
      ),
    ]);
  }
}

class _Empty extends StatelessWidget {
  final ValueChanged<String> onPick;
  const _Empty({required this.onPick});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSizes.pad),
      children: [
        const SizedBox(height: 30),
        Center(child: Container(width: 72, height: 72, decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary.withValues(alpha: 0.16)), child: const Icon(Icons.sports_mma_rounded, size: 36, color: AppColors.primary))),
        const SizedBox(height: 16),
        Text(s.aiChatEmpty, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, height: 1.4)),
        const SizedBox(height: 22),
        for (final q in [s.aiSuggest1, s.aiSuggest2, s.aiSuggest3])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Pressable(
              onTap: () => onPick(q),
              scale: 0.98,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(AppSizes.radiusSmall + 4), border: Border.all(color: AppColors.border)),
                child: Row(children: [
                  Expanded(child: Text(q, style: const TextStyle(fontWeight: FontWeight.w600))),
                  const Icon(Icons.north_east_rounded, size: 16, color: AppColors.textSecondary),
                ]),
              ),
            ),
          ),
      ],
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
          color: me ? AppColors.primary : AppColors.card,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(me ? 20 : 5),
            bottomRight: Radius.circular(me ? 5 : 20),
          ),
          border: me ? null : Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        ),
        child: SelectableText(m.content, style: const TextStyle(height: 1.4, fontSize: 15)),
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
        decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.border.withValues(alpha: 0.6))),
        child: AnimatedBuilder(
          animation: _a,
          builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.textSecondary.withValues(alpha: 0.3 + 0.7 * _pulse(i))),
              ),
          ]),
        ),
      ),
    );
  }
}
