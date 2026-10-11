import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/ring.dart';
import '../../core/widgets/sport.dart';
import '../../features/auth/login_screen.dart' show PhoneFormatter;
import '../../features/common/state_views.dart';
import '../../features/common/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../controllers.dart';
import '../models.dart';
import '../repository.dart';
import '../widgets.dart';

/// Поиск клиента по имени или телефону; администратор может завести нового по телефону.
/// [onPick] — режим выбора (продажа): вместо карточки возвращаем клиента.
class ClientsScreen extends StatefulWidget {
  final ValueChanged<StaffClient>? onPick;
  const ClientsScreen({super.key, this.onPick});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  late final ClientSearchController _c = ClientSearchController(context.read<StaffRepository>());
  final _q = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    _q.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final client = await showAppSheet<StaffClient>(context, builder: (_) => const NewClientSheet());
    if (client == null || !mounted) return;
    if (widget.onPick != null) {
      widget.onPick!(client);
    } else {
      context.push('/client/${client.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final canCreate = context.select<StaffSession, bool>((c) => c.can(Perm.clientsCreate));
    final picking = widget.onPick != null;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          if (picking) AppHeader(s.stSellChooseClient) else DisplayTitle(s.stNavClients, trailing: canCreate ? RoundButton(icon: Iconsax.user_add_copy, color: AppColors.lime, iconColor: AppColors.onLime, tooltip: s.stNewClient, onTap: _create) : null),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSizes.pad, 4, AppSizes.pad, 12),
            child: TextField(
              controller: _q,
              autofocus: picking,
              onChanged: (v) {
                _c.search(v);
                setState(() {});
              },
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 16),
              decoration: InputDecoration(
                hintText: s.stSearchHint,
                prefixIcon: const Icon(Iconsax.search_normal_1_copy, size: 20),
                suffixIcon: _q.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: s.close,
                        icon: const Icon(Iconsax.close_circle_copy, size: 20),
                        onPressed: () {
                          _q.clear();
                          _c.search('');
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _c,
              builder: (context, _) {
                if (_c.query.trim().length < 2) {
                  return EmptyState(
                    icon: Iconsax.user_search_copy,
                    text: s.stSearchEmpty,
                    action: canCreate ? SizedBox(width: 220, child: SecondaryButton(label: s.stNewClient, icon: Iconsax.user_add_copy, height: 46, onTap: _create)) : null,
                  );
                }
                if (_c.loading && _c.items.isEmpty) return const SkeletonList(count: 5, padding: EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 0));
                if (_c.error != null && _c.items.isEmpty) return ErrorState(message: staffErrorText(s, _c.error!), retryLabel: s.retry, onRetry: _c.run);
                if (_c.items.isEmpty) {
                  return EmptyState(
                    icon: Iconsax.user_remove_copy,
                    text: s.stSearchNothing,
                    action: canCreate ? SizedBox(width: 220, child: SecondaryButton(label: s.stNewClient, icon: Iconsax.user_add_copy, height: 46, onTap: _create)) : null,
                  );
                }
                return ListView(
                  padding: EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, picking ? 24 : tabBarInset(context)),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    for (final c in _c.items)
                      ClientRow(
                        client: c,
                        onTap: () => picking ? widget.onPick!(c) : context.push('/client/${c.id}'),
                        trailing: Icon(picking ? Iconsax.add_circle_copy : Iconsax.arrow_right_3_copy, size: 20, color: AppColors.text2),
                      ),
                  ],
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// Новый клиент: телефон и имя. Если номер уже есть — сервер вернёт существующего (без дублей).
class NewClientSheet extends StatefulWidget {
  const NewClientSheet({super.key});

  @override
  State<NewClientSheet> createState() => _NewClientSheetState();
}

class _NewClientSheetState extends State<NewClientSheet> {
  final _phone = TextEditingController();
  final _name = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    _name.dispose();
    super.dispose();
  }

  bool get _valid => _phone.text.replaceAll(RegExp(r'\D'), '').length == 10 && _name.text.trim().length >= 2;

  Future<void> _save() async {
    if (!_valid || _busy) return;
    setState(() => _busy = true);
    try {
      final c = await context.read<StaffRepository>().createClient(phone: '+7${_phone.text.replaceAll(RegExp(r'\D'), '')}', name: _name.text.trim());
      if (mounted) Navigator.of(context).pop(c);
    } catch (e) {
      if (mounted) showStaffError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.stNewClient, style: AppTheme.display(30)),
        const SizedBox(height: 6),
        Text(s.stNewClientSub, style: AppTheme.caption),
        const SizedBox(height: 18),
        LabeledField(
          label: s.stClientPhone,
          controller: _phone,
          hint: '700 000 00 00',
          keyboard: TextInputType.phone,
          formatters: [PhoneFormatter()],
          prefix: Padding(padding: const EdgeInsets.only(left: 16, right: 6), child: Text('+7', style: AppTheme.title(16, color: AppColors.text2))),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        LabeledField(label: s.stClientName, controller: _name, capitalization: TextCapitalization.words, onChanged: (_) => setState(() {})),
        const SizedBox(height: 20),
        PrimaryButton(label: s.stCreate, loading: _busy, onTap: _valid ? _save : null),
      ]),
    );
  }
}

