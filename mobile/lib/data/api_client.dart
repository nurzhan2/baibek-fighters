import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../core/config.dart';
import 'net_status.dart';

/// Ошибка API: `code` стабилен, `message` — русский текст сервера.
class ApiException implements Exception {
  final int status;
  final String code;
  final String message;
  const ApiException(this.status, this.code, this.message);

  bool get isNetwork => status == 0;
  bool get isUnauthorized => status == 401;

  @override
  String toString() => 'ApiException($status, $code, $message)';
}

abstract class TokenStore {
  Future<String?> get access;
  Future<String?> get refresh;
  Future<void> save(String access, String refresh);
  Future<void> clear();
}

class MemoryTokenStore implements TokenStore {
  String? _a;
  String? _r;
  @override
  Future<String?> get access async => _a;
  @override
  Future<String?> get refresh async => _r;
  @override
  Future<void> save(String access, String refresh) async {
    _a = access;
    _r = refresh;
  }

  @override
  Future<void> clear() async {
    _a = null;
    _r = null;
  }
}

/// Токены лежат в защищённом хранилище; если оно недоступно (например, веб без https) — в памяти.
/// [prefix] разводит ключи клиента и сотрудника (Baibek Staff) — в вебе у них общее хранилище.
class SecureTokenStore implements TokenStore {
  static const _storage = FlutterSecureStorage();
  final _fallback = MemoryTokenStore();
  final String prefix;
  bool _broken = false;

  SecureTokenStore({this.prefix = ''});

  Future<T> _guard<T>(Future<T> Function() secure, Future<T> Function() fallback) async {
    if (_broken) return fallback();
    try {
      return await secure();
    } catch (_) {
      _broken = true;
      return fallback();
    }
  }

  @override
  Future<String?> get access => _guard(() => _storage.read(key: '${prefix}access'), () => _fallback.access);
  @override
  Future<String?> get refresh => _guard(() => _storage.read(key: '${prefix}refresh'), () => _fallback.refresh);

  @override
  Future<void> save(String access, String refresh) => _guard(() async {
        await _storage.write(key: '${prefix}access', value: access);
        await _storage.write(key: '${prefix}refresh', value: refresh);
      }, () => _fallback.save(access, refresh));

  @override
  Future<void> clear() => _guard(() async {
        await _storage.delete(key: '${prefix}access');
        await _storage.delete(key: '${prefix}refresh');
      }, () => _fallback.clear());
}

/// HTTP-клиент: Bearer, автообновление по refresh (один раз, «в один поток»), единый разбор ошибок.
class ApiClient {
  final TokenStore tokens;
  final http.Client _http;
  final String base;

  /// Куда ходить за новым access-токеном: клиент — `/auth/refresh`, сотрудник — `/staff/auth/refresh`.
  final String refreshPath;

  /// Вызывается, когда refresh не удался — приложение уходит на экран входа.
  void Function()? onSessionExpired;

  Future<bool>? _refreshing;

  /// Связь для баннера «нет интернета / сервер недоступен».
  late final NetStatus net;

  /// Кэш GET-ответов для офлайна; null — без кэша (Baibek Staff: сотруднику нужны только свежие данные).
  final ResponseCache? cache;

  ApiClient(this.tokens, {http.Client? client, String? baseUrl, this.refreshPath = '/auth/refresh', this.cache, NetStatus? net})
      : _http = client ?? http.Client(),
        base = baseUrl ?? kApiBase {
    // фоновую перепроверку (пинг) включает приложение: в юнит-тестах таймеров быть не должно
    this.net = net ?? NetStatus();
  }

  /// Что можно показать из кэша без сети: личные списки и каталог зала. QR, оплаты, статус подписки — только живьём.
  static const _cacheable = [
    '/me', '/home', '/sections', '/trainers', '/schedule', '/plans', '/memberships', '/payments', '/attendances', '/achievements',
    '/leaderboard', '/bookings', '/news', '/notifications', '/referral', '/progress/weight', '/ai/norm', '/ai/food', '/ai/plans', '/equipment',
  ];

  bool _isCacheable(String path) => cache != null && path != '/me/qr' && _cacheable.any((p) => path == p || (p != '/me' && path.startsWith('$p/')));

  /// `/health` лежит в корне сервера, а не под `/api/v1`.
  Future<bool> ping() async {
    try {
      final root = base.replaceAll(RegExp(r'/api/v\d+/?$'), '');
      final r = await _http.get(Uri.parse('$root/health')).timeout(const Duration(seconds: 6));
      return r.statusCode < 500;
    } catch (_) {
      return false;
    }
  }

