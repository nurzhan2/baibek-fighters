import 'package:audioplayers/audioplayers.dart';

import '../../controllers/round_timer.dart';

/// Звуки таймера из ассетов (работают офлайн). Любая ошибка плеера игнорируется — таймер важнее звука.
/// Файлы нормализованы до −0.5 dBFS (`tool/gen_audio.py`), плеер на полной громкости: в шумном зале гонг должен быть слышен.
class AudioTimerSounds implements TimerSounds {
  final _gong = AudioPlayer();
  final _warn = AudioPlayer();
  final _tick = AudioPlayer();

  /// Android: поток media + sonification (слышно на штатной громкости), экран не гаснет;
  /// iOS: категория playback — играет даже при выключенном «беззвучном» переключателе, не глуша чужую музыку.
  static final _ctx = AudioContext(
    android: const AudioContextAndroid(
      usageType: AndroidUsageType.media,
      contentType: AndroidContentType.sonification,
      audioFocus: AndroidAudioFocus.gainTransientMayDuck,
      stayAwake: true,
    ),
    iOS: AudioContextIOS(
      category: AVAudioSessionCategory.playback,
      options: const {AVAudioSessionOptions.mixWithOthers},
    ),
  );
  bool _ready = false;

  Future<void> _init() async {
    if (_ready) return;
    _ready = true;
    try {
      await AudioPlayer.global.setAudioContext(_ctx);
      for (final p in [_gong, _warn, _tick]) {
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setVolume(1.0);
      }
    } catch (_) {}
  }

  Future<void> _play(AudioPlayer p, String asset) async {
    try {
      await _init();
      await p.stop();
      await p.setVolume(1.0);
      await p.play(AssetSource(asset), volume: 1.0);
    } catch (_) {}
  }

  @override
  Future<void> gong() => _play(_gong, 'audio/gong.wav');

  @override
  Future<void> gongEnd() => _play(_gong, 'audio/gong_end.wav');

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
