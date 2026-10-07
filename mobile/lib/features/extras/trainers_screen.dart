import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../controllers/extras_controller.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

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
      appBar: AppBar(title: Text(s.trainersTitle)),
      body: c.loading && c.trainers.isEmpty
          ? const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Column(children: [Skeleton(height: 120), SizedBox(height: 12), Skeleton(height: 120)]))
          : c.error != null && c.trainers.isEmpty
              ? ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.loadTrainers)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 40),
                  children: [for (final t in c.trainers) Padding(padding: const EdgeInsets.only(bottom: 14), child: _TrainerCard(t: t, c: c))],
                ),
    );
  }
}

class _TrainerCard extends StatelessWidget {
  final Trainer t;
  final ExtrasController c;
  const _TrainerCard({required this.t, required this.c});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => _open(context),
      padding: const EdgeInsets.all(16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Avatar(url: t.photoUrl, initials: t.name.isEmpty ? 'T' : t.name.split(' ').map((e) => e[0]).take(2).join(), size: 76, ring: true),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.name, style: AppTheme.head(18)),
            if (t.regalia.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(t.regalia, style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w600, fontSize: 13, height: 1.3))),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final id in t.sectionIds) if (c.sectionName(id).isNotEmpty) _chip(c.sectionName(id))]),
          ]),
        ),
      ]),
    );
  }

  Widget _chip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: AppColors.cardHigh, borderRadius: BorderRadius.circular(14)),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      );

  void _open(BuildContext context) {
    final s = S.of(context);
    showAppSheet(
      context,
      builder: (_) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 30),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Avatar(url: t.photoUrl, initials: t.name.isEmpty ? 'T' : t.name[0], size: 110, ring: true)),
          const SizedBox(height: 16),
          Center(child: Text(t.name, style: AppTheme.head(24), textAlign: TextAlign.center)),
          const SizedBox(height: 16),
          if (t.regalia.isNotEmpty) ...[
            Text(s.regaliaLabel.toUpperCase(), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(t.regalia, style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700, height: 1.4)),
            const SizedBox(height: 14),
          ],
          if (t.bio.isNotEmpty) Text(t.bio, style: const TextStyle(height: 1.5, color: AppColors.textSecondary, fontSize: 15)),
          const SizedBox(height: 16),
          Text(s.trainerSections.toUpperCase(), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final id in t.sectionIds) if (c.sectionName(id).isNotEmpty) _chip(c.sectionName(id))]),
          const SizedBox(height: 22),
          PrimaryButton(
            label: s.trialTitle,
            icon: Icons.sports_mma,
            onTap: () {
              Navigator.pop(context);
              context.push('/trial');
            },
          ),
        ]),
      ),
    );
  }
}
