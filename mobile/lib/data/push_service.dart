import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../core/config.dart';
import 'repositories.dart';

/// Пуши через Firebase Cloud Messaging.
/// Без `google-services.json` / `GoogleService-Info.plist` инициализация падает — мы это глушим, флаг [available] = false,
/// а лента уведомлений в приложении всё равно работает (инструкция: docs/PUBLISH.md).
class PushService {
  bool available = false;
  String? _token;
  StreamSubscription<String>? _refreshSub;
  StreamSubscription<RemoteMessage>? _msgSub;

  /// Вызывается при каждом сообщении, пришедшем в открытое приложение — чтобы обновить ленту.
  VoidCallback? onForegroundMessage;

  String get _platform => kIsWeb ? 'web' : (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android');

  Future<void> init(GymRepository repo) async {
    if (kDemoMode || available) return;
    _cancelSubs(); // повторный вход на том же устройстве — подписываемся заново
    try {
      await Firebase.initializeApp();
      final m = FirebaseMessaging.instance;
      await m.requestPermission();
      _token = await m.getToken();
      if (_token != null) await repo.registerDevice(_token!, _platform);
      _refreshSub = m.onTokenRefresh.listen((t) {
        _token = t;
        repo.registerDevice(t, _platform).catchError((_) {});
      });
      _msgSub = FirebaseMessaging.onMessage.listen((_) => onForegroundMessage?.call());
      available = true;
    } catch (e) {
      available = false;
      debugPrint('Push отключён (Firebase не настроен): $e');
    }
  }

  /// Отписывает устройство (вызывать, пока токены сессии ещё действуют) и сбрасывает состояние,
  /// чтобы следующий пользователь на этом телефоне зарегистрировал устройство заново.
  Future<void> onLogout(GymRepository repo) async {
    final t = _token;
    _cancelSubs();
    available = false;
    _token = null;
    if (t != null) {
      try {
        await repo.unregisterDevice(t);
      } catch (_) {}
    }
  }

  void _cancelSubs() {
    _refreshSub?.cancel();
    _msgSub?.cancel();
    _refreshSub = null;
    _msgSub = null;
  }

  void dispose() => _cancelSubs();
}
