import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/session_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';

/// Сплэш: чистый bg #050505, эмблема и название — без свечения.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.watch<SessionController>().config;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          BrandEmblem(logoUrl: config.logoUrl, size: 110),
          const SizedBox(height: 22),
          BrandLogo(config.gymName, size: 20),
          const SizedBox(height: 36),
          const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.lime)),
        ]),
      ),
    );
  }
}
