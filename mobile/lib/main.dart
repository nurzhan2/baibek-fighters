import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/sentry_init.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ru');
  await initializeDateFormatting('kk');
  // только портрет: в ландшафте онбординг, QR и новости не помещаются, а таймеру/QR поворот не нужен
  await SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Color(0xFF111114)));
  // Sentry включается только при --dart-define=SENTRY_DSN=...; иначе обычный запуск
  await runWithSentry(() => runApp(BaibekApp(deps: AppDeps.create())));
}
