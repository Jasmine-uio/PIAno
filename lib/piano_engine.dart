import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'piano_layout.dart';
import 'piano_tone.dart';

/// Owns one low-latency player per sample for the current tone.
///
/// Free play uses the C3–C6 range (37 notes); practice mode passes the full
/// 88-key range A0–C8. The bundled 88-key assets contain every note.
class PianoEngine {
  PianoEngine({this.lowMidi = kLowestMidi, this.highMidi = kHighestMidi})
    : assert(lowMidi <= highMidi);

  final int lowMidi;
  final int highMidi;
  final String _engineId = DateTime.now().microsecondsSinceEpoch.toString();
  final Map<int, AudioPlayer> _players = {};
  final Set<int> _held = {};
  String? _toneId;
  bool _sustain = true;
  bool _disposed = false;

  bool get sustain => _sustain;
  String? get toneId => _toneId;
  bool get isReady =>
      _toneId != null && _players.length == highMidi - lowMidi + 1;

  /// Loads (or switches to) a tone. Old players are disposed first.
  Future<void> loadTone(
    PianoTone tone, {
    void Function(int done, int total)? onProgress,
  }) async {
    if (_disposed) return;
    await _disposePlayers();
    final total = highMidi - lowMidi + 1;
    var done = 0;
    for (var midi = lowMidi; midi <= highMidi; midi++) {
      final player = AudioPlayer(
        playerId: 'piano_${tone.id}_${_engineId}_$midi',
      );
      await player.setPlayerMode(PlayerMode.lowLatency);
      // Keep the player and its SoundPool sound loaded after stop().
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setSourceAsset(tone.assetFor(midi));
      if (_disposed) {
        await player.dispose();
        return;
      }
      _players[midi] = player;
      done += 1;
      onProgress?.call(done, total);
    }
    _toneId = tone.id;
  }

  Future<void> _disposePlayers() async {
    _held.clear();
    final old = _players.values.toList(growable: false);
    _players.clear();
    _toneId = null;
    for (final player in old) {
      try {
        await player.stop();
        await player.dispose();
      } catch (_) {
        // Best effort while switching tones or tearing down.
      }
    }
  }

  /// Strike a note. A quick stop() before resume() lets a ringing string retrigger.
  Future<void> noteOn(int midi, double velocity) async {
    if (_disposed) return;
    final player = _players[midi];
    if (player == null) return;
    _held.add(midi);
    try {
      await player.setVolume(velocity.clamp(0.05, 1.0).toDouble());
      await player.stop();
      await player.resume();
    } catch (error, stack) {
      debugPrint('PianoEngine.noteOn($midi) failed: $error\n$stack');
    }
  }

  /// The finger lifted. The note keeps ringing while sustain is on.
  Future<void> noteOff(int midi) async {
    _held.remove(midi);
    if (_disposed || _sustain) return;
    try {
      await _players[midi]?.stop();
    } catch (error) {
      debugPrint('PianoEngine.noteOff($midi) failed: $error');
    }
  }

  /// Releasing the pedal damps every released note, but held keys keep sounding.
  void setSustain(bool value) {
    if (_sustain == value) return;
    _sustain = value;
    if (!value) {
      for (final entry in _players.entries) {
        if (!_held.contains(entry.key)) {
          unawaited(entry.value.stop());
        }
      }
    }
  }

  Future<void> stopAll() async {
    _held.clear();
    for (final player in _players.values) {
      try {
        await player.stop();
      } catch (_) {
        // Best effort while changing octave / tone / recording.
      }
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await _disposePlayers();
  }
}
