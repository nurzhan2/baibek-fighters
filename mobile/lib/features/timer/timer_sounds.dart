import 'package:audioplayers/audioplayers.dart';

import '../../controllers/round_timer.dart';

/// Звуки таймера из ассетов (работают офлайн). Любая ошибка плеера игнорируется — таймер важнее звука.
class AudioTimerSounds implements TimerSounds {
  final _gong = AudioPlayer();
  final _warn = AudioPlayer();
  final _tick = AudioPlayer();

  Future<void> _play(AudioPlayer p, String asset) async {
    try {
      await p.stop();
      await p.play(AssetSource(asset));
    } catch (_) {}
  }

  @override
  Future<void> gong() => _play(_gong, 'audio/gong.wav');

  @override
  Future<void> warning() => _play(_warn, 'audio/warning.wav');

  @override
  Future<void> tick() => _play(_tick, 'audio/tick.wav');

  @override
  Future<void> dispose() async {
    try {
      await _gong.dispose();
      await _warn.dispose();
      await _tick.dispose();
    } catch (_) {}
  }
}
