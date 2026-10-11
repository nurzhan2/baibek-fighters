import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';

import '../controllers/base.dart';
import '../data/api_client.dart';
import 'models.dart';
import 'repository.dart';

final _rnd = Random.secure();

/// Идентификатор попытки: сервер по нему узнаёт повтор (ответ потерялся в плохой сети) и не списывает дважды.
String newRequestId() => List.generate(16, (_) => _rnd.nextInt(16).toRadixString(16)).join();

enum StaffStatus { unknown, loggedOut, ready }

/// Сессия сотрудника: вход/выход, язык, права.
class StaffSession extends ChangeNotifier {
  final StaffRepository repo;
  StaffSession(this.repo);

  StaffStatus status = StaffStatus.unknown;
  StaffUser? user;
  String lang = 'ru';
  Object? bootError;

  Locale get locale => Locale(lang);
  bool can(String perm) => user?.can(perm) ?? false;

  Future<void> boot() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      lang = prefs.getString('staff_lang') ?? 'ru';
    } catch (_) {}
    try {
      user = await repo.restore();
      bootError = null;
    } catch (e) {
      bootError = e; // сеть: остаёмся на экране входа с ошибкой, токены не стираем
    }
    status = user == null ? StaffStatus.loggedOut : StaffStatus.ready;
    notifyListeners();
  }

  Future<void> login(String login, String password) async {
    user = await repo.login(login, password);
    status = StaffStatus.ready;
    notifyListeners();
  }

  Future<void> logout() async {
    await repo.logout();
    sessionExpired();
  }

  /// refresh отвергнут (отключили в админке, сменили пароль) — на вход.
  void sessionExpired() {
    user = null;
    status = StaffStatus.loggedOut;
    notifyListeners();
  }

  Future<void> setLang(String value) async {
    lang = value;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString('staff_lang', value);
    } catch (_) {}
  }
}

/// Звук + вибрация результата скана. Ошибки плеера игнорируются: отметка важнее звука.
abstract class ScanFeedback {
  Future<void> success();
  Future<void> fail();
  void dispose() {}
}

class DeviceScanFeedback implements ScanFeedback {
  final _ok = AudioPlayer();
  final _bad = AudioPlayer();

  Future<void> _play(AudioPlayer p, String asset) async {
    try {
      await p.stop();
      await p.play(AssetSource(asset), volume: 1);
    } catch (_) {}
  }

  Future<void> _vibrate(List<int> pattern) async {
    try {
      if (await Vibration.hasVibrator()) await Vibration.vibrate(pattern: pattern);
    } catch (_) {}
  }

  @override
  Future<void> success() async {
    unawaited(_play(_ok, 'audio/scan_ok.wav'));
    await _vibrate(const [0, 80]);
  }

  @override
  Future<void> fail() async {
    unawaited(_play(_bad, 'audio/scan_fail.wav'));
    await _vibrate(const [0, 220, 120, 220]);
  }

  @override
  void dispose() {
    _ok.dispose();
    _bad.dispose();
  }
}

class SilentScanFeedback implements ScanFeedback {
  int ok = 0;
  int bad = 0;
  @override
  Future<void> success() async => ok++;
  @override
  Future<void> fail() async => bad++;
  @override
  void dispose() {}
}

enum ScanPhase { idle, checking, result, chooseSection, network }

/// Сканер: камера работает постоянно, а контроллер решает, что делать с каждым распознанным QR.
/// Защита от двойного скана: пока идёт проверка или показан результат — новые коды игнорируются;
/// тот же код после возврата к сканеру игнорируется ещё [sameCodeCooldown] (клиент не успел убрать телефон).
/// Плохой интернет: экран «Нет связи» с кнопкой «Повторить» — повтор идёт с тем же request_id.
class ScannerController extends ChangeNotifier {
  final StaffRepository repo;
  final ScanFeedback feedback;
  final Duration resultDuration;
  final Duration sameCodeCooldown;
  final DateTime Function() clock;

  ScannerController(this.repo, {ScanFeedback? feedback, this.resultDuration = const Duration(milliseconds: 2600), this.sameCodeCooldown = const Duration(seconds: 6), DateTime Function()? clock})
      : feedback = feedback ?? DeviceScanFeedback(),
        clock = clock ?? DateTime.now;

  ScanPhase phase = ScanPhase.idle;
  ScanResult? result;
  Object? error;
  String? _token;
  String? _requestId;
  int? _profileId; // ручная отметка через тот же экран результата
  String? _lastCode;
  DateTime? _lastAt;
  Timer? _back;
  bool _disposed = false;

  /// Сколько раз камера «видела» код, но мы его отбросили (для тестов двойного скана).
  int ignored = 0;

