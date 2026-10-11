import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/config.dart';
import '../data/repositories.dart';
import '../models/models.dart';
import 'session_controller.dart';

/// Экран QR: обновление токена каждые 30 с и опрос последней отметки раз в 3 с (docs/API.md §6).
class QrController extends ChangeNotifier {
  final SessionController session;
  final GymRepository repo;

  /// Периоды вынесены для тестов.
  final Duration pollEvery;
  final Duration refreshEvery;

  QrController(this.session, this.repo, {this.pollEvery = const Duration(seconds: 3), this.refreshEvery = const Duration(seconds: 30)});

  QrToken? token;
  Object? error;
  bool loading = false;
  int secondsLeft = 0;

  /// Последняя замеченная отметка; не null — показываем анимацию «Засчитано».
  Attendance? checkedIn;
  HomeData? afterScan;

  int? _lastAttendanceId;
  int? _lastTotal;
  bool _baselineSet = false;
  Timer? _refreshTimer;
  Timer? _pollTimer;
  Timer? _tickTimer;
  bool _disposed = false;
  bool _polling = false;

  bool get isDemo => kDemoMode || repo.isDemo;

  Future<void> start() async {
    await _baseline();
    if (_disposed) return; // ушли с экрана, пока шли запросы, — таймеры не создаём (иначе утекут)
    await refreshToken();
    if (_disposed) return;
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(refreshEvery, (_) => refreshToken());
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(pollEvery, (_) => poll());
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (token != null) {
        secondsLeft = token!.expiresAt.difference(DateTime.now()).inSeconds.clamp(0, 60);
        _notify();
      }
    });
  }

  Future<void> _baseline() async {
    try {
      final p = await repo.attendances(session.profileId, limit: 1);
      _lastAttendanceId = p.items.firstOrNull?.id;
      _lastTotal = p.total;
      _baselineSet = true;
    } catch (_) {
      // без базовой точки первая же отметка не будет замечена — не критично
    }
  }

  Future<void> refreshToken() async {
    loading = token == null;
    _notify();
    try {
      token = await repo.qr(session.profileId);
      secondsLeft = token!.expiresAt.difference(DateTime.now()).inSeconds.clamp(0, 60);
      error = null;
    } catch (e) {
      error = e;
      // просроченный QR сканер всё равно отклонит — не показываем его как живой, а даём ошибку с «Повторить» (s19)
      if (token != null && !token!.expiresAt.isAfter(DateTime.now())) {
        token = null;
        secondsLeft = 0;
      }
    }
    loading = false;
    _notify();
  }

  /// Опрос статуса последней отметки: новая отметка → кольцо −1, стрик +1.
  Future<void> poll() async {
    if (_polling || _disposed) return;
    _polling = true;
    try {
      final p = await repo.attendances(session.profileId, limit: 1);
      final latest = p.items.firstOrNull;
      // пока базовой точки нет (сеть моргнула на старте), старая отметка не должна выглядеть как новая
      final isNew = _baselineSet && latest != null && latest.id != _lastAttendanceId && p.total >= _lastTotal!;
      _lastAttendanceId = latest?.id ?? _lastAttendanceId;
      _lastTotal = p.total;
      _baselineSet = true;
      if (isNew && !_disposed) {
        checkedIn = latest;
        try {
          afterScan = await repo.home(session.profileId);
        } catch (_) {}
        _notify();
      }
    } catch (_) {
      // сеть моргнула — следующий опрос через 3 секунды
    } finally {
      _polling = false;
    }
  }

  void acknowledge() {
    checkedIn = null;
    _notify();
  }

  /// Демо: долгое нажатие на QR имитирует скан администратором.
  Future<void> simulateScan() async {
    try {
      await repo.simulateScan(session.profileId);
      await poll();
    } catch (e) {
      error = e;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _refreshTimer?.cancel();
    _pollTimer?.cancel();
    _tickTimer?.cancel();
    super.dispose();
  }
}
