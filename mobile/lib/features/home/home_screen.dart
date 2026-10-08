import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/flame.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/ring.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../ai/calories_card.dart';
import '../common/membership_card.dart';
import '../common/ui_helpers.dart';
import 'rating_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int? _ratingShownFor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final c = context.read<HomeController>();
    if (c.data == null) c.reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) context.read<HomeController>().reload(silent: true);
  }

  void _maybeAskRating(HomeController c) {
    final a = c.pendingRating;
    if (a == null || _ratingShownFor == a.id) return;
    // не перебиваем другие экраны: оценка — только когда главная реально на виду
    if (ModalRoute.of(context)?.isCurrent != true || !TickerMode.valuesOf(context).enabled) return;
    _ratingShownFor = a.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showRatingSheet(context, c);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<HomeController>();
    final s = S.of(context);
    final session = context.watch<SessionController>();
    _maybeAskRating(c);

    Widget body;
    if (c.data == null && c.loading) {
      body = const _HomeSkeleton();
    } else if (c.data == null) {
      body = ErrorState(message: c.error == null ? s.errorGeneric : errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload);
    } else {
      body = _content(context, c, c.data!, session, s);
    }
    return GlowBackground(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(color: AppColors.primary, backgroundColor: AppColors.card, onRefresh: () => c.reload(silent: true), child: body),
      ),
    );
  }

  Widget _content(BuildContext context, HomeController c, HomeData d, SessionController session, S s) {
    final lang = session.lang;
    final m = d.membership;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 120),
      children: [
        _Header(data: d, session: session),
        if (session.hasChildren) _ProfileSwitcher(session: session),
        const SizedBox(height: 14),
        Padding(
          padding: kPagePadding,
          child: m == null
              ? NoMembershipCard(onBuy: () => context.push('/plans'))
              : MembershipCardView(
                  membership: m,
                  lang: lang,
                  onQr: () => context.push('/qr').then((_) => c.reload(silent: true)),
                  onRenew: () => context.push('/plans'),
                  onTap: () => context.push('/memberships'),
                ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: kPagePadding,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _StreakCard(streak: d.streak)),
              const SizedBox(width: 12),
              Expanded(child: _BeltCard(level: d.level, total: d.totalVisits, lang: lang, onTap: () => context.push('/achievements'))),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        Padding(padding: kPagePadding, child: _WeekCard(data: d, lang: lang)),
        if (session.config.aiEnabled) ...[const SizedBox(height: 14), const Padding(padding: kPagePadding, child: CaloriesCard())],
        SectionHeader(s.nextClass, action: s.all, onAction: () => context.go('/schedule')),
        Padding(padding: kPagePadding, child: _NextClassCard(item: d.nextClass, lang: lang)),
        SectionHeader(s.menuMore),
        Padding(padding: kPagePadding, child: _QuickActions()),
        if (d.news.isNotEmpty) ...[SectionHeader(s.news), _NewsCarousel(news: d.news)],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final HomeData data;
  final SessionController session;
  const _Header({required this.data, required this.session});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = data.profile;
    final name = p.firstName;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 14, AppSizes.pad, 0),
      child: Row(children: [
        Pressable(onTap: () => context.go('/profile'), scale: 0.92, child: Avatar(url: p.avatarUrl, initials: p.initials, size: 52, ring: true)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name.isEmpty ? s.helloNoName : s.hello(name), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.head(22)),
            const SizedBox(height: 3),
            Text(Fmt.full(almatyToday(), session.lang), style: const TextStyle(color: AppColors.textSecondary)),
          ]),
        ),
        RoundButton(
          icon: Icons.notifications_rounded,
          onTap: () => context.push('/notifications'),
          badge: data.unreadNotifications > 0
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  constraints: const BoxConstraints(minWidth: 17),
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(9), border: Border.all(color: AppColors.bg, width: 1.5)),
                  child: Text('${data.unreadNotifications}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                )
              : null,
        ),
      ]),
    );
  }
}