/// Карточка клиента: позвонить / WhatsApp, отметить, продать, абонементы, дети, посещения, платежи, заметки.
class ClientCardScreen extends StatefulWidget {
  final int id;
  const ClientCardScreen({super.key, required this.id});

  @override
  State<ClientCardScreen> createState() => _ClientCardScreenState();
}

class _ClientCardScreenState extends State<ClientCardScreen> {
  late final DataController<ClientCard> _c = DataController(() => context.read<StaffRepository>().client(widget.id))..reload();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _checkin(ClientCard card) async {
    final s = S.of(context);
    final ok = await confirmAction(context, title: s.stCheckinConfirm(card.profile.name), body: s.stCheckinConfirmSub, action: s.stCheckinDo, icon: Iconsax.user_tick_copy);
    if (!ok || !mounted) return;
    await context.push('/checkin/${card.profile.id}');
    if (mounted) _c.reload(silent: true);
  }

  Future<void> _sell(ClientCard card) async {
    await context.push('/sell', extra: card.profile);
    if (mounted) _c.reload(silent: true);
  }

  Future<void> _addNote() async {
    final added = await showAppSheet<bool>(context, builder: (_) => _NoteSheet(profileId: widget.id));
    if (added == true && mounted) _c.reload(silent: true);
  }

