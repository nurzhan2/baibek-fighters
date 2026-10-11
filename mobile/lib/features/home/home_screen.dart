import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/schedule_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/app_text.dart';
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
import '../common/state_views.dart';
import '../common/ui_helpers.dart';
import 'home_cards.dart';
import 'news_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  /// выбранный чип секции над featured; null — «Все» (ближайшая тренировка из /home)
  int? _section;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final c = context.read<HomeController>();
    if (c.data == null) c.reload();
    // чипам нужны секции, а featured по секции — неделя расписания; грузим заранее, вкладка «Занятия» покажет то же
    final sc = context.read<ScheduleController>();
    if (sc.sections.isEmpty && !sc.loading) sc.reload(silent: true);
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

  @override
  Widget build(BuildContext context) {
    final c = context.watch<HomeController>();
    final s = S.of(context);
    final session = context.watch<SessionController>();

    Widget body;
    if (c.data == null && c.loading) {
      body = const _HomeSkeleton();
    } else if (c.data == null) {
      body = ScrollableFill(child: ErrorState(message: c.error == null ? s.errorGeneric : errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload));
    } else {
      body = _content(context, c, c.data!, session, s);
    }
    return TintBackground(
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(color: AppColors.lime, backgroundColor: AppColors.surface2, onRefresh: () => refreshKeepingData(context, () => c.reload(silent: true), error: () => c.error, hasData: () => c.data != null), child: body),
      ),
    );
  }

  Widget _content(BuildContext context, HomeController c, HomeData d, SessionController session, S s) {
    final lang = session.lang;
    final m = d.membership;
    // Без имени (онбординг пропущен) приветствие нейтральное: никаких выдуманных имён и «бойцов».
    final kk = lang == 'kk';
    final hasName = d.profile.firstName.isNotEmpty;
    final line1 = hasName ? tx(context, 'homeHeroNamed', kk ? 'Жекпеге дайынсың,' : 'Готов к бою,') : tx(context, 'helloNoName', s.helloNoName);
    final line2 = hasName ? '${d.profile.firstName}?' : tx(context, 'homeHeroAnon', kk ? 'Жекпеге дайынсың ба?' : 'Готов к бою?');
    final sc = context.watch<ScheduleController>();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: tabBarInset(context)),
      children: [
        _Header(data: d, session: session),
        // s18: семейный аккаунт — чей кабинет открыт, видно и переключается прямо на главной
        if (session.hasChildren) ...[const SizedBox(height: 14), ProfileSwitcher(session: session)],
        if (d.birthday != null) Padding(padding: kHomeBlockPad, child: BirthdayCardView(key: ValueKey('bd${d.birthday!.profileId}'), card: d.birthday!)),
        if (d.giftsReceived > 0)
          Padding(padding: kHomeBlockPad, child: GiftWaitingRow(count: d.giftsReceived, onTap: () => context.push('/gifts?redeem=1'))),
        const SizedBox(height: 20),
        Padding(padding: kPagePadding, child: HeroTitle(line1: line1, line2: line2)),
        const SizedBox(height: 20),
        Padding(
          padding: kPagePadding,
          child: Row(children: [
            Expanded(
              child: StatTile(
                color: AppColors.hot,
                icon: Iconsax.ticket_copy,
                label: tx(context, 'membershipCard', s.membershipCard),
                value: m == null ? '—' : (m.unlimited ? '∞' : '${m.visitsUsed} / ${m.visitsTotal}'),
                sub: m == null ? s.noMembership : (m.endsOn != null ? s.validUntil(Fmt.dayMonthShort(parseDate(m.endsOn!), lang)) : s.afterFirstVisit),
                onTap: () => context.push(m == null ? '/plans' : '/memberships'),
              ),
            ),
            const SizedBox(width: AppSizes.gap),
            Expanded(
              child: StatTile(
                color: AppColors.warm,
                icon: Iconsax.flash_1_copy,
                label: tx(context, 'streak', s.streak),
                value: '${d.streak.current}',
                sub: s.streakBest(d.streak.best.toString()),
                onTap: () => context.push('/achievements'),
              ),
            ),
          ]),
        ),
        // как «Basketball / Baseball…» у Sporty: чипы секций переключают featured-карточку под ними
        if (sc.sections.isNotEmpty) ...[
          const SizedBox(height: 16),
          FilterChips<int?>(
            items: [(null, s.all), for (final x in sc.sections) (x.id, x.nameFor(lang))],
            selected: _section,
            onChanged: (v) => setState(() => _section = v),
          ),
        ],
        const SizedBox(height: 16),
        Padding(
          padding: kPagePadding,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: KeyedSubtree(key: ValueKey(_section), child: _featured(context, c, d, sc, lang)),
          ),
        ),
        // «Как прошла тренировка?» — через час после отметки, в ленте (не модально)
        if (d.ratePrompt != null)
          Padding(padding: kHomeBlockPad, child: RateCard(key: ValueKey('rate${d.ratePrompt!.attendanceId}'), prompt: d.ratePrompt!, controller: c, lang: lang)),
        if (d.news.isNotEmpty) ...[
          SectionTitle(tx(context, 'news', s.news)),
          _NewsRow(news: d.news),
        ],
        if (session.config.aiEnabled) ...[const SizedBox(height: 22), const Padding(padding: kPagePadding, child: CaloriesCard())],
        SectionTitle(s.menuMore),
        Padding(padding: kPagePadding, child: _QuickActions()),
      ],
    );
  }

  /// «Все» — ближайшая тренировка с сервера; секция — ближайшее будущее занятие этой секции из недели расписания.
  Widget _featured(BuildContext context, HomeController c, HomeData d, ScheduleController sc, String lang) {
    void onQr() => context.push('/qr').then((_) => c.reload(silent: true));
    final id = _section;
    if (id == null) return _NextClassCard(item: d.nextClass, lang: lang, onQr: onQr);
    final now = DateTime.now();
    final next = sc.items.where((i) => i.section.id == id && !i.cancelled && i.startsAt.isAfter(now)).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return _NextClassCard(
      item: next.firstOrNull,
      lang: lang,
      onQr: onQr,
      onEmpty: () {
        sc.setSection(id);
        context.go('/schedule');
      },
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
    final unread = data.unreadNotifications;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 14, AppSizes.pad, 0),
      child: Row(children: [
        Semantics(
          button: true,
          label: S.of(context).s14ProfileMenu,
          child: Pressable(onTap: () => _onAvatar(context), scale: 0.92, child: Avatar(url: p.avatarUrl, initials: p.initials, size: 52, square: true)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.firstName.isNotEmpty ? p.firstName : (p.isChild ? '—' : S.of(context).s18Me), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(20)),
            const SizedBox(height: 2),
            // готовой строки «С возвращением» в l10n нет — локальная пара ru/kk
            Text(S.of(context).s19WelcomeBack, style: AppTheme.caption.copyWith(fontSize: 14)),
          ]),
        ),
        Semantics(
          button: true,
          label: unread > 0 ? S.of(context).s14NotificationsN(unread.toString()) : S.of(context).notifications,
          excludeSemantics: true,
          child: Pressable(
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
                child: const Icon(Iconsax.notification_copy, size: 24, color: AppColors.text),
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
                    child: Text(unread > 99 ? '99+' : '$unread', style: AppTheme.title(11, w: FontWeight.w500)),
                  ),
                ),
            ]),
          ),
        ),
        ),
      ]),
    );
  }
}

