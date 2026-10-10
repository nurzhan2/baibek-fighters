import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/gamification_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/ring.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

/// Ачивки, пояса и лидерборд (ТЗ 4.6).
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    context.read<GamificationController>().reload(silent: context.read<GamificationController>().achievements.isNotEmpty);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<GamificationController>();
    final s = S.of(context);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          AppHeader(s.achTitle),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 12),
            child: SegmentSwitch<int>(options: [(0, s.tabAchievements), (1, s.tabBelts), (2, s.tabLeaderboard)], value: _tab, onChanged: (v) => setState(() => _tab = v)),
          ),
          Expanded(
            child: c.loading && c.achievements.isEmpty
                ? const Padding(padding: EdgeInsets.all(AppSizes.pad), child: Skeleton(height: 300))
                : c.error != null && c.achievements.isEmpty
                    ? ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload)
                    : AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: switch (_tab) {
                        0 => _AchievementsTab(c: c, key: const ValueKey(0)),
                        1 => _BeltsTab(c: c, key: const ValueKey(1)),
                        _ => _BoardTab(c: c, key: const ValueKey(2)),
                      }),
          ),
        ]),
      ),
    );
  }
}

class _AchievementsTab extends StatelessWidget {
  final GamificationController c;
  const _AchievementsTab({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = context.watch<SessionController>().lang;
    return ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40), children: [
      AppCard(
        child: Row(children: [
          const IconBadge(Iconsax.cup_copy, size: 48, color: AppColors.lime),
          const SizedBox(width: 14),
          Expanded(child: Text(s.earnedOfTotal(c.earnedCount.toString(), c.achievements.length.toString()), style: AppTheme.title(18, w: FontWeight.w500))),
        ]),
      ),
      const SizedBox(height: 16),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.82,
        children: [for (final a in c.achievements) _Badge(a: a, lang: lang)],
      ),
    ]);
  }
}

/// Круг иконки ачивки: открытая — иконка lime в surface3, закрытая — text3 + замок.
class _BadgeIcon extends StatelessWidget {
  final Achievement a;
  final double size;
  const _BadgeIcon({required this.a, required this.size});

  @override
  Widget build(BuildContext context) {
    final earned = a.earned;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surface3,
              border: earned ? Border.all(color: AppColors.lime, width: 2) : null,
            ),
            child: Icon(iconByName(a.icon, fallback: Iconsax.cup_copy), size: size * 0.5, color: earned ? AppColors.lime : AppColors.text3),
          ),
        ),
        if (!earned)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: size * 0.34,
              height: size * 0.34,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.surface1),
              child: Icon(Iconsax.lock_1_copy, size: size * 0.2, color: AppColors.text3),
            ),
          ),
      ]),
    );
  }
}

class _Badge extends StatelessWidget {
  final Achievement a;
  final String lang;
  const _Badge({required this.a, required this.lang});

  @override
  Widget build(BuildContext context) {
    final earned = a.earned;
    return Pressable(
      onTap: () => _open(context),
      scale: 0.94,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rCard)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          _BadgeIcon(a: a, size: 54),
          const SizedBox(height: 8),
          Text(a.titleFor(lang), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(12, color: earned ? AppColors.text : AppColors.text3, w: FontWeight.w500)),
        ]),
      ),
    );
  }

  void _open(BuildContext context) {
    final s = S.of(context);
    showAppSheet(
      context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 30),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _BadgeIcon(a: a, size: 90),
          const SizedBox(height: 16),
          Text(a.titleFor(lang), style: AppTheme.display(30), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(a.descriptionFor(lang), textAlign: TextAlign.center, style: AppTheme.caption.copyWith(fontSize: 15, height: 1.4)),
          const SizedBox(height: 14),
          if (a.earned && a.earnedAt != null)
            StatusPill(s.achEarnedOn(Fmt.dayMonth(toAlmaty(a.earnedAt!), lang)), color: AppColors.lime, icon: Icons.check_circle_rounded)
          else
            StatusPill(s.achLocked, color: AppColors.text2, icon: Iconsax.lock_1_copy),
        ]),
      ),
    );
  }
}

