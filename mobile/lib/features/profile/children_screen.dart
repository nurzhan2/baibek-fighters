import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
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
import '../../core/widgets/sport.dart';
import '../../data/repositories.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../common/consent_checkbox.dart';

/// Детские профили (ТЗ 4.1): у каждого свой QR, абонемент и стрик.
class ChildrenScreen extends StatelessWidget {
  const ChildrenScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final s = S.of(context);
    final kids = session.profiles.where((p) => p.isChild).toList();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(s.childrenTitle),
            Expanded(
              child: kids.isEmpty
                  ? EmptyState(
                      icon: Iconsax.people_copy,
                      text: s.s14NoChildren,
                      sub: s.s14NoChildrenSub,
                      action: SizedBox(
                        width: 240,
                        child: PrimaryButton(
                          label: s.addChild,
                          icon: Iconsax.add_copy,
                          onTap: () => _add(context),
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSizes.pad,
                        4,
                        AppSizes.pad,
                        40,
                      ),
                      children: [
                        for (final k in kids)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ListRow(
                              leading: Avatar(
                                url: k.avatarUrl,
                                initials: k.initials,
                                size: 56,
                              ),
                              title: k.name,
                              subtitle: k.birthDate != null
                                  ? Fmt.full(
                                      parseDate(k.birthDate!),
                                      session.lang,
                                    )
                                  : null,
                              onTap: () =>
                                  context.push('/edit-profile/${k.id}'),
                              trailing: RoundButton(
                                icon: Iconsax.trash_copy,
                                size: 44,
                                tooltip: s.delete,
                                iconColor: AppColors.danger,
                                color: AppColors.surface3,
                                onTap: () =>
                                    _confirmDelete(context, session, k),
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                        PrimaryButton(
                          label: s.addChild,
                          icon: Iconsax.add_copy,
                          onTap: () => _add(context),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _add(BuildContext context) {
    showAppSheet(context, builder: (_) => const AddChildSheet());
  }

  Future<void> _confirmDelete(
    BuildContext context,
    SessionController session,
    Profile k,
  ) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteChildQ),
        content: Text(s.deleteChildSub),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              s.delete,
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        ],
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
  bool _parentOk = false; // согласие родителя на обработку данных ребёнка

  @override
  void initState() {
    super.initState();
    context
        .read<GymRepository>()
        .sections()
        .then((v) {
          if (mounted) setState(() => _all = v);
        })
        .catchError((_) {});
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
        'parent_consent': true,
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.addChild, style: AppTheme.title(22, w: FontWeight.w500)),
          const SizedBox(height: 18),
          AppField(
            label: s.childName,
            controller: _name,
            prefix: const Icon(Iconsax.user_copy, size: 20, color: AppColors.text3),
            capitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
          ),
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
          SegmentSwitch<String?>(
            options: [('m', s.genderM), ('f', s.genderF)],
            value: _gender,
            onChanged: (v) => setState(() => _gender = v),
          ),
          const SizedBox(height: 18),
          Text(s.sectionsLabel, style: AppTheme.title(14)),
          const SizedBox(height: 8),
          // секции — карточки-выбор: иконка в круге surface3, выбранная — лаймовая обводка и галка
          for (final sec in _all)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ChoiceCard(
                icon: iconByName(sec.icon),
                label: sec.name,
                selected: _sections.contains(sec.id),
                onTap: () => setState(
                  () => _sections.contains(sec.id)
                      ? _sections.remove(sec.id)
                      : _sections.add(sec.id),
                ),
              ),
            ),
          const SizedBox(height: 14),
          ConsentCheckbox(
            value: _parentOk,
            onChanged: (v) => setState(() => _parentOk = v),
            lang: lang,
            spans: [
              ConsentSpan(s.parentConsentPre),
              ConsentSpan(s.parentConsentLink, 'parent-consent'),
              ConsentSpan(s.parentConsentPost),
            ],
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            label: s.add,
            loading: _busy,
            onTap: _name.text.trim().isEmpty || !_parentOk ? null : _save,
          ),
        ],
      ),
    );
  }
}