/// Тап на аватар: без детей — сразу профиль; с детьми — меню выбора, чей кабинет показывать (переключатель не живёт на главной).
void _onAvatar(BuildContext context) {
  final session = context.read<SessionController>();
  if (!session.hasChildren) return context.go('/profile');
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSizes.pad, 20, AppSizes.pad, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final p in session.profiles) ...[
            ListRow(
              leading: Avatar(url: p.avatarUrl, initials: p.initials, size: 52),
              title: p.firstName.isNotEmpty ? p.firstName : (p.isChild ? '—' : S.of(context).s18Me),
              selected: p.id == session.profileId,
              showCheck: true,
              onTap: () {
                session.selectProfile(p.id);
                Navigator.of(ctx).pop();
              },
            ),
            const SizedBox(height: 10),
          ],
          ListRow(
            icon: Iconsax.user_copy,
            title: S.of(context).navProfile,
            onTap: () {
              Navigator.of(ctx).pop();
              context.go('/profile');
            },
          ),
        ]),
      ),
    ),
  );
}

/// «Ерлан Нурпеисов» → «Ерлан Н.»
String _shortName(String full) {
  final parts = full.trim().split(RegExp(r'\s+'));
  if (parts.length < 2) return full;
  return '${parts.first} ${parts[1].substring(0, 1)}.';
}

