import 'package:flutter/material.dart';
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
      appBar: AppBar(title: Text(s.achTitle)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 12),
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
        gradient: const LinearGradient(colors: [Color(0xFF2B2306), AppColors.card]),
        borderColor: AppColors.gold.withValues(alpha: 0.4),
        child: Row(children: [
          const Icon(Icons.emoji_events_rounded, color: AppColors.gold, size: 40),
          const SizedBox(width: 14),
          Expanded(child: Text(s.earnedOfTotal(c.earnedCount.toString(), c.achievements.length.toString()), style: AppTheme.head(18))),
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
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: earned ? AppColors.gold.withValues(alpha: 0.6) : AppColors.border),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: earned ? const LinearGradient(colors: [AppColors.gold, Color(0xFFB88700)], begin: Alignment.topLeft, end: Alignment.bottomRight) : null,
              color: earned ? null : AppColors.cardHigh,
              boxShadow: earned ? [BoxShadow(color: AppColors.gold.withValues(alpha: 0.4), blurRadius: 16)] : null,
            ),
            child: Icon(iconByName(a.icon, fallback: Icons.emoji_events_rounded), color: earned ? Colors.black87 : AppColors.textSecondary.withValues(alpha: 0.6), size: 28),
          ),
          const SizedBox(height: 8),
          Text(a.titleFor(lang), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: earned ? AppColors.text : AppColors.textSecondary)),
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
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: a.earned ? const LinearGradient(colors: [AppColors.gold, Color(0xFFB88700)]) : null, color: a.earned ? null : AppColors.cardHigh),
            child: Icon(iconByName(a.icon, fallback: Icons.emoji_events_rounded), size: 46, color: a.earned ? Colors.black87 : AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          Text(a.titleFor(lang), style: AppTheme.head(22), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(a.descriptionFor(lang), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, height: 1.4)),
          const SizedBox(height: 14),
          if (a.earned && a.earnedAt != null)
            StatusPill(s.achEarnedOn(Fmt.dayMonth(toAlmaty(a.earnedAt!), lang)), color: AppColors.gold, icon: Icons.check_circle_rounded)
          else
            StatusPill(s.achLocked, color: AppColors.textSecondary, icon: Icons.lock_outline_rounded),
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
    final curColor = AppColors.beltColors[level?.code] ?? AppColors.gold;
    return ListView(padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40), children: [
      if (level != null)
        AppCard(
          padding: const EdgeInsets.all(22),
          child: Column(children: [
            Text(s.currentBelt.toUpperCase(), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.3, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 220,
                height: 34,
                decoration: BoxDecoration(color: curColor, borderRadius: BorderRadius.circular(8), boxShadow: [BoxShadow(color: curColor.withValues(alpha: 0.5), blurRadius: 24)]),
                child: Center(child: Container(width: 22, height: 34, color: Colors.black26)),
              ),
            ),
            const SizedBox(height: 16),
            Text(level.title(lang), style: AppTheme.head(26)),
            const SizedBox(height: 14),
            ThinProgress(value: level.progress, color: curColor == AppColors.beltColors['black'] ? AppColors.gold : curColor),
            const SizedBox(height: 10),
            Text(level.next == null ? s.beltTop : s.beltToNext(level.next!.title(lang), (level.next!.visits - level.visits).clamp(0, 9999).toString()), style: const TextStyle(color: AppColors.textSecondary)),
          ]),
        ),
      const SizedBox(height: 16),
      for (final b in belts)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Builder(builder: (_) {
            final reached = (level?.visits ?? 0) >= b.visits;
            final col = AppColors.beltColors[b.code] ?? AppColors.gold;
            return AppCard(
              padding: const EdgeInsets.all(14),
              borderColor: b.code == level?.code ? col : null,
              child: Row(children: [
                Container(width: 54, height: 20, decoration: BoxDecoration(color: reached ? col : col.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(5))),
                const SizedBox(width: 14),
                Expanded(child: Text(b.title(lang), style: TextStyle(fontWeight: FontWeight.w800, color: reached ? AppColors.text : AppColors.textSecondary))),
                Text(s.beltVisitsFrom(b.visits.toString()), style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                const SizedBox(width: 8),
                Icon(reached ? Icons.check_circle_rounded : Icons.lock_outline_rounded, size: 20, color: reached ? AppColors.success : AppColors.textSecondary),
              ]),
            );
          }),
        ),
    ]);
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
      SizedBox(
        height: 38,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          _chip(s.all, c.boardSection == null, () => c.setBoardSection(null), AppColors.primary),
          for (final sec in c.sections) ...[const SizedBox(width: 8), _chip(sec.name, c.boardSection == sec.id, () => c.setBoardSection(sec.id), AppColors.parse(sec.color))],
        ]),
      ),
      const SizedBox(height: 14),
      Text(s.leaderboardMonth(Fmt.monthYear(c.month, lang)), style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
      const SizedBox(height: 12),
      if (board == null || board.items.isEmpty)
        const SizedBox(height: 200, child: EmptyState(icon: Icons.leaderboard_rounded, text: '—'))
      else ...[
        for (final e in board.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: e.me ? AppColors.primary.withValues(alpha: 0.14) : AppColors.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: e.me ? AppColors.primary : AppColors.border),
              ),
              child: Row(children: [
                SizedBox(width: 34, child: e.rank <= 3 ? Icon(Icons.workspace_premium_rounded, color: [AppColors.gold, const Color(0xFFC0C0C8), const Color(0xFFCD7F32)][e.rank - 1]) : Text('${e.rank}', textAlign: TextAlign.center, style: AppTheme.head(16, color: AppColors.textSecondary))),
                const SizedBox(width: 8),
                Avatar(url: e.avatarUrl, initials: e.name.isEmpty ? '?' : e.name[0], size: 38),
                const SizedBox(width: 12),
                Expanded(child: Text(e.me ? '${e.name} · ${s.youLabel}' : e.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                Text(s.visitsShort(e.visits.toString()), style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
        if (board.myRank != null && !board.items.any((e) => e.me))
          AppCard(padding: const EdgeInsets.all(14), borderColor: AppColors.primary, child: Row(children: [Expanded(child: Text(s.yourPlace(board.myRank.toString()), style: const TextStyle(fontWeight: FontWeight.w800))), Text(s.visitsShort(board.myVisits.toString()))])),
      ],
      const SizedBox(height: 18),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(s.hideFromBoard, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: session.user?.hideFromLeaderboard == true ? Text(s.hiddenNote, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)) : null,
          value: session.user?.hideFromLeaderboard ?? false,
          onChanged: (v) => c.setHidden(v),
        ),
      ),
    ]);
  }

  Widget _chip(String label, bool sel, VoidCallback onTap, Color color) => Pressable(
        onTap: onTap,
        scale: 0.94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(color: sel ? color : AppColors.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: sel ? color : AppColors.border)),
          child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: sel ? Colors.white : AppColors.textSecondary)),
        ),
      );
}
