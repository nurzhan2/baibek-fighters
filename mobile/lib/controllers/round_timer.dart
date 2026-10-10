import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Настройки таймера (секунды).
class TimerConfig {
  final String name;
  final int prepare;
  final int work;
  final int rest;
  final int rounds;
  const TimerConfig({required this.name, this.prepare = 10, required this.work, required this.rest, required this.rounds});

  TimerConfig copyWith({String? name, int? prepare, int? work, int? rest, int? rounds}) => TimerConfig(
        name: name ?? this.name,
        prepare: prepare ?? this.prepare,
        work: work ?? this.work,
        rest: rest ?? this.rest,
        rounds: rounds ?? this.rounds,
      );

  /// Полная длительность тренировки в секундах.
  int get totalSeconds => prepare + work * rounds + rest * (rounds - 1);

  static const box = TimerConfig(name: 'box', work: 180, rest: 60, rounds: 3);
  static const mma = TimerConfig(name: 'mma', work: 300, rest: 60, rounds: 3);
  static const tabata = TimerConfig(name: 'tabata', prepare: 5, work: 20, rest: 10, rounds: 8);
  static const sparring = TimerConfig(name: 'sparring', work: 180, rest: 30, rounds: 6);
  static const custom = TimerConfig(name: 'custom', work: 120, rest: 45, rounds: 5);
  static const presets = [box, mma, sparring, tabata];
}

enum TimerPhase { idle, prepare, work, rest, done }

enum TimerEvent {
  /// Гонг начала раунда.
  roundStart,

  /// Гонг конца раунда.
  roundEnd,

  /// Предупреждение «осталось 10 секунд» в раунде.
  tenSeconds,

  /// Короткий бип последних 3 секунд подготовки/отдыха.
  countdown,

  /// Тренировка закончена.
  finished,
}

/// Чистая логика таймера раундов: без Flutter и системных часов — [tick] вызывается раз в секунду.
/// Благодаря этому она работает офлайн и легко тестируется.
class RoundTimerEngine {
  TimerConfig config;
  TimerPhase phase = TimerPhase.idle;
  int round = 0;
  int remaining = 0;
  bool running = false;

  RoundTimerEngine(this.config);

  int get phaseTotal => switch (phase) {
        TimerPhase.prepare => config.prepare,
        TimerPhase.work => config.work,
        TimerPhase.rest => config.rest,
        _ => 0,
      };

  /// Доля пройденной фазы 0..1 (для кольца).
  double get phaseProgress => phaseTotal == 0 ? (phase == TimerPhase.done ? 1 : 0) : 1 - remaining / phaseTotal;

  List<TimerEvent> start() {
    if (phase == TimerPhase.idle || phase == TimerPhase.done) {
      round = 1;
      running = true;
      if (config.prepare > 0) {
        phase = TimerPhase.prepare;
        remaining = config.prepare;
        return const [];
      }
      return _enterWork();
    }
    running = true;
    return const [];
  }

  void pause() => running = false;

  void reset() {
    running = false;
    phase = TimerPhase.idle;
    round = 0;
    remaining = 0;
  }

  /// Пропустить текущую фазу (кнопка «вперёд»).
  List<TimerEvent> skip() {
    if (phase == TimerPhase.idle || phase == TimerPhase.done) return const [];
    remaining = 0;
    return _advance();
  }

  /// Прошла одна секунда.
  List<TimerEvent> tick() {
    if (!running || phase == TimerPhase.idle || phase == TimerPhase.done) return const [];
    remaining--;
    if (remaining > 0) {
      if (phase == TimerPhase.work && remaining == 10 && config.work > 10) return const [TimerEvent.tenSeconds];
      if ((phase == TimerPhase.prepare || phase == TimerPhase.rest) && remaining <= 3) return const [TimerEvent.countdown];
      return const [];
    }
    return _advance();
  }

  List<TimerEvent> _advance() {
    switch (phase) {
      case TimerPhase.prepare:
        return _enterWork();
      case TimerPhase.work:
        if (round >= config.rounds) {
          phase = TimerPhase.done;
          running = false;
          remaining = 0;
          return const [TimerEvent.roundEnd, TimerEvent.finished];
        }
        if (config.rest <= 0) {
          round++;
          phase = TimerPhase.work;
          remaining = config.work;
          return const [TimerEvent.roundEnd, TimerEvent.roundStart];
        }
        phase = TimerPhase.rest;
        remaining = config.rest;
        return const [TimerEvent.roundEnd];
      case TimerPhase.rest:
        round++;
        return _enterWork();
      default:
        return const [];
    }
  }

  List<TimerEvent> _enterWork() {
    phase = TimerPhase.work;
    remaining = config.work;
    return const [TimerEvent.roundStart];
  }
}

/// Воспроизведение звуков; в тестах подменяется заглушкой.
abstract class TimerSounds {
  /// Старт раунда: один удар колокола.
  Future<void> gong();

  /// Конец раунда: серия из трёх ударов («дзынь-дзынь-дзынь»).
  Future<void> gongEnd();
  Future<void> warning();
  Future<void> tick();
  Future<void> dispose();
}

class NoSounds implements TimerSounds {
  @override
  Future<void> gong() async {}
  @override
  Future<void> gongEnd() async {}
  @override
  Future<void> warning() async {}
  @override
  Future<void> tick() async {}
  @override
  Future<void> dispose() async {}
}

