import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../data/api_client.dart';
import 'session_controller.dart';

/// Общая обвязка «загрузка / ошибка» для контроллеров.
mixin Loadable on ChangeNotifier {
  bool loading = false;
  Object? error;
  bool _disposed = false;

  bool get disposed => _disposed;

  /// Экраны запускают загрузку из initState, т.е. прямо во время сборки дерева — тогда уведомляем после кадра.
  @override
  void notifyListeners() {
    if (_disposed) return;
    if (_inBuildPhase()) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) super.notifyListeners();
      });
    } else {
      super.notifyListeners();
    }
  }

  static bool _inBuildPhase() {
    try {
      return SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks;
    } catch (_) {
      return false; // биндинг не поднят (юнит-тесты без виджетов)
    }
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

  /// Если профиль сменили, пока шёл запрос, ответ мог прийти для прежнего профиля и перебить новый: по окончании
  /// догружаем данные текущего профиля (s19: «чужие» данные на главной/в абонементах после переключения семьи).
  @override
  Future<bool> guard(Future<void> Function() fn, {bool silent = false}) async {
    final started = session.profileId;
    final ok = await super.guard(fn, silent: silent);
    if (!disposed && session.isReady && session.profileId != started) {
      _loadedFor = session.profileId;
      reload(silent: true);
    }
    return ok;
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
