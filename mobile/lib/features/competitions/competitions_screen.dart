import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../controllers/club_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/photo.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/client_features.dart';
import '../common/state_views.dart';

/// Цвета медалей — из палитры: золото — тёплая плитка, серебро — text2, бронза — красная плитка.
Color medalColor(int place) => switch (place) {
      1 => AppColors.tileOrange,
      2 => AppColors.text2,
      3 => AppColors.tileRed,
      _ => AppColors.text3,
    };

String placeLabel(S s, int place) => switch (place) {
      1 => s.s18Place1,
      2 => s.s18Place2,
      3 => s.s18Place3,
      _ => s.s18Participation,
    };

/// Соревнования (s18): «Турниры» — календарь с «Я участвую», «Результаты» — доска бойцов зала и медальный зачёт.
/// Всё — только из админки: пусто — честный пустой экран, без выдуманных людей.
class CompetitionsScreen extends StatefulWidget {
  final int initialTab;
  const CompetitionsScreen({super.key, this.initialTab = 0});

  @override
  State<CompetitionsScreen> createState() => _CompetitionsScreenState();
}

class _CompetitionsScreenState extends State<CompetitionsScreen> {
  late int _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    final c = context.read<CompetitionsController>();
    c.reload(silent: c.loaded);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = context.watch<CompetitionsController>();
    final lang = context.watch<SessionController>().lang;
    Widget body;
    if (!c.loaded && c.loading) {
      body = const SkeletonList();
    } else if (!c.loaded && c.error != null) {
      body = ScrollableFill(child: ErrorState(message: errorText(s, c.error!), retryLabel: s.retry, onRetry: c.reload));
    } else {
      body = _tab == 0 ? _tournaments(context, c, lang, s) : _results(context, c, lang, s);
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          AppHeader(s.s18Competitions),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 12),
            child: SegmentSwitch<int>(options: [(0, s.s18CompTournaments), (1, s.s18CompResults)], value: _tab, onChanged: (v) => setState(() => _tab = v)),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.lime,
              backgroundColor: AppColors.surface2,
              onRefresh: () => refreshKeepingData(context, () => c.reload(silent: true), error: () => c.error, hasData: () => c.loaded),
              child: body,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _tournaments(BuildContext context, CompetitionsController c, String lang, S s) {
    final up = c.list.upcoming;
    final past = c.list.past;
    if (up.isEmpty && past.isEmpty) {
      return ScrollableFill(child: EmptyState(icon: Iconsax.cup_copy, text: s.s18CompEmpty, sub: s.s18CompEmptySub));
    }
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40), children: [
      if (up.isEmpty) SizedBox(height: 200, child: EmptyState(icon: Iconsax.cup_copy, text: s.s18CompEmpty, sub: s.s18CompEmptySub)),
      for (final t in up) ...[
        TournamentCard(t: t, lang: lang, onTap: () => showTournamentSheet(context, t.id)),
        const SizedBox(height: 10),
      ],
      if (past.isNotEmpty) ...[
        SectionTitle(s.s18Past, padding: const EdgeInsets.fromLTRB(0, AppSizes.section, 0, 12)),
        for (final t in past) ...[
          TournamentCard(t: t, lang: lang, past: true, onTap: () => showTournamentSheet(context, t.id)),
          const SizedBox(height: 10),
        ],
      ],
    ]);
  }

  Widget _results(BuildContext context, CompetitionsController c, String lang, S s) {
    final b = c.board;
    final m = c.medals;
    if (b.items.isEmpty && m.tournaments == 0) {
      return ScrollableFill(child: EmptyState(icon: Iconsax.medal_star_copy, text: s.s18ResultsEmpty, sub: s.s18ResultsEmptySub));
    }
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 40), children: [
      if (m.tournaments > 0) ...[
        Text(s.s18MyMedals, style: AppTheme.title(18)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _MedalTile(place: 1, n: m.gold, label: s.s18Place1)),
          const SizedBox(width: AppSizes.gap),
          Expanded(child: _MedalTile(place: 2, n: m.silver, label: s.s18Place2)),
          const SizedBox(width: AppSizes.gap),
          Expanded(child: _MedalTile(place: 3, n: m.bronze, label: s.s18Place3)),
        ]),
      ],
      if (b.medalTable.isNotEmpty) ...[
        SectionTitle(s.s18MedalTable, padding: const EdgeInsets.fromLTRB(0, AppSizes.section, 0, 12)),
        for (final (i, r) in b.medalTable.indexed) ...[
          _MedalTableRow(rank: i + 1, row: r, me: s.s18Me),
          const SizedBox(height: 8),
        ],
      ],
      if (b.items.isNotEmpty) ...[
        SectionTitle(s.s18LatestResults, padding: const EdgeInsets.fromLTRB(0, AppSizes.section, 0, 12)),
        for (final r in b.items) ...[
          ResultRow(r: r, lang: lang),
          const SizedBox(height: 10),
        ],
      ],
    ]);
  }
}

