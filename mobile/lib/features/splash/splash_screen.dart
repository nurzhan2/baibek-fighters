import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/session_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final config = context.watch<SessionController>().config;
    final name = config.gymName;
    return Scaffold(
      body: GlowBackground(
        height: 500,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            BrandEmblem(logoUrl: config.logoUrl, size: 110),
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
