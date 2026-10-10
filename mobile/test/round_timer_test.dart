import 'package:baibek_fighters/controllers/round_timer.dart';
import 'package:flutter_test/flutter_test.dart';

/// Прогоняет секунды и собирает события.
List<TimerEvent> run(RoundTimerEngine e, int seconds) {
  final out = <TimerEvent>[];
  for (var i = 0; i < seconds; i++) {
    out.addAll(e.tick());
  }
  return out;
}

void main() {
  const cfg = TimerConfig(name: 't', prepare: 5, work: 20, rest: 10, rounds: 3);

  test('длительность тренировки', () {
    expect(cfg.totalSeconds, 5 + 20 * 3 + 10 * 2);
    expect(TimerConfig.box.totalSeconds, 10 + 180 * 3 + 60 * 2);
  });

  test('старт: подготовка, потом раунд 1 с гонгом', () {
    final e = RoundTimerEngine(cfg);
    expect(e.phase, TimerPhase.idle);
    e.start();
    expect(e.phase, TimerPhase.prepare);
    expect(e.remaining, 5);
    final ev = run(e, 5);
    expect(e.phase, TimerPhase.work);
    expect(e.round, 1);
    expect(e.remaining, 20);
    expect(ev, contains(TimerEvent.roundStart));
  });

  test('без подготовки сразу гонг и раунд', () {
    final e = RoundTimerEngine(cfg.copyWith(prepare: 0));
    final ev = e.start();
    expect(e.phase, TimerPhase.work);
    expect(ev, [TimerEvent.roundStart]);
  });

  test('«10 секунд» срабатывает ровно один раз за раунд', () {
    final e = RoundTimerEngine(cfg.copyWith(prepare: 0));
    e.start();
    final ev = run(e, 19);
    expect(ev.where((x) => x == TimerEvent.tenSeconds).length, 1);
    expect(e.remaining, 1);
  });

  test('бипы последних 3 секунд отдыха', () {
    final e = RoundTimerEngine(cfg.copyWith(prepare: 0));
    e.start();
    run(e, 20); // конец раунда 1
    expect(e.phase, TimerPhase.rest);
    final ev = run(e, 9);
    expect(ev.where((x) => x == TimerEvent.countdown).length, 3);
  });

  test('полный цикл: 3 раунда, 2 отдыха, финал без лишнего отдыха', () {
    final e = RoundTimerEngine(cfg);
    final events = <TimerEvent>[...e.start()];
    var seconds = 0;
    while (e.phase != TimerPhase.done && seconds < 1000) {
      events.addAll(e.tick());
      seconds++;
    }
    expect(seconds, cfg.totalSeconds);
    expect(e.phase, TimerPhase.done);
    expect(e.running, isFalse);
    expect(events.where((x) => x == TimerEvent.roundStart).length, 3);
    expect(events.where((x) => x == TimerEvent.roundEnd).length, 3);
    expect(events.last, TimerEvent.finished);
  });

  test('пауза замораживает время', () {
    final e = RoundTimerEngine(cfg);
    e.start();
    run(e, 2);
    e.pause();
    final left = e.remaining;
    run(e, 10);
    expect(e.remaining, left);
    e.start();
    run(e, 1);
    expect(e.remaining, left - 1);
  });

  test('skip переходит к следующей фазе, reset возвращает в начало', () {
    final e = RoundTimerEngine(cfg);
    e.start();
    e.skip();
    expect(e.phase, TimerPhase.work);
    e.skip();
    expect(e.phase, TimerPhase.rest);
    e.reset();
    expect(e.phase, TimerPhase.idle);
    expect(e.round, 0);
    expect(e.running, isFalse);
  });

  test('отдых 0 — раунды идут подряд', () {
    final e = RoundTimerEngine(const TimerConfig(name: 'x', prepare: 0, work: 3, rest: 0, rounds: 2));
    e.start();
    run(e, 3);
    expect(e.phase, TimerPhase.work);
    expect(e.round, 2);
  });

  test('прогресс фазы', () {
    final e = RoundTimerEngine(cfg.copyWith(prepare: 0));
    e.start();
    run(e, 10);
    expect(e.phaseProgress, closeTo(0.5, 1e-9));
  });

  test('контроллер: звуки по событиям', () {
    final sounds = _FakeSounds();
    final c = RoundTimerController(sounds: sounds, useWakelock: false, initial: cfg.copyWith(prepare: 0));
    c.vibration = false;
    c.toggle(); // старт: гонг
    expect(sounds.gongs, 1);
    for (var i = 0; i < 10; i++) {
      c.onTick();
    }
    expect(sounds.warnings, 1);
    c.dispose();
  });
}

class _FakeSounds implements TimerSounds {
  int gongs = 0;
  int warnings = 0;
  int ticks = 0;
  @override
  Future<void> gong() async => gongs++;
  @override
  Future<void> gongEnd() async => gongs++;
  @override
  Future<void> warning() async => warnings++;
  @override
  Future<void> tick() async => ticks++;
  @override
  Future<void> dispose() async {}
}