/// Обёртка для UI: секундный Timer, звуки, вибрация, wakelock (экран не гаснет).
class RoundTimerController extends ChangeNotifier {
  final TimerSounds sounds;
  final bool useWakelock;
  late RoundTimerEngine engine;
  Timer? _timer;
  bool _disposed = false;

  /// Реальное время работы: при сворачивании приложения ОС притормаживает Timer, и счёт тиков отстаёт.
  /// Поэтому по таймеру досчитываем столько секунд, сколько реально прошло.
  final Stopwatch _sw = Stopwatch();
  int _applied = 0;
  bool vibration = true;
  bool soundOn = true;
  TimerConfig custom = TimerConfig.custom;

  RoundTimerController({TimerSounds? sounds, this.useWakelock = true, TimerConfig initial = TimerConfig.box})
      : sounds = sounds ?? NoSounds() {
    engine = RoundTimerEngine(initial);
  }

  TimerConfig get config => engine.config;
  bool get running => engine.running;
  TimerPhase get phase => engine.phase;

  Future<void> loadCustom() async {
    final p = await SharedPreferences.getInstance();
    custom = TimerConfig(
      name: 'custom',
      prepare: p.getInt('timer_prepare') ?? 10,
      work: p.getInt('timer_work') ?? 120,
      rest: p.getInt('timer_rest') ?? 45,
      rounds: p.getInt('timer_rounds') ?? 5,
    );
    vibration = p.getBool('timer_vibration') ?? true;
    soundOn = p.getBool('timer_sound') ?? true;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners(); // loadCustom/setFlags завершаются после await, экран уже мог закрыться
  }

  Future<void> _saveCustom() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('timer_prepare', custom.prepare);
    await p.setInt('timer_work', custom.work);
    await p.setInt('timer_rest', custom.rest);
    await p.setInt('timer_rounds', custom.rounds);
  }

  Future<void> setFlags({bool? vibrate, bool? sound}) async {
    vibration = vibrate ?? vibration;
    soundOn = sound ?? soundOn;
    final p = await SharedPreferences.getInstance();
    await p.setBool('timer_vibration', vibration);
    await p.setBool('timer_sound', soundOn);
    notifyListeners();
  }

  void select(TimerConfig c) {
    _stopTicker();
    engine = RoundTimerEngine(c);
    notifyListeners();
  }

  void updateCustom({int? prepare, int? work, int? rest, int? rounds}) {
    custom = custom.copyWith(prepare: prepare, work: work, rest: rest, rounds: rounds);
    _saveCustom();
    if (config.name == 'custom') {
      _stopTicker();
      engine = RoundTimerEngine(custom);
    }
    notifyListeners();
  }

  void toggle() {
    if (engine.running) {
      engine.pause();
      _stopTicker();
    } else {
      _handle(engine.start());
      _startTicker();
    }
    notifyListeners();
  }

  void reset() {
    _stopTicker();
    engine.reset();
    notifyListeners();
  }

  void skip() {
    _handle(engine.skip());
    if (engine.phase == TimerPhase.done) _stopTicker();
    notifyListeners();
  }

  void _startTicker() {
    _timer?.cancel();
    _sw
      ..reset()
      ..start();
    _applied = 0;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTimer());
    if (useWakelock) {
      try {
        WakelockPlus.enable();
      } catch (_) {}
    }
  }

  void _stopTicker() {
    _timer?.cancel();
    _timer = null;
    _sw.stop();
    if (useWakelock) {
      try {
        WakelockPlus.disable();
      } catch (_) {}
    }
  }

  /// Секундный таймер: если приложение «спало», досчитываем пропущенные секунды (звуки — только за последнюю).
  void _onTimer() {
    final due = (_sw.elapsedMilliseconds / 1000).round() - _applied;
    final n = due.clamp(1, 7200);
    _applied += n;
    for (var i = 0; i < n - 1 && engine.running; i++) {
      engine.tick();
    }
    onTick();
  }

  /// Одна секунда; публично для тестов.
  void onTick() {
    _handle(engine.tick());
    if (!engine.running) _stopTicker();
    notifyListeners();
  }

  void _handle(List<TimerEvent> events) {
    for (final e in events) {
      switch (e) {
        case TimerEvent.roundStart:
          _vibrate(heavy: true, gong: true);
          if (soundOn) sounds.gong();
        case TimerEvent.roundEnd:
          _vibrate(heavy: true, gong: true);
          if (soundOn) sounds.gongEnd();
        case TimerEvent.tenSeconds:
          _vibrate();
          if (soundOn) sounds.warning();
        case TimerEvent.countdown:
          if (soundOn) sounds.tick();
        case TimerEvent.finished:
          _vibrate(heavy: true);
      }
    }
  }

  /// На гонге — длинная вибрация-«удар» (три импульса); в остальных случаях короткий отклик.
  void _vibrate({bool heavy = false, bool gong = false}) {
    if (!vibration) return;
    try {
      if (gong) {
        Vibration.hasVibrator().then((has) {
          if (has == true) {
            Vibration.vibrate(pattern: const [0, 350, 120, 350, 120, 350], intensities: const [0, 255, 0, 255, 0, 255]);
          }
        }).catchError((_) {});
      }
      heavy ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTicker();
    sounds.dispose();
    super.dispose();
  }
}
