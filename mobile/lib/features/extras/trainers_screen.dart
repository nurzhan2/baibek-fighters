import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/extras_controller.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../common/state_views.dart';

/// Тренеры: фото, регалии, секции (ТЗ 4.9).
class TrainersScreen extends StatefulWidget {
  const TrainersScreen({super.key});

  @override
  State<TrainersScreen> createState() => _TrainersScreenState();
}

class _TrainersScreenState extends State<TrainersScreen> {
  @override
  void initState() {
    super.initState();
    context.read<ExtrasController>().loadTrainers();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ExtrasController>();
    final s = S.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(s.trainersTitle),
            Expanded(
              child: c.loading && c.trainers.isEmpty
                  ? const SkeletonList(count: 5, circle: 56, padding: EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 0))
                  : RefreshIndicator(
                      color: AppColors.lime,
                      backgroundColor: AppColors.surface2,
                      onRefresh: () => refreshKeepingData(context, c.loadTrainers, error: () => c.error, hasData: () => c.trainers.isNotEmpty),
                      child: c.error != null && c.trainers.isEmpty
                          ? ScrollableFill(child: ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.loadTrainers))
                          : c.trainers.isEmpty
                              ? ScrollableFill(child: EmptyState(icon: Iconsax.people_copy, text: s.s14NoTrainers, sub: s.s14NoTrainersSub))
                              : ListView(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 40),
                                  children: [
                                    for (final t in c.trainers)
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 10),
                                        child: _TrainerCard(t: t, c: c),
                                      ),
                                  ],
                                ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Инициалы тренера: реальных фото нет, поэтому круг surface3 с буквами.
String _initials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((e) => e.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'T';
  return parts.take(2).map((e) => e[0]).join().toUpperCase();
}

class _TrainerCard extends StatelessWidget {
  final Trainer t;
  final ExtrasController c;
  const _TrainerCard({required this.t, required this.c});

  String _secName(int id, String lang) => c.sections.where((e) => e.id == id).firstOrNull?.nameFor(lang) ?? '';

  String _sections(String lang) => [
    for (final id in t.sectionIds)
      if (_secName(id, lang).isNotEmpty) _secName(id, lang),
  ].join(' · ');

  // короткая пилюля-регалия справа; длинные тексты остаются только в шите, чтобы строка не распухала
  String? get _pill {
    final first = t.regalia.split(RegExp(r'[,;]')).first.trim();
    return first.isEmpty || first.length > 14 ? null : first;
  }

  Widget get _avatar => t.photoUrl != null && t.photoUrl!.isNotEmpty
      ? Avatar(url: t.photoUrl, initials: _initials(t.name), size: 56)
      : InitialsCircle(_initials(t.name), size: 56);

  @override
  Widget build(BuildContext context) {
    final secs = _sections(Localizations.localeOf(context).languageCode);
    return ListRow(
      leading: _avatar,
      title: t.name,
      subtitle: secs.isEmpty ? null : secs,
      pill: _pill,
      onTap: () => _open(context),
    );
  }

  void _open(BuildContext context) {
    final s = S.of(context);
    showAppSheet(
      context,
      builder: (_) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: t.photoUrl != null && t.photoUrl!.isNotEmpty
                  ? Avatar(
                      url: t.photoUrl,
                      initials: _initials(t.name),
                      size: 96,
                    )
                  : InitialsCircle(_initials(t.name), size: 96),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                t.name.toUpperCase(),
                style: AppTheme.display(28),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
            if (t.regalia.isNotEmpty) ...[
              Text(
                s.regaliaLabel,
                style: AppTheme.title(14, color: AppColors.text2),
              ),
              const SizedBox(height: 4),
              Text(
                t.regalia,
                style: AppTheme.title(
                  15,
                  color: AppColors.warm,
                ).copyWith(height: 1.4),
              ),
              const SizedBox(height: 14),
            ],
            if (t.bio.isNotEmpty)
              Text(
                t.bio,
                style: AppTheme.caption.copyWith(height: 1.5, fontSize: 15),
              ),
            const SizedBox(height: 16),
            Text(
              s.trainerSections,
              style: AppTheme.title(14, color: AppColors.text2),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in t.sectionIds)
                  if (_secName(id, Localizations.localeOf(context).languageCode).isNotEmpty) _chip(_secName(id, Localizations.localeOf(context).languageCode)),
              ],
            ),
            const SizedBox(height: 22),
            PrimaryButton(
              label: s.trialTitle,
              icon: Iconsax.weight_1_copy,
              onTap: () {
                Navigator.pop(context);
                context.push('/trial');
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: AppColors.surface3,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(text, style: AppTheme.title(13)),
  );
}