/// Featured-карточка «Ближайшая тренировка» 1-в-1 с «Hawks Courtside Experience»: фото секции, теги время/тренер,
/// 2 метрики на фото, заголовок 22, подзаголовок и серая secondaryBtn «Мой QR» (как «Enter Sweepstakes»).
class _NextClassCard extends StatelessWidget {
  final ScheduleItem? item;
  final String lang;
  final VoidCallback onQr;
  final VoidCallback? onEmpty;
  const _NextClassCard({required this.item, required this.lang, required this.onQr, this.onEmpty});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final i = item;
    if (i == null) {
      return ListRow(icon: Iconsax.calendar_1_copy, title: s.noNextClass, onTap: onEmpty ?? () => context.go('/schedule'));
    }
    final until = untilText(s, i.startsAt.difference(DateTime.now()));
    final sec = context.read<ScheduleController>().sections.where((x) => x.id == i.section.id).firstOrNull;
    return FeaturedCard(
      photo: sectionPhotoName(i.section.name, isKids: sec?.isKids ?? false),
      photoUrl: sec?.photoUrl,
      photoIcon: Iconsax.weight_1_copy,
      tagLeft: '${dayLabel(s, i.date, lang)} ${i.startTime}',
      tagRight: i.trainerName == null ? null : _shortName(i.trainerName!),
      // у референса ровно 2 чипа-метрики — зал уходит в подзаголовок
      metrics: [
        (Iconsax.clock_1_copy, '${i.startTime}–${i.endTime}'),
        (Iconsax.timer_1_copy, until),
      ],
      title: sec?.nameFor(lang) ?? i.section.name,
      subtitle: i.room.isEmpty ? tx(context, 'nextClass', s.nextClass) : '${tx(context, 'nextClass', s.nextClass)} · ${i.room}',
      onTap: () => context.go('/schedule'),
      action: SecondaryButton(label: s.myQr, icon: Iconsax.scan_barcode_copy, height: 44, radius: 10, onTap: onQr),
    );
  }
}

class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    const arrow = Icon(Iconsax.arrow_right_3_copy, size: 20, color: AppColors.text2);
    final hasKids = context.watch<SessionController>().hasChildren;
    return Column(children: [
      ListRow(icon: Iconsax.cup_copy, title: s.s18Competitions, subtitle: s.s18CompetitionsSub, trailing: arrow, onTap: () => context.push('/competitions')),
      const SizedBox(height: 10),
      if (hasKids) ...[
        ListRow(icon: Iconsax.people_copy, title: s.s18Family, subtitle: s.s18FamilySub, trailing: arrow, onTap: () => context.push('/family')),
        const SizedBox(height: 10),
      ],
      ListRow(icon: Iconsax.timer_1_copy, title: s.roundTimer, subtitle: s.roundTimerSub, trailing: arrow, onTap: () => context.push('/timer')),
      const SizedBox(height: 10),
      ListRow(icon: Iconsax.ticket_copy, title: s.plansTitle, trailing: arrow, height: 72, onTap: () => context.push('/plans')),
      const SizedBox(height: 10),
      ListRow(icon: Iconsax.gift_copy, title: s.s18GiftPlan, subtitle: s.s18GiftPlanSub, trailing: arrow, onTap: () => context.push('/gifts')),
      const SizedBox(height: 10),
      ListRow(icon: Iconsax.profile_2user_copy, title: s.trainersTitle, trailing: arrow, height: 72, onTap: () => context.push('/trainers')),
    ]);
  }
}

/// Лента новостей зала: горизонтальные фото-карточки r18 с заголовком на тёмном низу; тап — полноэкранный фото-экран.
/// Сторис-кружки убраны (s7): у референса их нет, а подписи в 64 px резались «…».
class _NewsRow extends StatelessWidget {
  final List<NewsItem> news;
  const _NewsRow({required this.news});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: kPagePadding,
        itemCount: news.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSizes.gap),
        itemBuilder: (_, i) {
          final n = news[i];
          return Pressable(
            onTap: () => context.push('/news', extra: NewsViewArgs(news, i)),
            scale: 0.97,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSizes.rPhoto),
              child: SizedBox(
                width: 260,
                child: Stack(fit: StackFit.expand, children: [
                  NewsPhoto(item: n, index: i, alignment: const Alignment(0, -0.35)),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, AppColors.bg.withValues(alpha: 0.85)], stops: const [0.35, 1]),
                    ),
                  ),
                  if (n.isBanner) Positioned(top: 10, left: 10, child: TagPill(S.of(context).newsBannerTag)),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 12,
                    child: Text(n.titleFor(Localizations.localeOf(context).languageCode), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(16).copyWith(height: 1.25)),
                  ),
                ]),
              ),
            ),
          );
        },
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