class _ProfileSwitcher extends StatelessWidget {
  final SessionController session;
  const _ProfileSwitcher({required this.session});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 14, AppSizes.pad, 0),
        itemCount: session.profiles.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final p = session.profiles[i];
          final sel = p.id == session.profileId;
          return Pressable(
            onTap: () => session.selectProfile(p.id),
            scale: 0.94,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.fromLTRB(6, 4, 16, 4),
              decoration: BoxDecoration(
                color: sel ? AppColors.primary : AppColors.card,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: sel ? AppColors.primary : AppColors.border),
              ),
              child: Row(children: [
                Avatar(url: p.avatarUrl, initials: p.initials, size: 36),
                const SizedBox(width: 8),
                Text(p.firstName.isEmpty ? '—' : p.firstName, style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  final Streak streak;
  const _StreakCard({required this.streak});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.streak.toUpperCase(), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        StreakFlame(value: streak.current, size: 40),
        const SizedBox(height: 4),
        Text(s.streakCaption, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        const SizedBox(height: 10),
        Row(children: [
          const Icon(Icons.ac_unit_rounded, size: 14, color: AppColors.frozen),
          const SizedBox(width: 5),
          Expanded(child: Text(s.streakFreezes(streak.freezesLeft.toString()), style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
        ]),
        const SizedBox(height: 3),
        Text(s.streakBest(streak.best.toString()), style: const TextStyle(fontSize: 12, color: AppColors.gold, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _BeltCard extends StatelessWidget {
  final Level level;
  final int total;
  final String lang;
  final VoidCallback onTap;
  const _BeltCard({required this.level, required this.total, required this.lang, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final color = AppColors.beltColors[level.code] ?? AppColors.gold;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.beltLabel.toUpperCase(), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Container(
          height: 18,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), color: color, boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 12)]),
        ),
        const SizedBox(height: 10),
        Text(level.title(lang), style: AppTheme.head(18)),
        const SizedBox(height: 8),
        ThinProgress(value: level.progress, color: color == AppColors.beltColors['black'] ? AppColors.gold : color),
        const SizedBox(height: 8),
        Text(
          level.next == null ? s.beltTop : s.beltToNext(level.next!.title(lang), (level.next!.visits - total).clamp(0, 9999).toString()),
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ]),
    );
  }
}

class _WeekCard extends StatelessWidget {
  final HomeData data;
  final String lang;
  const _WeekCard({required this.data, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final done = data.week.where((d) => d.trained).length;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.thisWeek, style: AppTheme.head(16)),
              if (data.streak.weekCurrent > 0) ...[
                const SizedBox(height: 8),
                StatusPill(s.weekStreak(data.streak.weekCurrent.toString()), color: AppColors.gold, icon: Icons.bolt_rounded),
              ],
            ]),
          ),
          Text('$done / ${data.streak.weeklyNorm}', style: AppTheme.head(22, color: done >= data.streak.weeklyNorm ? AppColors.success : AppColors.textSecondary)),
        ]),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [for (final d in data.week) _DayDot(day: d, label: Fmt.weekdayShort(parseDate(d.date), lang))],
        ),
      ]),
    );
  }
}

class _DayDot extends StatelessWidget {
  final WeekDay day;
  final String label;
  const _DayDot({required this.day, required this.label});

  @override
  Widget build(BuildContext context) {
    final trained = day.trained;
    return Column(children: [
      Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: day.today ? AppColors.text : AppColors.textSecondary)),
      const SizedBox(height: 8),
      AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: trained ? AppColors.primary : Colors.transparent,
          border: Border.all(color: trained ? AppColors.primary : (day.today ? AppColors.text : AppColors.border), width: day.today ? 2 : 1.5),
          boxShadow: trained ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.45), blurRadius: 12)] : null,
        ),
        child: trained ? const Icon(Icons.check_rounded, size: 20) : null,
      ),
    ]);
  }
}

