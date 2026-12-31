import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// A lightweight 4/4 metronome with a shared low-latency click player.
class Metronome {
  static const int minBpm = 40;
  static const int maxBpm = 220;
  static const int defaultBpm = 100;

  final AudioPlayer _click = AudioPlayer(playerId: 'metro_click');
  final AudioPlayer _accent = AudioPlayer(playerId: 'metro_accent');
  final ValueNotifier<int> beat = ValueNotifier<int>(-1);

  Timer? _timer;
  int _bpm = defaultBpm;
  int _nextBeat = 0;
  bool _running = false;
  bool _ready = false;
  bool _disposed = false;

  int get bpm => _bpm;
  bool get isRunning => _running;
  bool get isReady => _ready;

  Future<void> init() async {
    await _prepare(_click, 'sounds/metronome/click.wav', 0.55);
    await _prepare(_accent, 'sounds/metronome/accent.wav', 0.8);
    _ready = true;
  }

  Future<void> _prepare(AudioPlayer player, String asset, double volume) async {
    await player.setPlayerMode(PlayerMode.lowLatency);
    await player.setReleaseMode(ReleaseMode.stop);
    await player.setSourceAsset(asset);
    await player.setVolume(volume);
  }

  void start() {
    if (!_ready || _running || _disposed) return;
    _running = true;
    _nextBeat = 0;
    _tick();
  }

  void _tick() {
    if (!_running || _disposed) return;
    final accent = _nextBeat % 4 == 0;
    beat.value = _nextBeat % 4;
    _nextBeat += 1;
    unawaited(_play(accent));
    _timer = Timer(Duration(milliseconds: (60000 / _bpm).round()), _tick);
  }

  Future<void> _play(bool accent) async {
    final player = accent ? _accent : _click;
    try {
      await player.stop();
      await player.resume();
    } catch (error) {
      debugPrint('Metronome click failed: $error');
    }
  }

  void setBpm(int value) {
    final clamped = value.clamp(minBpm, maxBpm);
    if (_bpm == clamped) return;
    _bpm = clamped;
    if (_running) {
      _timer?.cancel();
      _timer = Timer(Duration(milliseconds: (60000 / _bpm).round()), _tick);
    }
  }

  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
    beat.value = -1;
    unawaited(_click.stop());
    unawaited(_accent.stop());
  }

  Future<void> dispose() async {
    _disposed = true;
    stop();
    await _click.dispose();
    await _accent.dispose();
  }
}