/// Карточка турнира в стиле Dunkra: дата крупным Display слева, название, город/дисциплина, статус заявки.
class TournamentCard extends StatelessWidget {
  final Tournament t;
  final String lang;
  final bool past;
  final VoidCallback onTap;
  const TournamentCard({super.key, required this.t, required this.lang, this.past = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final d = parseDate(t.date);
    final mine = t.myEntries.isNotEmpty ? t.myEntries.first : null;
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Container(
            width: 64,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              gradient: past ? null : AppColors.limeGrad,
              color: past ? AppColors.surface3 : null,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(children: [
              Text('${d.day}', style: AppTheme.display(30, color: past ? AppColors.text : AppColors.onLime)),
              const SizedBox(height: 2),
              Text(Fmt.dayMonthShort(d, lang).split(' ').last.toUpperCase(), style: AppTheme.title(12, color: past ? AppColors.text2 : AppColors.onLime, w: FontWeight.w500)),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.nameFor(lang), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(17)),
              const SizedBox(height: 3),
              Text([t.city, t.discipline].where((e) => e.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (mine != null) _entryPill(s, mine.status),
                if (t.goingCount > 0) StatusPill(s.s18GoingN(t.goingCount.toString()), color: AppColors.text2, icon: Iconsax.people_copy),
                if (!past && mine == null && t.applyUntil != null && t.canApply)
                  StatusPill(s.s18ApplyUntil(Fmt.dayMonthShort(parseDate(t.applyUntil!), lang)), color: AppColors.warm, icon: Iconsax.clock_copy),
              ]),
            ]),
          ),
          const Icon(Iconsax.arrow_right_3_copy, size: 20, color: AppColors.text2),
        ]),
      ),
    );
  }
}

Widget _entryPill(S s, String status) => switch (status) {
      'going' => StatusPill(s.s18Going, color: AppColors.success, icon: Iconsax.tick_circle_copy),
      'declined' => StatusPill(s.s18Declined, color: AppColors.text3),
      _ => StatusPill(s.s18Applied, color: AppColors.warm, icon: Iconsax.clock_copy),
    };

class _MedalTile extends StatelessWidget {
  final int place;
  final int n;
  final String label;
  const _MedalTile({required this.place, required this.n, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(AppSizes.rTile)),
      child: Column(children: [
        Icon(Iconsax.medal_star_copy, color: medalColor(place), size: 28),
        const SizedBox(height: 6),
        Text('$n', style: AppTheme.display(30)),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 12)),
      ]),
    );
  }
}

class _MedalTableRow extends StatelessWidget {
  final int rank;
  final MedalRow row;
  final String me;
  const _MedalTableRow({required this.rank, required this.row, required this.me});

  @override
  Widget build(BuildContext context) {
    Widget count(int place, int n) => Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Iconsax.medal_star_copy, size: 16, color: medalColor(place)),
            const SizedBox(width: 3),
            Text('$n', style: AppTheme.title(15, color: n == 0 ? AppColors.text3 : AppColors.text)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(AppSizes.rCard),
        border: Border.all(color: row.me ? AppColors.lime : Colors.transparent, width: 1.5),
      ),
      child: Row(children: [
        SizedBox(width: 28, child: Text('$rank', style: AppTheme.display(20, color: AppColors.text2))),
        Expanded(child: Text(row.me ? '${row.fighter} · $me' : row.fighter, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(16))),
        count(1, row.gold),
        count(2, row.silver),
        count(3, row.bronze),
      ]),
    );
  }
}

/// Результат бойца: фото с пьедестала (если есть) или медаль, имя, место, турнир.
class ResultRow extends StatelessWidget {
  final TournamentResult r;
  final String lang;
  const ResultRow({super.key, required this.r, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final photo = absoluteUrl(r.photoUrl);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(AppSizes.rCard),
        border: Border.all(color: r.me ? AppColors.lime : Colors.transparent, width: 1.5),
      ),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 64,
            height: 64,
            child: photo == null
                ? Container(color: AppColors.surface3, child: Icon(Iconsax.medal_star_copy, color: medalColor(r.place), size: 30))
                : NetImage(photo, fallback: () => Container(color: AppColors.surface3)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.me ? '${r.fighter} · ${s.s18Me}' : r.fighter, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(17)),
            const SizedBox(height: 2),
            Text(r.tournamentFor(lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption),
            if (r.category.isNotEmpty) Text(r.category, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 13, color: AppColors.text3)),
          ]),
        ),
        const SizedBox(width: 8),
        StatusPill(placeLabel(s, r.place), color: medalColor(r.place), icon: r.place > 0 ? Iconsax.medal_star_copy : null),
      ]),
    );
  }
}

/// Карточка турнира: описание, положение, кто едет, «Я участвую» (за себя или ребёнка), отзыв заявки.
Future<void> showTournamentSheet(BuildContext context, int id) => showAppSheet<void>(context, builder: (_) => _TournamentSheet(id: id));