class _BeltsTab extends StatelessWidget {
  final GamificationController c;
  const _BeltsTab({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.watch<SessionController>();
    final lang = session.lang;
    final level = c.level;
    final belts = session.config.belts;
    return ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40), children: [
      if (level != null)
        AppCard(
          padding: const EdgeInsets.all(22),
          child: Column(children: [
            Text(s.currentBelt, style: AppTheme.caption.copyWith(fontSize: 14)),
            const SizedBox(height: 14),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.3, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              // цвет пояса — только небольшой индикатор рядом с названием
              child: Container(
                width: 56,
                height: 14,
                decoration: BoxDecoration(color: AppColors.beltColors[level.code] ?? AppColors.text2, borderRadius: BorderRadius.circular(4)),
              ),
            ),
            const SizedBox(height: 14),
            Text(level.title(lang), textAlign: TextAlign.center, style: AppTheme.display(34)),
            const SizedBox(height: 14),
            ThinProgress(value: level.progress, color: AppColors.lime),
            const SizedBox(height: 10),
            Text(level.next == null ? s.beltTop : s.beltToNext(level.next!.title(lang), (level.next!.visits - level.visits).clamp(0, 9999).toString()), style: AppTheme.caption.copyWith(fontSize: 14)),
          ]),
        ),
      const SizedBox(height: 16),
      for (final b in belts)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Builder(builder: (_) {
            final reached = (level?.visits ?? 0) >= b.visits;
            final col = AppColors.beltColors[b.code] ?? AppColors.text2;
            return ListRow(
              leading: IconBadge(reached ? Iconsax.medal_star_copy : Iconsax.lock_1_copy, size: 56, color: reached ? AppColors.lime : AppColors.text3),
              badge: Container(width: 18, height: 18, decoration: BoxDecoration(shape: BoxShape.circle, color: col, border: Border.all(color: AppColors.surface2, width: 2))),
              title: b.title(lang),
              titleColor: reached ? AppColors.text : AppColors.text3,
              pill: s.beltVisitsFrom(b.visits.toString()),
              selected: b.code == level?.code,
              height: 72,
            );
          }),
        ),
    ]);
  }
}

/// Строка рейтинга: место Display-цифрой (топ-3 — lime/warm), своя строка с лаймовой обводкой.
class LeaderboardRow extends StatelessWidget {
  final LeaderboardEntry entry;
  const LeaderboardRow({super.key, required this.entry});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final e = entry;
    final rankColor = e.rank == 1 ? AppColors.lime : (e.rank <= 3 ? AppColors.warm : AppColors.text3);
    return ListRow(
      leading: ColoredBox(color: AppColors.surface3, child: Center(child: Text('${e.rank}', style: AppTheme.display(28, color: rankColor)))),
      title: e.me ? '${e.name} · ${s.youLabel}' : e.name,
      pill: s.visitsShort(e.visits.toString()),
      selected: e.me,
      height: 72,
    );
  }
}

class _BoardTab extends StatelessWidget {
  final GamificationController c;
  const _BoardTab({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.watch<SessionController>();
    final lang = session.lang;
    final board = c.leaderboard;
    return ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40), children: [
      FilterChips<int?>(
        padding: EdgeInsets.zero,
        items: [(null, s.all), for (final sec in c.sections) (sec.id, sec.name)],
        selected: c.boardSection,
        onChanged: (v) => c.setBoardSection(v),
      ),
      const SizedBox(height: 14),
      Text(s.leaderboardMonth(Fmt.monthYear(c.month, lang)), style: AppTheme.title(14, color: AppColors.text2)),
      const SizedBox(height: 12),
      if (board == null || board.items.isEmpty)
        SizedBox(height: 260, child: EmptyState(icon: Iconsax.ranking_copy, text: s.leaderboardEmpty, sub: s.leaderboardEmptySub))
      else ...[
        for (final e in board.items) Padding(padding: const EdgeInsets.only(bottom: 8), child: LeaderboardRow(entry: e)),
        if (board.myRank != null && !board.items.any((e) => e.me))
          ListRow(
            leading: ColoredBox(color: AppColors.surface3, child: Center(child: Text('${board.myRank}', style: AppTheme.display(28, color: AppColors.text2)))),
            title: s.yourPlace(board.myRank.toString()),
            pill: s.visitsShort(board.myVisits.toString()),
            selected: true,
            height: 72,
          ),
      ],
      const SizedBox(height: 18),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Material(type: MaterialType.transparency, child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeTrackColor: AppColors.lime,
          activeThumbColor: AppColors.onLime,
          title: Text(s.hideFromBoard, style: AppTheme.title(16)),
          subtitle: session.user?.hideFromLeaderboard == true ? Text(s.hiddenNote, style: AppTheme.caption) : null,
          value: session.user?.hideFromLeaderboard ?? false,
          onChanged: (v) async {
            try {
              await c.setHidden(v);
            } catch (e) {
              if (context.mounted) showError(context, e);
            }
          },
        )),
      ),
    ]);
  }
}