  Future<void> _addChild() async {
    final child = await showAppSheet<StaffClient>(context, builder: (_) => _ChildSheet(parentId: widget.id));
    if (child != null && mounted) _c.reload(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.watch<StaffSession>();
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _c,
          builder: (context, _) {
            final card = _c.data;
            if (card == null) {
              return Column(children: [
                AppHeader(s.stOpenCard),
                Expanded(
                  child: _c.error != null
                      ? ErrorState(message: staffErrorText(s, _c.error!), retryLabel: s.retry, onRetry: _c.reload)
                      // скелетон в форме карточки: шапка с аватаром и тремя цифрами, кнопки, абонемент
                      : const Padding(
                          padding: EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 0),
                          child: Column(children: [
                            Skeleton(height: 190),
                            SizedBox(height: 12),
                            Row(children: [Expanded(child: Skeleton(height: 48, radius: AppSizes.rField)), SizedBox(width: AppSizes.gap), Expanded(child: Skeleton(height: 48, radius: AppSizes.rField))]),
                            SizedBox(height: 24),
                            SkeletonRow(),
                          ]),
                        ),
                ),
              ]);
            }
            return RefreshIndicator(
              color: AppColors.lime,
              backgroundColor: AppColors.surface2,
              onRefresh: () => refreshKeepingData(context, () => _c.reload(silent: true), error: () => _c.error),
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 32), children: [
                AppHeader(s.stOpenCard),
                Padding(padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad), child: _Head(card: card)),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                  child: Row(children: [
                    if (session.can(Perm.checkin)) Expanded(child: PrimaryButton(label: s.stCheckinDo, icon: Iconsax.user_tick_copy, height: 48, onTap: () => _checkin(card))),
                    if (session.can(Perm.checkin) && session.can(Perm.sell)) const SizedBox(width: AppSizes.gap),
                    if (session.can(Perm.sell)) Expanded(child: SecondaryButton(label: s.stQuickSellShort, icon: Iconsax.card_add_copy, height: 48, onTap: () => _sell(card))),
                  ]),
                ),
                SectionTitle(s.stMemberships),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                  child: card.memberships.isEmpty
                      ? AppCard(child: Text(s.stNoMembership, style: AppTheme.caption))
                      : Column(children: [for (final m in card.memberships) _MembershipTile(m: m)]),
                ),
                if (card.parent != null || card.children.isNotEmpty || (!card.profile.isChild && session.can(Perm.clientsCreate))) ...[
                  SectionTitle(card.parent != null ? s.stParent : s.stChildren, action: card.parent == null && session.can(Perm.clientsCreate) ? s.stAddChild : null, onAction: _addChild),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                    child: Column(children: [
                      for (final f in [?card.parent, ...card.children])
                        ClientRow(client: f, subtitle: f.isChild ? null : s.stParent, onTap: () => context.push('/client/${f.id}')),
                      if (card.parent == null && card.children.isEmpty) AppCard(child: Text(s.stEmptyList, style: AppTheme.caption)),
                    ]),
                  ),
                ],
                SectionTitle('${s.stVisits} · ${card.totalVisits}'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                  child: card.attendances.isEmpty
                      ? AppCard(child: Text(s.stEmptyList, style: AppTheme.caption))
                      : AppCard(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          child: Column(children: [for (final a in card.attendances.take(15)) _VisitLine(a: a)]),
                        ),
                ),
                if (card.payments != null) ...[
                  SectionTitle(s.stPayments),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                    child: card.payments!.isEmpty
                        ? AppCard(child: Text(s.stEmptyList, style: AppTheme.caption))
                        : AppCard(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            child: Column(children: [for (final p in card.payments!) _PaymentLine(p: p)]),
                          ),
                  ),
                ],
                SectionTitle(s.stNotes, action: s.stNoteAdd, onAction: _addNote),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
                  child: card.notes.isEmpty
                      ? AppCard(onTap: _addNote, child: Text(s.stNoteHint, style: AppTheme.caption))
                      : Column(children: [for (final n in card.notes) _NoteTile(n: n)]),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

class _Head extends StatelessWidget {
  final ClientCard card;
  const _Head({required this.card});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final p = card.profile;
    final m = card.activeMembership;
    final phone = p.phone;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        Row(children: [
          Avatar(url: p.avatarUrl, initials: p.initials, size: 72, ring: m != null),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name.isEmpty ? '—' : p.name.toUpperCase(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.display(24)),
              if (phone != null) ...[
                const SizedBox(height: 4),
                Text(_prettyPhone(phone), style: AppTheme.caption.copyWith(fontSize: 15)),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _Stat(value: '${card.streak.current}', label: s.stStreak, icon: Iconsax.flash_1_copy)),
          Expanded(child: _Stat(value: '${card.totalVisits}', label: s.stTotalVisits, icon: Iconsax.weight_1_copy)),
          Expanded(child: _Stat(value: m == null ? '—' : (m.unlimited ? '∞' : '${m.visitsLeft ?? 0}'), label: s.stVisitsLeft, icon: Iconsax.ticket_copy)),
        ]),
        if (phone != null) ...[
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: SecondaryButton(label: s.stCall, icon: Iconsax.call_copy, height: 44, onTap: () => openExternal(context, telUrl(phone)))),
            const SizedBox(width: AppSizes.gap),
            Expanded(child: SecondaryButton(label: s.stWhatsApp, icon: Iconsax.message_copy, height: 44, onTap: () => openExternal(context, whatsappUrl(phone)))),
          ]),
        ],
      ]),
    );
  }
}

String _prettyPhone(String p) {
  final d = p.replaceAll(RegExp(r'\D'), '');
  if (d.length != 11) return p;
  return '+${d[0]} ${d.substring(1, 4)} ${d.substring(4, 7)} ${d.substring(7, 9)} ${d.substring(9)}';
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  const _Stat({required this.value, required this.label, required this.icon});

  @override
  Widget build(BuildContext context) => Column(children: [
        Icon(icon, size: 18, color: AppColors.text2),
        const SizedBox(height: 4),
        Text(value, style: AppTheme.display(26)),
        Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 12, height: 1.15)),
      ]);
}