class _NextClassCard extends StatelessWidget {
  final ScheduleItem? item;
  final String lang;
  const _NextClassCard({required this.item, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final i = item;
    if (i == null) {
      return AppCard(child: Row(children: [const Icon(Icons.event_busy_rounded, color: AppColors.textSecondary), const SizedBox(width: 12), Expanded(child: Text(s.noNextClass, style: const TextStyle(color: AppColors.textSecondary)))]));
    }
    final color = AppColors.parse(i.section.color);
    final until = untilText(s, i.startsAt.difference(DateTime.now()));
    return AppCard(
      onTap: () => context.go('/schedule'),
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(children: [
          Container(width: 6, decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.horizontal(left: Radius.circular(AppSizes.radius)))),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(i.section.name, style: AppTheme.head(19))),
                  StatusPill(until, color: AppColors.primary, icon: Icons.schedule_rounded),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  const Icon(Icons.access_time_rounded, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Text('${dayLabel(s, i.date, lang)}, ${i.startTime}–${i.endTime}', style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
                if (i.trainerName != null) ...[
                  const SizedBox(height: 6),
                  Row(children: [
                    const Icon(Icons.person_rounded, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${i.trainerName}${i.room.isEmpty ? '' : ' · ${i.room}'}', style: const TextStyle(color: AppColors.textSecondary), overflow: TextOverflow.ellipsis)),
                  ]),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Column(children: [
      AppCard(
        onTap: () => context.push('/timer'),
        gradient: const LinearGradient(colors: [AppColors.primaryDark, Color(0xFF2A1013)]),
        borderColor: AppColors.primary.withValues(alpha: 0.4),
        child: Row(children: [
          Container(width: 52, height: 52, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.primary), child: const Icon(Icons.timer_rounded, size: 28)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.roundTimer, style: AppTheme.head(17)), const SizedBox(height: 3), Text(s.roundTimerSub, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))])),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _Tile(icon: Icons.confirmation_number_rounded, label: s.plansTitle, onTap: () => context.push('/plans'))),
        const SizedBox(width: 12),
        Expanded(child: _Tile(icon: Icons.emoji_events_rounded, label: s.achTitle, color: AppColors.gold, onTap: () => context.push('/achievements'))),
        const SizedBox(width: 12),
        Expanded(child: _Tile(icon: Icons.sports_mma, label: s.trainersTitle, onTap: () => context.push('/trainers'))),
      ]),
    ]);
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  const _Tile({required this.icon, required this.label, required this.onTap, this.color = AppColors.primary});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Column(children: [
        Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.15)), child: Icon(icon, color: color)),
        const SizedBox(height: 8),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
      ]),
    );
  }
}

class _NewsCarousel extends StatelessWidget {
  final List<NewsItem> news;
  const _NewsCarousel({required this.news});

  @override
  Widget build(BuildContext context) {
    final gradients = [
      const [Color(0xFFB30500), Color(0xFF3A0A0C)],
      const [Color(0xFF7A5A00), Color(0xFF241A05)],
      const [Color(0xFF1F2A5C), Color(0xFF0E1226)],
    ];
    return SizedBox(
      height: 168,
      child: PageView.builder(
        controller: PageController(viewportFraction: 0.88),
        padEnds: false,
        itemCount: news.length,
        itemBuilder: (_, i) {
          final n = news[i];
          final img = absoluteUrl(n.imageUrl);
          return Padding(
            padding: EdgeInsets.only(left: i == 0 ? AppSizes.pad : 6, right: 6),
            child: Pressable(
              scale: 0.97,
              onTap: () => _open(context, n),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSizes.radius + 2),
                  gradient: LinearGradient(colors: gradients[i % gradients.length], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  image: img == null ? null : DecorationImage(image: NetworkImage(img), fit: BoxFit.cover, colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: 0.5), BlendMode.darken)),
                ),
                padding: const EdgeInsets.all(20),
                child: Stack(children: [
                  const Positioned(right: -10, top: -10, child: Icon(Icons.emoji_events_rounded, size: 110, color: Colors.white10)),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text(n.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.head(20)),
                    const SizedBox(height: 8),
                    Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, height: 1.35)),
                  ]),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  void _open(BuildContext context, NewsItem n) {
    showAppSheet(
      context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 28),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n.title, style: AppTheme.head(22)),
          const SizedBox(height: 12),
          Text(n.body, style: const TextStyle(height: 1.5, fontSize: 16, color: AppColors.textSecondary)),
        ]),
      ),
    );
  }
}


class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(AppSizes.pad), children: const [
      Skeleton(height: 56, radius: 28),
      SizedBox(height: 18),
      Skeleton(height: 210, radius: 26),
      SizedBox(height: 14),
      Row(children: [Expanded(child: Skeleton(height: 150)), SizedBox(width: 12), Expanded(child: Skeleton(height: 150))]),
      SizedBox(height: 14),
      Skeleton(height: 120),
    ]);
  }
}
