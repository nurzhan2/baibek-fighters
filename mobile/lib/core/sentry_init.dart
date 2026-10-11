import 'dart:async';

import 'package:sentry_flutter/sentry_flutter.dart';

import 'config.dart';

/// DSN из `--dart-define=SENTRY_DSN=...`; пусто — Sentry полностью выключен.
const String kSentryDsn = String.fromEnvironment('SENTRY_DSN');
const String kSentryEnv = String.fromEnvironment('SENTRY_ENV', defaultValue: 'production');

/// Запускает приложение: через Sentry, если задан DSN (и это не демо), иначе обычным путём.
/// Личные данные не отправляем (sendDefaultPii=false), трассировки выключены.
Future<void> runWithSentry(FutureOr<void> Function() appRunner) async {
  if (kSentryDsn.isEmpty || kDemoMode) {
    await appRunner();
    return;
  }
  await SentryFlutter.init(
    (o) {
      o.dsn = kSentryDsn;
      o.environment = kSentryEnv;
      o.sendDefaultPii = false;
      o.tracesSampleRate = 0;
    },
    appRunner: appRunner,
  );
}
