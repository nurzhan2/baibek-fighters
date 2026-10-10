import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/forms.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';
import '../controllers.dart';
import '../models.dart';
import '../staff_app.dart';
import '../widgets.dart';

/// Профиль сотрудника: роль и права, язык, выход.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final s = S.of(context);
    final ok = await confirmAction(context, title: s.stLogoutConfirm, action: s.stLogout, icon: Iconsax.logout_copy);
    if (ok && context.mounted) await context.read<StaffSession>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final session = context.watch<StaffSession>();
    final u = session.user;
    final demo = context.read<StaffDeps>().demo;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: ListView(padding: EdgeInsets.only(bottom: tabBarInset(context)), children: [
          DisplayTitle(s.stNavMore),
          if (u != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
              child: AppCard(
                padding: const EdgeInsets.all(18),
                child: Row(children: [
                  Avatar(initials: initialsOf(u.name), size: 76, ring: true),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(u.name.toUpperCase(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.display(24)),
                      const SizedBox(height: 4),
                      Text(u.phone ?? u.login, style: AppTheme.caption),
                      const SizedBox(height: 8),
                      StatusPill(u.roleTitle.isEmpty ? u.role : u.roleTitle, color: AppColors.lime, icon: Iconsax.shield_tick_copy),
                    ]),
                  ),
                ]),
              ),
            ),
          SectionTitle(s.stRole),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: AppCard(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Iconsax.key_copy, size: 20, color: AppColors.text2),
                const SizedBox(width: 12),
                Expanded(child: Text(u?.can(Perm.money) == true ? s.stRightsAdmin : s.stRightsTrainer, style: AppTheme.title(15, color: AppColors.text2))),
              ]),
            ),
          ),
          SectionTitle(s.stLanguage),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: SegmentSwitch<String>(options: const [('ru', 'Русский'), ('kk', 'Қазақша')], value: session.lang, onChanged: session.setLang),
          ),
          if (demo) const Padding(padding: EdgeInsets.fromLTRB(AppSizes.pad, 18, AppSizes.pad, 0), child: Align(alignment: Alignment.centerLeft, child: DemoBadge())),
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: SecondaryButton(label: s.stLogout, icon: Iconsax.logout_copy, textColor: AppColors.danger, onTap: () => _logout(context)),
          ),
          const SizedBox(height: 16),
          Center(child: Text('Baibek Staff', style: AppTheme.caption.copyWith(fontSize: 12, color: AppColors.text3))),
        ]),
      ),
    );
  }
}
