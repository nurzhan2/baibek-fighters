import 'package:flutter/foundation.dart';

import '../data/api_client.dart';
import 'session_controller.dart';

/// Общая обвязка «загрузка / ошибка» для контроллеров.
mixin Loadable on ChangeNotifier {
  bool loading = false;
  Object? error;
  bool _disposed = false;

  bool get disposed => _disposed;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Выполняет загрузку; [silent] — без индикатора (фоновое обновление).
  Future<bool> guard(Future<void> Function() fn, {bool silent = false}) async {
    if (!silent) {
      loading = true;
      notifyListeners();
    }
    try {
      await fn();
      error = null;
      return true;
    } catch (e) {
      error = e;
      if (e is ApiException && e.isUnauthorized) {
        // сессия уже сброшена клиентом
      }
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}

/// Контроллер, данные которого зависят от выбранного профиля: при смене профиля перезагружается.
abstract class ProfileScoped extends ChangeNotifier with Loadable {
  final SessionController session;
  int? _loadedFor;

  ProfileScoped(this.session) {
    session.addListener(_onSession);
  }

  int get profileId => session.profileId;

  Future<void> reload({bool silent = false});

  void _onSession() {
    if (session.isReady && _loadedFor != null && _loadedFor != session.profileId) {
      _loadedFor = session.profileId;
      reload();
    }
    if (!session.isReady && _loadedFor != null) {
      _loadedFor = null;
      onLoggedOut();
    }
  }

  /// Подклассы вызывают после успешной первой загрузки.
  void markLoaded() => _loadedFor = session.profileId;

  void onLoggedOut() {}

  @override
  void dispose() {
    session.removeListener(_onSession);
    super.dispose();
  }
}
