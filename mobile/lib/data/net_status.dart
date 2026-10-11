import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Состояние связи, которое видит пользователь: всё хорошо, нет интернета, сервер зала не отвечает.
enum NetState { online, offline, serverDown }

/// Следит за связью по факту запросов (отдельный пакет connectivity не нужен: важен не Wi-Fi, а ответ сервера).
/// Пока связи нет — раз в [recheckEvery] пингует сервер, баннер сам исчезает, когда тот ответил.
class NetStatus extends ChangeNotifier {
  NetState _state = NetState.online;
  bool _justRestored = false;
  Timer? _recheck;
  Timer? _restoredTimer;
  bool _disposed = false;

  /// Пинг сервера (`/health`): true — сервер ответил. Без пинга фоновой перепроверки нет (юнит-тесты).
  Future<bool> Function()? ping;

  /// Есть ли интернет вообще (чтобы отличить «нет сети» от «сервер упал»); null — не умеем проверить (веб).
  final Future<bool?> Function()? internetProbe;
  final Duration recheckEvery;

  NetStatus({this.ping, this.internetProbe, this.recheckEvery = const Duration(seconds: 15)});

  NetState get state => _state;
  bool get isOnline => _state == NetState.online;

  /// Пару секунд после восстановления связи показываем «Связь восстановлена».
  bool get justRestored => _justRestored;

  void _set(NetState s) {
    if (_disposed || s == _state) return;
    final wasDown = _state != NetState.online;
    _state = s;
    _restoredTimer?.cancel();
    _justRestored = false;
    if (s == NetState.online) {
      _recheck?.cancel();
      _recheck = null;
      if (wasDown) {
        _justRestored = true;
        _restoredTimer = Timer(const Duration(seconds: 2), () {
          _justRestored = false;
          if (!_disposed) notifyListeners();
        });
      }
    } else {
      if (ping != null) _recheck ??= Timer.periodic(recheckEvery, (_) => retry());
    }
    notifyListeners();
  }

  @visibleForTesting
  void forceForDemo(NetState s) => _set(s);

  /// Любой ответ сервера (даже 4xx) — значит связь есть.
  void reportOk() => _set(NetState.online);

  /// 502/503/504 — сервер (или прокси перед ним) недоступен.
  void reportServerDown() => _set(NetState.serverDown);

  /// Запрос не дошёл: проверяем, есть ли интернет вообще.
  Future<void> reportNetworkError() async {
    if (_state == NetState.offline) return;
    bool? internet;
    try {
      internet = await internetProbe?.call();
    } catch (_) {
      internet = false;
    }
    _set(internet == true ? NetState.serverDown : NetState.offline);
  }

  bool _pinging = false;

  /// «Повторить» на баннере и фоновая перепроверка.
  Future<void> retry() async {
    if (_pinging || ping == null || _disposed) return;
    _pinging = true;
    try {
      if (await ping!()) {
        _set(NetState.online);
      } else {
        await reportNetworkError();
      }
    } finally {
      _pinging = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _recheck?.cancel();
    _restoredTimer?.cancel();
    super.dispose();
  }
}

/// Проверка «есть ли интернет»: маленький ответ 204 от Google. На вебе не работает (CORS) — возвращаем null.
Future<bool?> defaultInternetProbe() async {
  if (kIsWeb) return null;
  try {
    final r = await http.get(Uri.parse('https://clients3.google.com/generate_204')).timeout(const Duration(seconds: 4));
    return r.statusCode == 204 || r.statusCode == 200;
  } catch (_) {
    return false;
  }
}

/// Кэш ответов GET для офлайна: последний удачный ответ по адресу запроса.
abstract class ResponseCache {
  Future<String?> read(String key);
  Future<void> write(String key, String body);
  Future<void> clear();
}

class MemoryResponseCache implements ResponseCache {
  final _m = <String, String>{};
  @override
  Future<String?> read(String key) async => _m[key];
  @override
  Future<void> write(String key, String body) async => _m[key] = body;
  @override
  Future<void> clear() async => _m.clear();
}

/// На устройстве — SharedPreferences (переживает перезапуск). Большие ответы не кладём: кэш — для «посмотреть без сети».
class PrefsResponseCache implements ResponseCache {
  static const _prefix = 'apic:';
  static const maxBytes = 256 * 1024;

  @override
  Future<String?> read(String key) async {
    try {
      return (await SharedPreferences.getInstance()).getString('$_prefix$key');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String key, String body) async {
    if (body.length > maxBytes) return;
    try {
      await (await SharedPreferences.getInstance()).setString('$_prefix$key', body);
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      final p = await SharedPreferences.getInstance();
      for (final k in p.getKeys().where((k) => k.startsWith(_prefix)).toList()) {
        await p.remove(k);
      }
    } catch (_) {}
  }
}

/// Демо-сборка без сервера: связь всегда есть. Для скриншотов баннера веб-демо открывают с `?net=offline` / `?net=server`
/// — «Повторить» тогда «восстанавливает» связь.
NetStatus demoNetStatus() {
  final n = NetStatus(ping: () async => true);
  if (kIsWeb) {
    final q = Uri.base.queryParameters['net'];
    if (q == 'offline') n.forceForDemo(NetState.offline);
    if (q == 'server') n.forceForDemo(NetState.serverDown);
  }
  return n;
}