  /// Выход/вход другим пользователем — чужие данные из кэша не показываем.
  Future<void> clearCache() async => cache?.clear();

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null) q[k] = v.toString();
    });
    return Uri.parse('$base$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  Future<Map<String, String>> _headers({bool auth = true, bool json = true}) async {
    final h = <String, String>{'Accept': 'application/json'};
    if (json) h['Content-Type'] = 'application/json';
    if (auth) {
      final t = await tokens.access;
      if (t != null) h['Authorization'] = 'Bearer $t';
    }
    return h;
  }

  Future<dynamic> request(String method, String path,
      {Map<String, dynamic>? query, Object? body, bool auth = true, bool retry = true, Duration timeout = const Duration(seconds: 20)}) async {
    final uri = _uri(path, query);
    final cacheKey = method == 'GET' && _isCacheable(path) ? uri.toString() : null;
    http.Response res;
    try {
      final req = http.Request(method, uri);
      req.headers.addAll(await _headers(auth: auth));
      if (body != null) req.body = jsonEncode(body);
      res = await http.Response.fromStream(await _http.send(req).timeout(timeout));
    } catch (_) {
      // TimeoutException, SocketException, ClientException — для пользователя одно: «нет связи»
      unawaited(net.reportNetworkError());
      final cached = await _fromCache(cacheKey);
      if (cached != null) return cached;
      throw const ApiException(0, 'network', 'Нет соединения с сервером');
    }
    if (res.statusCode == 502 || res.statusCode == 503 || res.statusCode == 504) {
      net.reportServerDown();
      final cached = await _fromCache(cacheKey);
      if (cached != null) return cached;
    } else {
      net.reportOk();
    }
    if (res.statusCode == 401 && auth && retry && await _tryRefresh()) {
      return request(method, path, query: query, body: body, auth: auth, retry: false, timeout: timeout);
    }
    final data = _decode(res);
    if (cacheKey != null && res.statusCode < 300) unawaited(cache!.write(cacheKey, utf8.decode(res.bodyBytes)));
    return data;
  }

  Future<dynamic> _fromCache(String? key) async {
    if (key == null) return null;
    final raw = await cache!.read(key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  dynamic _decode(http.Response res) {
    dynamic data;
    if (res.bodyBytes.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(res.bodyBytes));
      } catch (_) {
        data = null;
      }
    }
    if (res.statusCode >= 400) {
      final err = (data is Map ? data['error'] : null) as Map?;
      throw ApiException(res.statusCode, (err?['code'] ?? 'error').toString(), (err?['message'] ?? 'Ошибка ${res.statusCode}').toString());
    }
    return data;
  }

  Future<bool> _tryRefresh() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh() async {
    final rt = await tokens.refresh;
    if (rt == null) {
      onSessionExpired?.call();
      return false;
    }
    try {
      final res = await request('POST', refreshPath, body: {'refresh_token': rt}, auth: false, retry: false);
      final access = res is Map ? res['access_token'] : null;
      if (access is! String) return false; // странный ответ — сессию не рвём
      await tokens.save(access, (res['refresh_token'] ?? rt).toString());
      return true;
    } on ApiException catch (e) {
      // сеть пропала или сервер временно болен (5xx/429) — сессию не рвём (docs/API.md: разлогин только по 401)
      if (e.status == 401 || e.status == 403) {
        await tokens.clear();
        onSessionExpired?.call();
      }
      return false;
    }
  }

  /// GET с условным запросом: 304 → (null, etag). Нужен конфигу приложения — без авторизации и токенов.
  Future<(Map<String, dynamic>?, String?)> getIfChanged(String path, String? etag) async {
    http.Response res;
    try {
      final headers = await _headers(auth: false, json: false);
      if (etag != null && etag.isNotEmpty) headers['If-None-Match'] = etag;
      res = await _http.get(_uri(path), headers: headers).timeout(const Duration(seconds: 15));
    } catch (_) {
      unawaited(net.reportNetworkError());
      throw const ApiException(0, 'network', 'Нет соединения с сервером');
    }
    final tag = res.headers['etag'];
    if (res.statusCode == 304) return (null, tag ?? etag);
    final data = _decode(res);
    return (data is Map<String, dynamic> ? data : <String, dynamic>{}, tag);
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query, bool auth = true}) => request('GET', path, query: query, auth: auth);
  Future<dynamic> post(String path, {Object? body, Map<String, dynamic>? query, bool auth = true, Duration timeout = const Duration(seconds: 20)}) =>
      request('POST', path, body: body ?? const {}, query: query, auth: auth, timeout: timeout);
  Future<dynamic> patch(String path, {Object? body, Map<String, dynamic>? query}) => request('PATCH', path, body: body ?? const {}, query: query);
  Future<dynamic> put(String path, {Object? body}) => request('PUT', path, body: body ?? const {});
  Future<dynamic> delete(String path, {Map<String, dynamic>? query}) => request('DELETE', path, query: query);

  Future<dynamic> upload(String path, Uint8List bytes, String filename,
      {Map<String, dynamic>? query, bool retry = true, String field = 'file', Map<String, String>? fields, Duration timeout = const Duration(seconds: 60)}) async {
    http.Response res;
    try {
      final req = http.MultipartRequest('POST', _uri(path, query));
      req.headers.addAll(await _headers(json: false));
      final ext = filename.toLowerCase().split('.').last;
      final sub = const {'png': 'png', 'webp': 'webp', 'gif': 'gif'}[ext] ?? 'jpeg';
      if (fields != null) req.fields.addAll(fields);
      req.files.add(http.MultipartFile.fromBytes(field, bytes, filename: filename, contentType: MediaType('image', sub)));
      res = await http.Response.fromStream(await _http.send(req).timeout(timeout));
    } catch (_) {
      unawaited(net.reportNetworkError());
      throw const ApiException(0, 'network', 'Нет соединения с сервером');
    }
    if (res.statusCode == 401 && retry && await _tryRefresh()) {
      return upload(path, bytes, filename, query: query, retry: false, field: field, fields: fields, timeout: timeout);
    }
    return _decode(res);
  }
}
