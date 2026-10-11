import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

import '../../core/links.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_sizes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/sport.dart';
import '../../l10n/app_localizations.dart';

/// Полноэкранное «Обновите приложение» (минимальная версия из `app.min_version` / `min_staff_version`).
/// Назад уйти нельзя: [PopScope] блокирует системную кнопку, а роутер не пускает на другие адреса.
/// Общий для клиентского приложения и Baibek Staff — ссылку на магазин передаёт вызывающий.
class UpdateScreen extends StatelessWidget {
  final String url;
  const UpdateScreen({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSizes.pad),
            child: Column(children: [
              const Spacer(flex: 3),
              IconBadge(Iconsax.import_copy, size: 96, color: AppColors.lime, bg: AppColors.surface2),
              const SizedBox(height: 28),
              Text(s.updateTitle.toUpperCase(), textAlign: TextAlign.center, style: AppTheme.display(40)),
              const SizedBox(height: 12),
              Text(s.updateBody, textAlign: TextAlign.center, style: AppTheme.title(15, color: AppColors.text2, w: FontWeight.w400).copyWith(height: 1.45)),
              const Spacer(flex: 4),
              PrimaryButton(label: s.updateButton, icon: Iconsax.import_copy, onTap: () => openExternal(context, url)),
              const SizedBox(height: 20),
            ]),
          ),
        ),
      ),
    );
  }
}