class _TournamentSheet extends StatefulWidget {
  final int id;
  const _TournamentSheet({required this.id});

  @override
  State<_TournamentSheet> createState() => _TournamentSheetState();
}

class _TournamentSheetState extends State<_TournamentSheet> {
  Tournament? _t;
  Object? _error;
  int? _profile;
  bool _busy = false;
  final _weight = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final t = await context.read<CompetitionsController>().details(widget.id);
      if (mounted) setState(() => _t = t);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _act(Future<void> Function() fn, String done) async {
    setState(() => _busy = true);
    try {
      await fn();
      await _load();
      if (mounted) showSnack(context, done);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.watch<SessionController>();
    final lang = session.lang;
    final t = _t;
    if (t == null) {
      return SizedBox(
        height: 260,
        child: _error == null
            ? const Center(child: CircularProgressIndicator())
            : ErrorState(message: errorText(s, _error!), retryLabel: s.retry, onRetry: () {
                setState(() => _error = null);
                _load();
              }),
      );
    }
    _profile ??= session.profileId;
    final entry = t.entryFor(_profile!);
    final start = parseDate(t.date);
    final dates = t.dateEnd == null ? Fmt.full(start, lang) : '${Fmt.dayMonth(start, lang)} – ${Fmt.full(parseDate(t.dateEnd!), lang)}';
    final c = context.read<CompetitionsController>();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t.nameFor(lang).toUpperCase(), style: AppTheme.display(30, height: 1.0)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          TagPill(dates, icon: Iconsax.calendar_1_copy, bg: AppColors.surface3),
          if (t.city.isNotEmpty) TagPill(t.city, icon: Iconsax.location_copy, bg: AppColors.surface3),
          if (t.discipline.isNotEmpty) TagPill(t.discipline, icon: Iconsax.cup_copy, bg: AppColors.surface3),
        ]),
        if (t.descriptionFor(lang).isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(t.descriptionFor(lang), style: AppTheme.title(15, color: AppColors.text2).copyWith(height: 1.4)),
        ],
        if (t.linkUrl != null && t.linkUrl!.isNotEmpty) ...[
          const SizedBox(height: 14),
          SecondaryButton(label: s.s18Regulations, icon: Iconsax.document_text_copy, height: 44, radius: 10, onTap: () => openExternal(context, t.linkUrl!)),
        ],
        if (t.going.isNotEmpty) ...[
          SectionTitle(s.s18GoingList, padding: const EdgeInsets.fromLTRB(0, 18, 0, 10)),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final n in t.going) TagPill(n, icon: Iconsax.user_copy, bg: AppColors.surface2)]),
        ],
        if (t.results.isNotEmpty) ...[
          SectionTitle(s.s18CompResults, padding: const EdgeInsets.fromLTRB(0, 18, 0, 10)),
          for (final r in t.results) Padding(padding: const EdgeInsets.only(bottom: 8), child: ResultRow(r: r, lang: lang)),
        ],
        if (session.hasChildren && (t.canApply || t.myEntries.isNotEmpty)) ...[
          SectionTitle(s.s18WhoApplies, padding: const EdgeInsets.fromLTRB(0, 18, 0, 10)),
          FilterChips<int>(
            padding: EdgeInsets.zero,
            items: [for (final p in session.profiles) (p.id, p.isChild ? (p.firstName.isEmpty ? '—' : p.firstName) : s.s18Me)],
            selected: _profile!,
            onChanged: (v) => setState(() => _profile = v),
          ),
        ],
        const SizedBox(height: 18),
        if (entry != null) ...[
          Row(children: [_entryPill(s, entry.status), if (entry.weightClass.isNotEmpty) ...[const SizedBox(width: 8), Text(entry.weightClass, style: AppTheme.caption)]]),
          if (entry.status == 'applied') ...[
            const SizedBox(height: 12),
            SecondaryButton(label: s.s18Withdraw, onTap: _busy ? null : () => _act(() => c.withdraw(t.id, _profile!), s.s18Withdraw)),
          ],
        ] else if (t.canApply) ...[
          LabeledField(label: s.s18WeightClass, controller: _weight, hint: s.s19WeightHint),
          const SizedBox(height: 14),
          PrimaryButton(label: s.s18ApplyBtn, icon: Iconsax.cup_copy, loading: _busy, onTap: () => _act(() => c.apply(t.id, _profile!, weightClass: _weight.text.trim()), s.s18ApplySent)),
          if (t.applyUntil != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(s.s18ApplyUntil(Fmt.dayMonth(parseDate(t.applyUntil!), lang)), style: AppTheme.caption)),
        ] else if ((t.dateEnd ?? t.date).compareTo(isoDate(DateTime.now())) >= 0)
          Text(s.s18ApplyClosed, style: AppTheme.caption),
      ]),
    );
  }
}
