import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/extras_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/app_text.dart';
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

/// Заявка на пробное занятие → лид в админке (ТЗ 4.9).
class TrialScreen extends StatefulWidget {
  const TrialScreen({super.key});

  @override
  State<TrialScreen> createState() => _TrialScreenState();
}

class _TrialScreenState extends State<TrialScreen> {
  late final TextEditingController _name = TextEditingController(
    text: context.read<SessionController>().profile.name,
  );
  final _phone = TextEditingController();
  final _comment = TextEditingController();
  int? _section;
  bool _busy = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    context.read<ExtrasController>().loadSections();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await context.read<ExtrasController>().sendTrial(
        name: _name.text.trim(),
        phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(), // пусто → сервер возьмёт номер аккаунта
        sectionId: _section,
        comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
      );
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) {
        showError(context, e);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = context.watch<ExtrasController>();
    if (_sent) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.pad),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.elasticOut,
                  builder: (_, v, child) =>
                      Transform.scale(scale: v, child: child),
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.limeGrad,
                    ),
                    child: Icon(
                      Iconsax.tick_circle_copy,
                      size: 64,
                      color: AppColors.onLime,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  s.trialSent.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: AppTheme.display(36),
                ),
                const SizedBox(height: 10),
                Text(
                  s.trialSentSub,
                  textAlign: TextAlign.center,
                  style: AppTheme.caption.copyWith(fontSize: 16),
                ),
                const Spacer(),
                PrimaryButton(
                  label: s.done,
                  onTap: () =>
                      context.canPop() ? context.pop() : context.go('/home'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(tx(context, 'trialTitle', s.trialTitle)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.pad,
                  4,
                  AppSizes.pad,
                  40,
                ),
                children: [
                  Text(
                    tx(context, 'trialSub', s.trialSub),
                    style: AppTheme.caption.copyWith(
                      fontSize: 15,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 22),
                  AppField(
                    label: s.trialName,
                    controller: _name,
                    prefix: const Icon(
                      Iconsax.user_copy,
                      size: 20,
                      color: AppColors.text3,
                    ),
                    capitalization: TextCapitalization.words,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 16),
                  AppField(
                    label: s.phoneLabel,
                    controller: _phone,
                    prefix: const Icon(
                      Iconsax.call_copy,
                      size: 20,
                      color: AppColors.text3,
                    ),
                    keyboard: TextInputType.phone,
                    hint: '+7 700 123 45 67',
                  ),
                  const SizedBox(height: 18),
                  Text(s.trialSection, style: AppTheme.title(14)),
                  const SizedBox(height: 10),
                  // повторный тап по выбранной секции снимает выбор, как и раньше
                  // секции не пришли: пока грузятся — скелетон чипов, при ошибке — «Повторить» прямо здесь
                  if (c.sections.isEmpty && c.loading)
                    const Row(children: [Skeleton(height: 38, width: 90, radius: 10), SizedBox(width: 8), Skeleton(height: 38, width: 110, radius: 10), SizedBox(width: 8), Skeleton(height: 38, width: 70, radius: 10)])
                  else if (c.sections.isEmpty && c.error != null)
                    Row(children: [
                      const Icon(Iconsax.wifi_copy, size: 18, color: AppColors.text2),
                      const SizedBox(width: 8),
                      Expanded(child: Text(s.s14SectionsFailed, style: AppTheme.caption.copyWith(fontSize: 14))),
                      TextTapTarget(onTap: c.loadSections, child: Text(s.retry, style: AppTheme.title(14, color: AppColors.lime))),
                    ])
                  else if (c.sections.isNotEmpty)
                    FilterChips<int?>(
                      padding: EdgeInsets.zero,
                      items: [for (final sec in c.sections) (sec.id, sec.nameFor(context.read<SessionController>().lang))],
                      selected: _section,
                      onChanged: (v) =>
                          setState(() => _section = _section == v ? null : v),
                    ),
                  const SizedBox(height: 18),
                  AppField(
                    label: s.trialComment,
                    controller: _comment,
                    prefix: const Icon(
                      Iconsax.message_text_copy,
                      size: 20,
                      color: AppColors.text3,
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: s.send,
                    loading: _busy,
                    onTap: _name.text.trim().isEmpty ? null : _send,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
