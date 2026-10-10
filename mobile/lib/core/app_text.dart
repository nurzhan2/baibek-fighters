import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../controllers/session_controller.dart';

/// Текст, который зал может переопределить в админке («Тексты приложения», s9 CMS).
/// [key] — ключ строки l10n, [fallback] — строка из сборки (S.of(context).…). Пустое в админке = сборка.
String tx(BuildContext context, String key, String fallback, {bool listen = true}) {
  final session = Provider.of<SessionController>(context, listen: listen);
  return session.config.text(key, session.lang) ?? fallback;
}
