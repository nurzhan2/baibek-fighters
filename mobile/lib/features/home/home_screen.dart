import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../ai/calories_card.dart';
import '../common/membership_card.dart';
import '../common/ui_helpers.dart';
import 'news_screen.dart';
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
    return TintBackground(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(color: AppColors.lime, backgroundColor: AppColors.surface2, onRefresh: () => c.reload(silent: true), child: body),
      ),
    );
  }

  Widget _content(BuildContext context, HomeController c, HomeData d, SessionController session, S s) {
    final lang = session.lang;
    final m = d.membership;
    // приветствие берём из существующих строк («Привет, Ерлан!») и делим на две строки героя
    final hello = (d.profile.firstName.isEmpty ? s.helloNoName : s.hello(d.profile.firstName)).trim();
    final sp = hello.indexOf(' ');
    final line1 = sp < 0 ? hello : hello.substring(0, sp);
    final line2 = sp < 0 ? '' : hello.substring(sp + 1);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 130),
      children: [
        _Header(data: d, session: session),
        if (session.hasChildren) _ProfileSwitcher(session: session),
        const SizedBox(height: 20),
        Padding(padding: kPagePadding, child: HeroTitle(line1: line1, line2: line2)),
        const SizedBox(height: 20),
        Padding(
          padding: kPagePadding,
          child: Row(children: [
            Expanded(
              child: StatTile(
                color: AppColors.hot,
                icon: Iconsax.ticket,
                label: s.membershipCard,
                value: m == null ? '—' : (m.unlimited ? '∞' : '${m.visitsUsed} / ${m.visitsTotal}'),
                sub: m == null ? s.noMembership : (m.endsOn != null ? s.validUntil(Fmt.dayMonthShort(parseDate(m.endsOn!), lang)) : s.afterFirstVisit),
                onTap: () => context.push(m == null ? '/plans' : '/memberships'),
              ),
            ),
            const SizedBox(width: AppSizes.gap),
            Expanded(
              child: StatTile(
                color: AppColors.warm,
                icon: Iconsax.flash_1,
                label: s.streak,
                value: '${d.streak.current}',
                sub: s.streakBest(d.streak.best.toString()),
                onTap: () => context.push('/achievements'),
              ),
            ),
          ]),
        ),
        SectionTitle(s.nextClass, action: s.all, onAction: () => context.go('/schedule')),
        Padding(
          padding: kPagePadding,
          child: _NextClassCard(item: d.nextClass, lang: lang, onQr: () => context.push('/qr').then((_) => c.reload(silent: true))),
        ),
        if (d.news.isNotEmpty) ...[
          SectionTitle(s.news),
          _NewsStories(news: d.news),
        ],
        if (session.config.aiEnabled) ...[const SizedBox(height: 22), const Padding(padding: kPagePadding, child: CaloriesCard())],
        SectionTitle(s.menuMore),
        Padding(padding: kPagePadding, child: _QuickActions()),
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
    final p = data.profile;
    final kk = session.lang == 'kk';
    final unread = data.unreadNotifications;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 14, AppSizes.pad, 0),
      child: Row(children: [
        Pressable(onTap: () => context.go('/profile'), scale: 0.92, child: Avatar(url: p.avatarUrl, initials: p.initials, size: 52, square: true)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.firstName.isEmpty ? '—' : p.firstName, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(20)),
            const SizedBox(height: 2),
            // готовой строки «С возвращением» в l10n нет — локальная пара ru/kk
            Text(kk ? 'Қайта оралуыңмен' : 'С возвращением', style: AppTheme.caption.copyWith(fontSize: 14)),
          ]),
        ),
        Pressable(
          onTap: () => context.push('/notifications'),
          scale: 0.92,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Iconsax.notification, size: 24, color: AppColors.text),
              ),
              if (unread > 0)
                Positioned(
                  top: -4,
                  right: -4,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.hot, borderRadius: BorderRadius.circular(9)),
                    child: Text(unread > 99 ? '99+' : '$unread', style: AppTheme.title(11, w: FontWeight.w600)),
                  ),
                ),
            ]),
          ),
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
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.fromLTRB(6, 4, 16, 4),
              decoration: BoxDecoration(
                gradient: sel ? AppColors.limeGrad : null,
                color: sel ? null : AppColors.surface2,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(children: [
                Avatar(url: p.avatarUrl, initials: p.initials, size: 36),
                const SizedBox(width: 8),
                Text(p.firstName.isEmpty ? '—' : p.firstName, style: AppTheme.title(15, color: sel ? AppColors.onLime : AppColors.text)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

/// «Ерлан Нурпеисов» → «Ерлан Н.»
String _shortName(String full) {
  final parts = full.trim().split(RegExp(r'\s+'));
  if (parts.length < 2) return full;
  return '${parts.first} ${parts[1].substring(0, 1)}.';
}

/// Featured-карточка «Ближайшая тренировка»: фото секции, теги дня/тренера, метрики, лаймовая «Мой QR».
class _NextClassCard extends StatelessWidget {
  final ScheduleItem? item;
  final String lang;
  final VoidCallback onQr;
  const _NextClassCard({required this.item, required this.lang, required this.onQr});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final i = item;
    if (i == null) {
      return ListRow(icon: Iconsax.calendar_1, title: s.noNextClass, onTap: () => context.go('/schedule'));
    }
    final until = untilText(s, i.startsAt.difference(DateTime.now()));
    return FeaturedCard(
      photo: sectionPhotoName(i.section.name),
      photoIcon: Iconsax.weight,
      tagLeft: '${dayLabel(s, i.date, lang)} ${i.startTime}',
      tagRight: i.trainerName == null ? null : _shortName(i.trainerName!),
      metrics: [
        (Iconsax.clock, '${i.startTime}–${i.endTime}'),
        (Iconsax.timer_1, until),
        if (i.room.isNotEmpty) (Iconsax.home_2, i.room),
      ],
      title: i.section.name,
      subtitle: s.nextClass,
      onTap: () => context.go('/schedule'),
      action: PrimaryButton(label: s.myQr, icon: Iconsax.scan_barcode, onTap: onQr),
    );
  }
}

class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    const arrow = Icon(Iconsax.arrow_right_3, size: 20, color: AppColors.text2);
    return Column(children: [
      ListRow(icon: Iconsax.timer_1, title: s.roundTimer, subtitle: s.roundTimerSub, trailing: arrow, onTap: () => context.push('/timer')),
      const SizedBox(height: 10),
      ListRow(icon: Iconsax.ticket, title: s.plansTitle, trailing: arrow, height: 72, onTap: () => context.push('/plans')),
      const SizedBox(height: 10),
      ListRow(icon: Iconsax.people, title: s.trainersTitle, trailing: arrow, height: 72, onTap: () => context.push('/trainers')),
    ]);
  }
}

/// Сторис-ряд новостей зала; тап открывает полноэкранный фото-экран. «Просмотрено» помним только пока жив экран.
class _NewsStories extends StatefulWidget {
  final List<NewsItem> news;
  const _NewsStories({required this.news});

  @override
  State<_NewsStories> createState() => _NewsStoriesState();
}

class _NewsStoriesState extends State<_NewsStories> {
  final Set<int> _seen = {};

  @override
  Widget build(BuildContext context) {
    return StoryRow(items: [
      for (var i = 0; i < widget.news.length; i++)
        StoryItem(
          label: widget.news[i].title,
          photo: newsPhotoName(i),
          icon: Iconsax.cup,
          seen: _seen.contains(widget.news[i].id),
          onTap: () {
            setState(() => _seen.add(widget.news[i].id));
            context.push('/news', extra: NewsViewArgs(widget.news, i));
          },
        ),
    ]);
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
