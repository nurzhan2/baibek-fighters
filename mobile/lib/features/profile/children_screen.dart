import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../data/repositories.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

/// Детские профили (ТЗ 4.1): у каждого свой QR, абонемент и стрик.
class ChildrenScreen extends StatelessWidget {
  const ChildrenScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final s = S.of(context);
    final kids = session.profiles.where((p) => p.isChild).toList();
    return Scaffold(
      appBar: AppBar(title: Text(s.childrenTitle)),
      body: kids.isEmpty
          ? EmptyState(icon: Icons.family_restroom_rounded, text: s.childrenTitle, action: SizedBox(width: 240, child: PrimaryButton(label: s.addChild, icon: Icons.add_rounded, onTap: () => _add(context))))
          : ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 40), children: [
              for (final k in kids)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    onTap: () => context.push('/edit-profile/${k.id}'),
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      Avatar(url: k.avatarUrl, initials: k.initials, size: 54),
                      const SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(k.name, style: AppTheme.head(17)),
                        if (k.birthDate != null) Text(Fmt.full(parseDate(k.birthDate!), session.lang), style: const TextStyle(color: AppColors.textSecondary)),
                      ])),
                      IconButton(onPressed: () => _confirmDelete(context, session, k), icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger)),
                    ]),
                  ),
                ),
              const SizedBox(height: 6),
              PrimaryButton(label: s.addChild, icon: Icons.add_rounded, outlined: true, onTap: () => _add(context)),
            ]),
    );
  }

  void _add(BuildContext context) {
    showAppSheet(context, builder: (_) => const AddChildSheet());
  }

  Future<void> _confirmDelete(BuildContext context, SessionController session, Profile k) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteChildQ),
        content: Text(s.deleteChildSub),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)), TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.delete, style: const TextStyle(color: AppColors.danger)))],
      ),
    );
    if (ok != true) return;
    try {
      await session.deleteChild(k.id);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }
}

class AddChildSheet extends StatefulWidget {
  const AddChildSheet({super.key});

  @override
  State<AddChildSheet> createState() => _AddChildSheetState();
}

class _AddChildSheetState extends State<AddChildSheet> {
  final _name = TextEditingController();
  DateTime? _birth;
  String? _gender;
  final _sections = <int>{};
  List<Section> _all = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    context.read<GymRepository>().sections().then((v) {
      if (mounted) setState(() => _all = v);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await context.read<SessionController>().addChild({
        'name': _name.text.trim(),
        if (_birth != null) 'birth_date': isoDate(_birth!),
        'gender': ?_gender,
        'section_ids': _sections.toList(),
      });
      if (mounted) Navigator.pop(context);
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
    final lang = context.read<SessionController>().lang;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.addChild, style: AppTheme.head(22)),
        const SizedBox(height: 18),
        LabeledField(label: s.childName, controller: _name, capitalization: TextCapitalization.words, onChanged: (_) => setState(() {})),
        const SizedBox(height: 14),
        DateField(
          label: s.birthDate,
          value: _birth,
          placeholder: s.pickDate,
          format: (d) => Fmt.full(d, lang),
          first: DateTime.now().subtract(const Duration(days: 365 * 18)),
          last: DateTime.now(),
          onPicked: (d) => setState(() => _birth = d),
        ),
        const SizedBox(height: 14),
        SegmentSwitch<String?>(options: [('m', s.genderM), ('f', s.genderF)], value: _gender, onChanged: (v) => setState(() => _gender = v)),
        const SizedBox(height: 14),
        Text(s.sectionsLabel, style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final sec in _all)
            Pressable(
              onTap: () => setState(() => _sections.contains(sec.id) ? _sections.remove(sec.id) : _sections.add(sec.id)),
              scale: 0.94,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                decoration: BoxDecoration(color: _sections.contains(sec.id) ? AppColors.parse(sec.color) : AppColors.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: _sections.contains(sec.id) ? AppColors.parse(sec.color) : AppColors.border)),
                child: Text(sec.name, style: TextStyle(fontWeight: FontWeight.w700, color: _sections.contains(sec.id) ? Colors.white : AppColors.textSecondary)),
              ),
            ),
        ]),
        const SizedBox(height: 22),
        PrimaryButton(label: s.add, loading: _busy, onTap: _name.text.trim().isEmpty ? null : _save),
      ]),
    );
  }
}
