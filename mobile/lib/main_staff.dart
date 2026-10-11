import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/sentry_init.dart';
import 'staff/staff_app.dart';

/// Точка входа приложения для сотрудников Baibek Staff (s10): `flutter run -t lib/main_staff.dart --flavor staff`.
/// Общий код (тема, виджеты, API-клиент, строки) — тот же, что у клиентского приложения.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ru');
  await initializeDateFormatting('kk');
  await SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, systemNavigationBarColor: Color(0xFF111114)));
  await runWithSentry(() => runApp(StaffApp(deps: StaffDeps.create())));
}
