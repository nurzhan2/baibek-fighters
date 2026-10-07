import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../controllers/extras_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';

/// Заявка на пробное занятие → лид в админке (ТЗ 4.9).
class TrialScreen extends StatefulWidget {
  const TrialScreen({super.key});

  @override
  State<TrialScreen> createState() => _TrialScreenState();
}

class _TrialScreenState extends State<TrialScreen> {
  late final TextEditingController _name = TextEditingController(text: context.read<SessionController>().profile.name);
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
    setState(() => _busy = true);
    try {
      await context.read<ExtrasController>().sendTrial(name: _name.text.trim(), phone: _phone.text.trim(), sectionId: _section, comment: _comment.text.trim());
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
        appBar: AppBar(),
        body: Padding(
          padding: const EdgeInsets.all(AppSizes.pad),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Spacer(),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 800),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(width: 120, height: 120, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.success), child: const Icon(Icons.check_rounded, size: 78)),
            ),
            const SizedBox(height: 28),
            Text(s.trialSent, style: AppTheme.head(26)),
            const SizedBox(height: 10),
            Text(s.trialSentSub, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, fontSize: 16)),
            const Spacer(),
            PrimaryButton(label: s.done, onTap: () => context.pop()),
          ]),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(s.trialTitle)),
      body: ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 40), children: [
        Text(s.trialSub, style: const TextStyle(color: AppColors.textSecondary, height: 1.45)),
        const SizedBox(height: 22),
        LabeledField(label: s.trialName, controller: _name, capitalization: TextCapitalization.words, onChanged: (_) => setState(() {})),
        const SizedBox(height: 16),
        LabeledField(label: s.phoneLabel, controller: _phone, keyboard: TextInputType.phone, hint: '+7 700 123 45 67'),
        const SizedBox(height: 18),
        Text(s.trialSection, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final sec in c.sections)
            Pressable(
              onTap: () => setState(() => _section = _section == sec.id ? null : sec.id),
              scale: 0.94,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(color: _section == sec.id ? AppColors.parse(sec.color) : AppColors.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: _section == sec.id ? AppColors.parse(sec.color) : AppColors.border)),
                child: Text(sec.name, style: TextStyle(fontWeight: FontWeight.w700, color: _section == sec.id ? Colors.white : AppColors.textSecondary)),
              ),
            ),
        ]),
        const SizedBox(height: 18),
        LabeledField(label: s.trialComment, controller: _comment, maxLines: 3),
        const SizedBox(height: 24),
        PrimaryButton(label: s.send, loading: _busy, onTap: _name.text.trim().isEmpty ? null : _send),
      ]),
    );
  }
}
