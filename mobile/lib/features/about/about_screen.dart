import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../controllers/session_controller.dart';
import '../../core/app_text.dart';
import '../../core/format.dart';
import '../../core/links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/rich_doc.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';

/// Документы зала из админки: ключ маршрута → ключ текста в конфиге.
const kGymDocs = {
  'rules': 'rules_text',
  'offer': 'offer_text',
  'privacy': 'privacy_text',
};

String docTitle(S s, String key) => switch (key) {
  'rules' => s.aboutRules,
  'offer' => s.aboutOffer,
  _ => s.aboutPrivacy,
};

/// «О зале» (s9 CMS): всё — из админки (о зале, адрес и карта, телефоны, мессенджеры, часы, правила, реквизиты).
/// Пустые разделы не показываются; в шапке — лого и название зала.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.watch<SessionController>();
    final cfg = session.config;
    final lang = session.lang;
    final about = cfg.doc('about_text', lang);
    final map = mapUrl(cfg.mapUrl, cfg.lat, cfg.lng);
    final address = cfg.addressFor(lang);
    final docs = [
      for (final e in kGymDocs.entries)
        if (cfg.doc(e.value, lang).trim().isNotEmpty) e.key,
    ];
    final empty =
        about.isEmpty &&
        !cfg.hasContacts &&
        !cfg.hasHours &&
        docs.isEmpty &&
        !cfg.hasLegal;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(tx(context, 'aboutGym', s.aboutGym)),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  AppSizes.pad,
                  4,
                  AppSizes.pad,
                  32 + MediaQuery.viewPaddingOf(context).bottom,
                ),
                children: [
                  Row(
                    children: [
                      BrandEmblem(logoUrl: cfg.logoUrl, size: 64),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          cfg.gymName.toUpperCase(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.display(30),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (empty)
                    EmptyState(icon: Iconsax.building_copy, text: s.aboutEmpty),
                  if (about.isNotEmpty)
                    AppCard(
                      padding: const EdgeInsets.all(18),
                      child: RichDoc(about),
                    ),
                  if (cfg.hasContacts) ...[
                    SectionTitle(
                      s.aboutContacts,
                      padding: const EdgeInsets.fromLTRB(
                        0,
                        AppSizes.section,
                        0,
                        12,
                      ),
                    ),
                    if (address.isNotEmpty)
                      _Row(
                        icon: Iconsax.location_copy,
                        title: address,
                        subtitle: map == null ? null : s.aboutOpenMap,
                        onTap: map == null
                            ? null
                            : () => openExternal(context, map),
                      ),
                    for (final p in cfg.phones)
                      _Row(
                        icon: Iconsax.call_copy,
                        title: p,
                        onTap: () => openExternal(context, telUrl(p)),
                      ),
                    if (cfg.whatsapp.isNotEmpty ||
                        cfg.instagram.isNotEmpty ||
                        cfg.telegram.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            for (final (i, m) in [
                              if (cfg.whatsapp.isNotEmpty)
                                _Messenger(
                                  icon: Iconsax.message_text_copy,
                                  label: 'WhatsApp',
                                  onTap: () => openExternal(
                                    context,
                                    whatsappUrl(cfg.whatsapp),
                                  ),
                                ),
                              if (cfg.instagram.isNotEmpty)
                                _Messenger(
                                  icon: Iconsax.instagram_copy,
                                  label: 'Instagram',
                                  onTap: () => openExternal(
                                    context,
                                    instagramUrl(cfg.instagram),
                                  ),
                                ),
                              if (cfg.telegram.isNotEmpty)
                                _Messenger(
                                  icon: Iconsax.send_2_copy,
                                  label: 'Telegram',
                                  onTap: () => openExternal(
                                    context,
                                    telegramUrl(cfg.telegram),
                                  ),
                                ),
                            ].indexed) ...[
                              if (i > 0) const SizedBox(width: AppSizes.gap),
                              Expanded(child: m),
                            ],
                          ],
                        ),
                      ),
                  ],
                  if (cfg.hasHours) ...[
                    SectionTitle(
                      s.aboutHours,
                      padding: const EdgeInsets.fromLTRB(
                        0,
                        AppSizes.section,
                        0,
                        12,
                      ),
                    ),
                    _Hours(cfg: cfg, lang: lang),
                  ],
                  if (docs.isNotEmpty) ...[
                    SectionTitle(
                      s.aboutDocs,
                      padding: const EdgeInsets.fromLTRB(
                        0,
                        AppSizes.section,
                        0,
                        12,
                      ),
                    ),
                    for (final d in docs)
                      _Row(
                        icon: d == 'rules'
                            ? Iconsax.clipboard_text_copy
                            : Iconsax.document_text_copy,
                        title: docTitle(s, d),
                        chevron: true,
                        onTap: () => context.push('/doc/$d'),
                      ),
                  ],
                  if (cfg.hasLegal) ...[
                    SectionTitle(
                      s.aboutLegal,
                      padding: const EdgeInsets.fromLTRB(
                        0,
                        AppSizes.section,
                        0,
                        12,
                      ),
                    ),
                    AppCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${cfg.legal['legal_form'] ?? ''} ${cfg.legal['legal_name'] ?? ''}'
                                .trim(),
                            style: AppTheme.title(16, w: FontWeight.w500),
                          ),
                          for (final (label, key) in [
                            (s.legalBin, 'bin'),
                            (s.legalBank, 'bank_name'),
                            ('IBAN', 'iban'),
                            ('БИК', 'bik'),
                            (s.legalAddress, 'legal_address'),
                          ])
                            if ((cfg.legal[key] ?? '').isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 110,
                                      child: Text(
                                        label,
                                        style: AppTheme.title(
                                          14,
                                          color: AppColors.text2,
                                          w: FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: SelectableText(
                                        cfg.legal[key]!,
                                        style: AppTheme.title(
                                          14,
                                          w: FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool chevron;
  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.chevron = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ListRow(
        icon: icon,
        title: title,
        subtitle: subtitle,
        height: subtitle == null ? 64 : 72,
        onTap: onTap,
        trailing: onTap == null
            ? null
            : Icon(
                chevron ? Iconsax.arrow_right_3_copy : Iconsax.export_3_copy,
                size: 18,
                color: AppColors.text2,
              ),
      ),
    );
  }
}

class _Messenger extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Messenger({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: AppColors.surface2,
          borderRadius: BorderRadius.circular(AppSizes.rCard),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: AppColors.lime),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: AppTheme.title(
                  12,
                  color: AppColors.text2,
                  w: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Часы работы по дням недели; сегодняшний день подсвечен акцентом.
class _Hours extends StatelessWidget {
  final AppConfig cfg;
  final String lang;
  const _Hours({required this.cfg, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final today = almatyToday().weekday - 1;
    final monday = almatyToday().subtract(Duration(days: today));
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 7; i++)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${toBeginningOfSentenceCase(DateFormat.EEEE(lang).format(monday.add(Duration(days: i))))}${i == today ? ' · ${s.aboutToday}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.title(
                        15,
                        color: i == today ? AppColors.lime : AppColors.text2,
                        w: FontWeight.w400,
                      ),
                    ),
                  ),
                  Text(
                    cfg.hours[i].isEmpty ? s.aboutDayOff : cfg.hours[i],
                    style: AppTheme.title(
                      15,
                      color: cfg.hours[i].isEmpty
                          ? AppColors.text3
                          : AppColors.text,
                      w: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          if (cfg.hoursNote.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                cfg.hoursNote,
                style: AppTheme.caption.copyWith(fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }
}

/// Документ зала (правила, оферта, политика) — текст из админки в простой разметке.
class GymDocScreen extends StatelessWidget {
  final String docKey;
  const GymDocScreen({super.key, required this.docKey});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.watch<SessionController>();
    final text = session.config.doc(
      kGymDocs[docKey] ?? 'rules_text',
      session.lang,
    );
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AppHeader(docTitle(s, docKey)),
            Expanded(
              child: text.trim().isEmpty
                  ? EmptyState(
                      icon: Iconsax.document_text_copy,
                      text: s.aboutEmpty,
                    )
                  : ListView(
                      padding: EdgeInsets.fromLTRB(
                        AppSizes.pad,
                        4,
                        AppSizes.pad,
                        32 + MediaQuery.viewPaddingOf(context).bottom,
                      ),
                      children: [RichDoc(text)],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
