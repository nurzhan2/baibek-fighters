import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/session_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final name = context.watch<SessionController>().config.gymName;
    return Scaffold(
      body: GlowBackground(
        height: 500,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark], begin: Alignment.topLeft, end: Alignment.bottomRight),
                boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.5), blurRadius: 50, spreadRadius: 2)],
              ),
              alignment: Alignment.center,
              child: Text('BF', style: AppTheme.head(40, w: FontWeight.w900)),
            ),
            const SizedBox(height: 22),
            BrandLogo(name.toUpperCase(), size: 20),
            const SizedBox(height: 36),
            const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.primary)),
          ]),
        ),
      ),
    );
  }
}
