import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sentry/sentry.dart';

import 'config.dart';

/// DSN из `--dart-define=SENTRY_DSN=...`; пусто — Sentry полностью выключен.
const String kSentryDsn = String.fromEnvironment('SENTRY_DSN');
const String kSentryEnv = String.fromEnvironment('SENTRY_ENV', defaultValue: 'production');

/// Запускает приложение: через Sentry, если задан DSN (и это не демо), иначе обычным путём.
/// Личные данные не отправляем (sendDefaultPii=false), трассировки выключены.
/// Используем чистый Dart-пакет `sentry` (без нативного плагина): ловит ошибки Dart и Flutter, нативные падения — нет
/// (их видно в консолях Google Play / App Store Connect).
Future<void> runWithSentry(FutureOr<void> Function() appRunner) async {
  if (kSentryDsn.isEmpty || kDemoMode) {
    await appRunner();
    return;
  }
  await Sentry.init((o) {
    o.dsn = kSentryDsn;
    o.environment = kSentryEnv;
    o.sendDefaultPii = false;
    o.tracesSampleRate = 0;
  });
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    Sentry.captureException(details.exception, stackTrace: details.stack);
    previous?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    Sentry.captureException(error, stackTrace: stack);
    return false;
  };
  await appRunner();
}
