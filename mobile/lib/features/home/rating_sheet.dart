import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/home_controller.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';

/// Оценка тренировки сразу после отметки (ТЗ 4.9): 1–5 звёзд + комментарий.
Future<void> showRatingSheet(BuildContext context, HomeController c) async {
  final a = c.pendingRating;
  if (a == null) return;
  await showAppSheet<void>(
    context,
    builder: (_) => RatingForm(
      title: a.section?.name ?? '',
      onSubmit: (stars, comment) => c.rate(stars, comment),
    ),
  );
  // закрыли шторку без оценки — больше не навязываем
  if (c.pendingRating != null) c.dismissRating();
}

class RatingForm extends StatefulWidget {
  final String title;
  final Future<void> Function(int stars, String comment) onSubmit;
  const RatingForm({super.key, required this.title, required this.onSubmit});

  @override
  State<RatingForm> createState() => _RatingFormState();
}

class _RatingFormState extends State<RatingForm> {
  int _stars = 0;
  bool _busy = false;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await widget.onSubmit(_stars, _comment.text.trim());
      if (!mounted) return;
      showSnack(context, S.of(context).rateThanks);
      Navigator.of(context).pop();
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(s.rateClass, style: AppTheme.title(22)),
        const SizedBox(height: 6),
        Text(widget.title.isEmpty ? s.rateSub : '${widget.title} · ${s.rateSub}', textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 14)),
        const SizedBox(height: 22),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 1; i <= 5; i++)
            Semantics(
              button: true,
              selected: i <= _stars,
              label: s.s14StarsN(i.toString()),
              excludeSemantics: true,
              child: Pressable(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _stars = i);
              },
              scale: 0.8,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: AnimatedScale(
                  scale: i <= _stars ? 1.15 : 1,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: Icon(i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded, size: 44, color: i <= _stars ? AppColors.lime : AppColors.text3),
                ),
              ),
            ),
            ),
        ]),
        const SizedBox(height: 18),
        TextField(controller: _comment, maxLines: 2, decoration: InputDecoration(hintText: s.commentHint)),
        const SizedBox(height: 18),
        PrimaryButton(label: s.send, loading: _busy, onTap: _stars == 0 ? null : _send),
        const SizedBox(height: 6),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(s.rateLater, style: AppTheme.title(14, color: AppColors.text2))),
      ]),
    );
  }
}
