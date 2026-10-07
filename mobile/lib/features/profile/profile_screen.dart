import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/session_controller.dart';
import '../../core/config.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../l10n/app_localizations.dart';

const kAppVersion = '1.0.0';

/// Профиль, язык, уведомления, выход и удаление аккаунта (ТЗ 4.9).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final home = context.watch<HomeController>().data;
    final s = S.of(context);
    final p = session.ownProfile ?? session.profile;
    final belt = home?.level;
    return GlowBackground(
      height: 300,
      child: SafeArea(
        bottom: false,
        child: ListView(padding: const EdgeInsets.only(bottom: 120), children: [
          ScreenTitle(s.profileTitle),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: AppCard(
              onTap: () => context.push('/edit-profile/${p.id}'),
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                Avatar(url: p.avatarUrl, initials: p.initials, size: 72, ring: true),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name.isEmpty ? s.helloNoName : p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.head(20)),
                    const SizedBox(height: 3),
                    Text(session.user?.phone ?? '', style: const TextStyle(color: AppColors.textSecondary)),
                    if (belt != null) ...[
                      const SizedBox(height: 8),
                      Row(children: [
                        Container(width: 26, height: 10, decoration: BoxDecoration(color: AppColors.beltColors[belt.code] ?? AppColors.gold, borderRadius: BorderRadius.circular(3))),
                        const SizedBox(width: 8),
                        Text(belt.title(session.lang), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ]),
                    ],
                  ]),
                ),
                const Icon(Icons.edit_rounded, color: AppColors.textSecondary, size: 20),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          _group(context, [
            _Item(Icons.timer_rounded, s.roundTimer, () => context.push('/timer'), color: AppColors.primary),
            _Item(Icons.confirmation_number_rounded, s.myMemberships, () => context.push('/memberships')),
            _Item(Icons.history_rounded, s.historyTitle, () => context.push('/history')),
            _Item(Icons.emoji_events_rounded, s.achTitle, () => context.push('/achievements'), color: AppColors.gold),
          ]),
          const SizedBox(height: 14),
          _group(context, [
            _Item(Icons.family_restroom_rounded, s.childrenTitle, () => context.push('/children')),
            _Item(Icons.sports_mma, s.trainersTitle, () => context.push('/trainers')),
            _Item(Icons.flash_on_rounded, s.trialTitle, () => context.push('/trial')),
            _Item(Icons.group_add_rounded, s.referralTitle, () => context.push('/referral'), color: AppColors.gold),
          ]),
          SectionHeader(s.languageLabel),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: SegmentSwitch<String>(options: [('ru', s.langRu), ('kk', s.langKk)], value: session.lang, onChanged: session.setLang),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.notifications_active_rounded, color: AppColors.textSecondary),
                title: Text(s.pushNotifications, style: const TextStyle(fontWeight: FontWeight.w700)),
                value: session.user?.pushEnabled ?? true,
                onChanged: (v) => session.setPush(v).catchError((Object e) {
                  if (context.mounted) showError(context, e);
                }),
              ),
            ),
          ),
          if (session.config.aboutText.isNotEmpty || session.config.contactPhone.isNotEmpty) ...[
            SectionHeader(s.aboutGym),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
              child: AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (session.config.aboutText.isNotEmpty) Text(session.config.aboutText, style: const TextStyle(color: AppColors.textSecondary, height: 1.45)),
                  if (session.config.contactPhone.isNotEmpty) _contact(Icons.phone_rounded, session.config.contactPhone),
                  if (session.config.contactAddress.isNotEmpty) _contact(Icons.location_on_rounded, session.config.contactAddress),
                  if (session.config.contactInstagram.isNotEmpty) _contact(Icons.camera_alt_rounded, session.config.contactInstagram),
                ]),
              ),
            ),
          ],
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: Column(children: [
              PrimaryButton(label: s.logout, icon: Icons.logout_rounded, outlined: true, onTap: () => _logout(context, session)),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => _delete(context, session),
                child: Text(s.deleteAccount, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 6),
              Text('${s.appVersion(kAppVersion)}${kDemoMode ? ' · ${s.demoMode}' : ''}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _contact(IconData icon, String text) => Padding(padding: const EdgeInsets.only(top: 10), child: Row(children: [Icon(icon, size: 18, color: AppColors.primary), const SizedBox(width: 10), Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)))]));

  Widget _group(BuildContext context, List<_Item> items) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: [
          for (var i = 0; i < items.length; i++) ...[
            Pressable(
              onTap: items[i].onTap,
              scale: 0.985,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                child: Row(children: [
                  Container(width: 38, height: 38, decoration: BoxDecoration(shape: BoxShape.circle, color: items[i].color.withValues(alpha: 0.14)), child: Icon(items[i].icon, color: items[i].color, size: 20)),
                  const SizedBox(width: 14),
                  Expanded(child: Text(items[i].label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                ]),
              ),
            ),
            if (i != items.length - 1) const Divider(height: 1, indent: 68),
          ],
        ]),
      ),
    );
  }

  Future<void> _logout(BuildContext context, SessionController session) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.logoutQ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)), TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.logout, style: const TextStyle(color: AppColors.primary)))],
      ),
    );
    if (ok == true) await session.logout();
  }

  Future<void> _delete(BuildContext context, SessionController session) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteAccountQ),
        content: Text(s.deleteAccountBody),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)), TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.deleteAccount, style: const TextStyle(color: AppColors.danger)))],
      ),
    );
    if (ok != true) return;
    try {
      await session.deleteAccount();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }
}

class _Item {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  const _Item(this.icon, this.label, this.onTap, {this.color = AppColors.textSecondary});
}
