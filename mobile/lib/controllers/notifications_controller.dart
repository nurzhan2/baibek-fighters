import 'package:flutter/foundation.dart';

import '../data/repositories.dart';
import '../models/models.dart';
import 'base.dart';
import 'session_controller.dart';

/// Лента уведомлений. Не привязана к профилю — уведомления приходят пользователю.
class NotificationsController extends ChangeNotifier with Loadable {
  final SessionController session;
  final GymRepository repo;
  NotificationsController(this.session, this.repo) {
    session.addListener(_onSession);
  }

  // после выхода лента прошлого пользователя не должна мелькать у следующего
  void _onSession() {
    if (session.status == SessionStatus.loggedOut && (items.isNotEmpty || unread != 0)) {
      items = [];
      unread = 0;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    super.dispose();
  }

  List<AppNotification> items = [];
  int unread = 0;

  Future<void> load({bool silent = false}) async {
    await guard(() async {
      final r = await repo.notifications();
      items = r.items;
      unread = r.unread;
    }, silent: silent && items.isNotEmpty);
  }

  /// Пуш пришёл в открытое приложение — тихо обновляем ленту и бейдж.
  void onPush() {
    if (session.isReady) load(silent: true);
  }

  Future<void> markRead(AppNotification n) async {
    if (n.read) return;
    items = [for (final e in items) e.id == n.id ? e.asRead() : e];
    unread = (unread - 1).clamp(0, 9999);
    notifyListeners();
    try {
      await repo.markRead(n.id);
    } catch (_) {
      // не критично: при следующей загрузке подтянется с сервера
    }
  }

  Future<void> readAll() async {
    items = [for (final e in items) e.asRead()];
    unread = 0;
    notifyListeners();
    try {
      await repo.readAll();
    } catch (_) {}
  }
}