  bool get busy => phase != ScanPhase.idle;

  /// Камера распознала QR.
  Future<void> onCode(String raw) async {
    final code = raw.trim();
    if (code.isEmpty) return;
    if (busy) {
      ignored++;
      return;
    }
    if (code == _lastCode && _lastAt != null && clock().difference(_lastAt!) < sameCodeCooldown) {
      ignored++;
      return;
    }
    _lastCode = code;
    _lastAt = clock();
    _token = code;
    _profileId = null;
    _requestId = newRequestId();
    await _send();
  }

  /// Ручная отметка клиента (сел телефон) — тот же полноэкранный результат.
  Future<void> manual(int profileId) async {
    if (busy) return;
    _token = null;
    _profileId = profileId;
    _requestId = newRequestId();
    await _send();
  }

  /// У клиента несколько секций — сотрудник выбрал одну.
  Future<void> chooseSection(int sectionId) async {
    if (phase != ScanPhase.chooseSection) return;
    _requestId = newRequestId();
    await _send(sectionId: sectionId);
  }

  /// «Повторить» после обрыва связи — тот же request_id: если первая попытка дошла, сервер вернёт её результат.
  Future<void> retry() async {
    if (phase != ScanPhase.network) return;
    await _send(sectionId: _pendingSection);
  }

  int? _pendingSection;

  Future<void> _send({int? sectionId}) async {
    _pendingSection = sectionId;
    _back?.cancel();
    phase = ScanPhase.checking;
    _notify();
    try {
      final r = _token != null
          ? await repo.scan(_token!, sectionId: sectionId, requestId: _requestId!)
          : await repo.checkin(_profileId!, sectionId: sectionId, requestId: _requestId!);
      if (_disposed) return;
      result = r;
      error = null;
      if (r.needsSection) {
        phase = ScanPhase.chooseSection;
        _notify();
        return;
      }
      phase = ScanPhase.result;
      _notify();
      unawaited(r.ok ? feedback.success() : feedback.fail());
      _back = Timer(resultDuration, dismiss);
    } catch (e) {
      if (_disposed) return;
      error = e;
      // 5xx (деплой, перегрузка) — тоже «связи нет»: клиент мог быть не отмечен, повторяем с тем же request_id
      if (e is ApiException && !e.isNetwork && e.status < 500) {
        // сервер ответил ошибкой (права, 404) — это не сеть, повтор не поможет
        result = ScanResult(ok: false, code: e.code, message: e.message);
        phase = ScanPhase.result;
        unawaited(feedback.fail());
        _back = Timer(resultDuration, dismiss);
      } else {
        phase = ScanPhase.network;
        unawaited(feedback.fail());
      }
      _notify();
    }
  }

  /// Вернуться к сканеру (автоматически через [resultDuration] или по тапу).
  void dismiss() {
    _back?.cancel();
    if (phase == ScanPhase.idle) return;
    phase = ScanPhase.idle;
    // время «того же кода» считаем от возврата к камере, а не от скана
    _lastAt = clock();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _back?.cancel();
    feedback.dispose();
    super.dispose();
  }
}

/// Загрузчик данных экрана: загрузка / ошибка / данные.
class DataController<T> extends ChangeNotifier with Loadable {
  final Future<T> Function() load;
  DataController(this.load);

  T? data;

  Future<void> reload({bool silent = false}) => guard(() async => data = await load(), silent: silent && data != null);
}

/// Поиск клиентов с задержкой ввода: не дёргаем сервер на каждую букву.
class ClientSearchController extends ChangeNotifier with Loadable {
  final StaffRepository repo;
  final Duration debounce;
  ClientSearchController(this.repo, {this.debounce = const Duration(milliseconds: 350)});

  String query = '';
  List<StaffClient> items = [];
  Timer? _t;
  int _seq = 0;

  void search(String q) {
    query = q;
    _t?.cancel();
    if (q.trim().length < 2) {
      _seq++; // запрос, ушедший до очистки поля, не должен вернуть старые результаты в пустой поиск
      items = [];
      error = null;
      loading = false;
      notifyListeners();
      return;
    }
    // пока ждём паузу в наборе, показываем загрузку, а не «никого не нашли» (s14)
    if (!loading) {
      loading = true;
      notifyListeners();
    }
    _t = Timer(debounce, run);
  }

  Future<void> run() async {
    final seq = ++_seq;
    final q = query;
    await guard(() async {
      final res = await repo.searchClients(q);
      if (seq == _seq) items = res; // ответ на старый запрос не затирает новый
    });
    // ответ устаревшего запроса не снимает загрузку, если уже ждём новый
    if (seq != _seq && _t?.isActive == true && !disposed) {
      loading = true;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }
}