class _MembershipTile extends StatelessWidget {
  final Membership m;
  const _MembershipTile({required this.m});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        borderColor: m.isActive ? AppColors.lime.withValues(alpha: 0.6) : null,
        child: Row(children: [
          MembershipRing(used: m.visitsUsed, total: m.visitsTotal, size: 52, stroke: 6, child: Text(m.unlimited ? '∞' : '${m.visitsLeft ?? 0}', style: AppTheme.title(15, w: FontWeight.w500))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(16, w: FontWeight.w500)),
              const SizedBox(height: 4),
              Text(membershipLine(s, m, lang), style: AppTheme.caption.copyWith(fontSize: 13)),
            ]),
          ),
          StatusPill(statusLabel(s, m), color: statusColor(m)),
        ]),
      ),
    );
  }
}

class _VisitLine extends StatelessWidget {
  final StaffAttendance a;
  const _VisitLine({required this.a});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final when = '${dayLabel(s, a.date, lang)}, ${a.time}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Icon(a.method == 'manual' ? Iconsax.user_tick_copy : Iconsax.scan_barcode_copy, size: 18, color: AppColors.text2),
        const SizedBox(width: 10),
        Expanded(child: Text(a.section.name, style: AppTheme.title(15))),
        Text(when, style: AppTheme.caption.copyWith(fontSize: 13)),
      ]),
    );
  }
}

class _PaymentLine extends StatelessWidget {
  final StaffPayment p;
  const _PaymentLine({required this.p});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final when = p.createdAt == null ? '' : Fmt.dateTime(toAlmaty(p.createdAt!), lang);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Icon(saleMethodIcon(p.method), size: 18, color: AppColors.text2),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.plan ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.title(15)),
            Text([saleMethodLabel(s, p.method), when, if (p.comment.isNotEmpty) p.comment].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.caption.copyWith(fontSize: 12)),
          ]),
        ),
        Text(formatMoney(p.amount), style: AppTheme.title(15, w: FontWeight.w500)),
      ]),
    );
  }
}

class _NoteTile extends StatelessWidget {
  final StaffNote n;
  const _NoteTile({required this.n});

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(n.text, style: AppTheme.title(15)),
          const SizedBox(height: 6),
          Text([n.by ?? '', if (n.createdAt != null) Fmt.dateTime(toAlmaty(n.createdAt!), lang)].where((e) => e.isNotEmpty).join(' · '), style: AppTheme.caption.copyWith(fontSize: 12)),
        ]),
      ),
    );
  }
}

class _NoteSheet extends StatefulWidget {
  final int profileId;
  const _NoteSheet({required this.profileId});

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  final _t = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_t.text.trim().isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await context.read<StaffRepository>().addNote(widget.profileId, _t.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showStaffError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.stNoteAdd, style: AppTheme.title(20, w: FontWeight.w500)),
        const SizedBox(height: 12),
        TextField(controller: _t, autofocus: true, maxLines: 4, maxLength: 1000, onChanged: (_) => setState(() {}), decoration: InputDecoration(hintText: s.stNoteHint)),
        const SizedBox(height: 8),
        PrimaryButton(label: s.save, loading: _busy, onTap: _t.text.trim().isEmpty ? null : _save),
      ]),
    );
  }
}

class _ChildSheet extends StatefulWidget {
  final int parentId;
  const _ChildSheet({required this.parentId});

  @override
  State<_ChildSheet> createState() => _ChildSheetState();
}

class _ChildSheetState extends State<_ChildSheet> {
  final _name = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2 || _busy) return;
    setState(() => _busy = true);
    try {
      final c = await context.read<StaffRepository>().addChild(widget.parentId, name: _name.text.trim());
      HapticFeedback.lightImpact();
      if (mounted) Navigator.of(context).pop(c);
    } catch (e) {
      if (mounted) showStaffError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSizes.pad, 0, AppSizes.pad, 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s.stAddChild, style: AppTheme.title(20, w: FontWeight.w500)),
        const SizedBox(height: 12),
        LabeledField(label: s.stChildName, controller: _name, capitalization: TextCapitalization.words, onChanged: (_) => setState(() {})),
        const SizedBox(height: 16),
        PrimaryButton(label: s.save, loading: _busy, onTap: _name.text.trim().length < 2 ? null : _save),
      ]),
    );
  }
}
