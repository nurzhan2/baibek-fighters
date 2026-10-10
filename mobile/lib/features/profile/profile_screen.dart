import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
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
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';

const kAppVersion = '1.0.0';

/// Профиль, язык, уведомления, выход и удаление аккаунта (ТЗ 4.9).
/// Открывается с аватара на главной: push-подобный экран без таб-плитки, поэтому есть «назад».
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  // Заголовки групп — локальные ru/kk строки: общие строки правят параллельно, свои не добавляем.
  static String _t(BuildContext context, String ru, String kk) =>
      Localizations.localeOf(context).languageCode == 'kk' ? kk : ru;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final home = context.watch<HomeController>().data;
    final s = S.of(context);
    final p = session.ownProfile ?? session.profile;
    final belt = home?.level;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.only(bottom: tabBarInset(context)),
        children: [
          AppHeader(
            s.profileTitle,
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/home'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: AppCard(
              onTap: () => context.push('/edit-profile/${p.id}'),
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Avatar(
                    url: p.avatarUrl,
                    initials: p.initials,
                    size: 88,
                    ring: true,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (p.name.isEmpty ? s.helloNoName : p.name)
                              .toUpperCase(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.display(26),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          session.user?.phone ?? '',
                          style: AppTheme.caption.copyWith(fontSize: 14),
                        ),
                        // имени нет — вместо выдуманного значения зовём заполнить профиль
                        if (p.name.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(s.profileFill, style: AppTheme.title(13, color: AppColors.lime)),
                          ),
                        if (belt != null) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Container(
                                width: 26,
                                height: 10,
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.beltColors[belt.code] ??
                                      AppColors.warm,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  belt.title(session.lang),
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.title(13),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Icon(Iconsax.edit_2_copy, color: AppColors.text2, size: 20),
                ],
              ),
            ),
          ),
          SectionTitle(_t(context, 'Активность', 'Белсенділік')),
          _group([
            _Item(
              Iconsax.ticket_copy,
              s.myMemberships,
              () => context.push('/memberships'),
            ),
            _Item(
              Iconsax.receipt_copy,
              s.historyTitle,
              () => context.push('/history'),
            ),
            _Item(Iconsax.cup_copy, s.achTitle, () => context.push('/achievements')),
            _Item(Iconsax.timer_1_copy, s.roundTimer, () => context.push('/timer')),
          ]),
          SectionTitle(_t(context, 'Зал и семья', 'Зал және отбасы')),
          _group([
            _Item(
              Iconsax.people_copy,
              s.childrenTitle,
              () => context.push('/children'),
            ),
            _Item(
              Iconsax.weight_1_copy,
              s.trainersTitle,
              () => context.push('/trainers'),
            ),
            _Item(Iconsax.flash_1_copy, s.trialTitle, () => context.push('/trial')),
            _Item(
              Iconsax.gift_copy,
              s.referralTitle,
              () => context.push('/referral'),
            ),
          ]),
          SectionTitle(s.languageLabel),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: SegmentSwitch<String>(
              options: [('ru', s.langRu), ('kk', s.langKk)],
              value: session.lang,
              onChanged: session.setLang,
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Material(type: MaterialType.transparency, child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const IconBadge(Iconsax.notification_copy, size: 40),
                title: Text(s.pushNotifications, style: AppTheme.title(16)),
                value: session.user?.pushEnabled ?? true,
                onChanged: (v) => session.setPush(v).catchError((Object e) {
                  if (context.mounted) showError(context, e);
                }),
              )),
            ),
          ),
          if (session.config.aboutText.isNotEmpty ||
              session.config.contactPhone.isNotEmpty) ...[
            SectionTitle(s.aboutGym),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (session.config.aboutText.isNotEmpty)
                      Text(
                        session.config.aboutText,
                        style: AppTheme.caption.copyWith(
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                    if (session.config.contactPhone.isNotEmpty)
                      _contact(Iconsax.call_copy, session.config.contactPhone),
                    if (session.config.contactAddress.isNotEmpty)
                      _contact(Iconsax.location_copy, session.config.contactAddress),
                    if (session.config.contactInstagram.isNotEmpty)
                      _contact(
                        Iconsax.instagram_copy,
                        session.config.contactInstagram,
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 26),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: Column(
              children: [
                SecondaryButton(
                  label: s.logout,
                  icon: Iconsax.logout_1_copy,
                  textColor: AppColors.danger,
                  onTap: () => _logout(context, session),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => _delete(context, session),
                  child: Text(
                    s.deleteAccount,
                    style: AppTheme.title(14, color: AppColors.danger),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${s.appVersion(kAppVersion)}${kDemoMode ? ' · ${s.demoMode}' : ''}',
                  style: AppTheme.caption.copyWith(
                    fontSize: 12,
                    color: AppColors.text3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contact(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.lime),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppTheme.title(14))),
      ],
    ),
  );

  /// Группа — отдельные строки surface2 (ListRow) с иконкой в круге surface3 и шевроном.
  Widget _group(List<_Item> items) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            ListRow(
              icon: items[i].icon,
              title: items[i].label,
              height: 68,
              trailing: const Icon(
                Iconsax.arrow_right_3_copy,
                color: AppColors.text3,
                size: 20,
              ),
              onTap: items[i].onTap,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _logout(BuildContext context, SessionController session) async {
    final s = S.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.logoutQ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              s.logout,
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        ],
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
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              s.deleteAccount,
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok != true || _deleting) return;
    _deleting = true; // повторное нажатие не должно слать второй запрос на удаление
    try {
      await session.deleteAccount();
    } catch (e) {
      if (context.mounted) showError(context, e);
    } finally {
      _deleting = false;
    }
  }
}

bool _deleting = false;

class _Item {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Item(this.icon, this.label, this.onTap);
}
