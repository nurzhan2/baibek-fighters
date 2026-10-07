/// Режим демо: приложение работает на моках без бэкенда (`--dart-define=DEMO=true`).
const bool kDemoMode = bool.fromEnvironment('DEMO');

/// Базовый хост API; для эмулятора Android — `http://10.0.2.2:8000`.
const String kApiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8000');

String get kApiBase => '${kApiUrl.replaceAll(RegExp(r'/+$'), '')}/api/v1';

/// Относительные ссылки (`/uploads/...`) дополняем хостом.
String? absoluteUrl(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('http')) return url;
  return '${kApiUrl.replaceAll(RegExp(r'/+$'), '')}$url';
}
