import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../piano_engine.dart';
import '../piano_tone.dart';
import '../song/song.dart';
import 'piano88_layout.dart';
import 'practice_keyboard.dart';
import 'practice_settings.dart';

/// "谱子测试": plays the parsed song automatically (notes + durations) so the
/// user can hear and see whether an imported MIDI/MusicXML file is correct.
/// No judging, scoring, rings or emoji — just transport controls and the
/// currently sounding keys.
class SongTestPage extends StatefulWidget {
  const SongTestPage({super.key, required this.song});

  final Song song;

  @override
  State<SongTestPage> createState() => _SongTestPageState();
}

class _NoteEvent {
  const _NoteEvent({
    required this.timeMs,
    required this.noteIndex,
    required this.midi,
    required this.isOn,
    required this.velocity,
  });

  final int timeMs;
  final int noteIndex;
  final int midi;
  final bool isOn;
  final double velocity;
}

class _SongTestPageState extends State<SongTestPage> {
  final PianoEngine _audio = PianoEngine(
    lowMidi: k88LowMidi,
    highMidi: k88HighMidi,
  );
  final Stopwatch _clock = Stopwatch();
  Timer? _timer;

  PianoTone _tone = kPianoTones.first;
  bool _loading = true;
  bool _ready = false;
  bool _playing = false;
  bool _paused = false;
  bool _finished = false;
  String? _error;
  int _loaded = 0;
  int _total = k88HighMidi - k88LowMidi + 1;

  final List<_NoteEvent> _events = [];
  int _endMs = 0;
  int _baseMs = 0;
  int _currentMs = 0;
  int _nextEvent = 0;
  final Map<int, int> _activeCounts = {};
  final Set<int> _activeMidis = {};
  final Set<int> _activeNoteIds = {};
  final Set<int> _pausedNoteIds = {};

  bool _singleRow = true;
  int _singleStart = kC4WhiteIndex;
  int _upperStart = kC4WhiteIndex;
  int _lowerStart = kC3WhiteIndex;
  int _rowWhiteCount = kVisibleWhiteKeys;

  @override
  void initState() {
    super.initState();
    _prepareSong();
    unawaited(_load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock.stop();
    unawaited(_audio.dispose());
    super.dispose();
  }

  void _prepareSong() {
    final song = widget.song;
    _events.clear();
    _activeNoteIds.clear();
    _pausedNoteIds.clear();
    for (var i = 0; i < song.notes.length; i++) {
      final note = song.notes[i];
      final endMs = note.startMs + (note.durationMs < 1 ? 1 : note.durationMs);
      final velocity = (note.velocity / 127).clamp(0.25, 1.0).toDouble();
      _events.add(
        _NoteEvent(
          timeMs: note.startMs,
          noteIndex: i,
          midi: note.midi,
          isOn: true,
          velocity: velocity,
        ),
      );
      _events.add(
        _NoteEvent(
          timeMs: endMs,
          noteIndex: i,
          midi: note.midi,
          isOn: false,
          velocity: velocity,
        ),
      );
    }
    _events.sort((a, b) {
      final byTime = a.timeMs.compareTo(b.timeMs);
      if (byTime != 0) return byTime;
      // Release old notes before striking the next one at the same instant.
      if (a.isOn == b.isOn) return 0;
      return a.isOn ? 1 : -1;
    });
    _endMs = song.durationMs;
    for (final event in _events) {
      if (event.timeMs > _endMs) _endMs = event.timeMs;
    }
    if (_endMs < 1000) _endMs = 1000;

    if (song.fitsMode1) {
      _singleRow = true;
      _singleStart = song.mode1Bases.contains(60)
          ? kC4WhiteIndex
          : kC3WhiteIndex;
    } else {
      _singleRow = false;
      // Widen the two rows (up to 26 white keys each = all 88 keys) so that
      // every note of a wide-range song is visible while it is auto-played.
      final minWhite = whiteIndexForMidi(song.minMidi);
      final maxWhite = whiteIndexForMidi(song.maxMidi);
      final rangeWhites = maxWhite - minWhite + 1;
      _rowWhiteCount = ((rangeWhites + 1) ~/ 2).clamp(
        kVisibleWhiteKeys,
        k88WhiteCount ~/ 2,
      );
      _lowerStart = minWhite.clamp(0, k88WhiteCount - _rowWhiteCount);
      _upperStart = (maxWhite - _rowWhiteCount + 1).clamp(
        0,
        k88WhiteCount - _rowWhiteCount,
      );
    }
  }

  Future<void> _load() async {
    try {
      final settings = await PracticeSettingsStore().load();
      _tone = toneById(settings.toneId);
      _audio.setSustain(false);
      await _audio.loadTone(
        _tone,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _loaded = done;
            _total = total;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _ready = true;
      });
      // "自动弹对应谱子": begin as soon as the tone is ready.
      _startPlayback();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '音色加载失败：$error';
      });
    }
  }

  void _startPlayback() {
    if (!_ready) return;
    _timer?.cancel();
    _timer = null;
    unawaited(_audio.stopAll());
    _activeCounts.clear();
    _activeMidis.clear();
    _activeNoteIds.clear();
    _pausedNoteIds.clear();
    _baseMs = 0;
    _currentMs = 0;
    _nextEvent = 0;
    _finished = false;
    _paused = false;
    _clock.reset();
    _clock.start();
    _timer = Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
    setState(() => _playing = true);
  }

  void _pausePlayback() {
    if (!_playing) return;
    _baseMs = _currentMs;
    _clock.stop();
    _timer?.cancel();
    _timer = null;
    _pausedNoteIds
      ..clear()
      ..addAll(_activeNoteIds);
    _activeNoteIds.clear();
    unawaited(_audio.stopAll());
    _activeCounts.clear();
    _activeMidis.clear();
    setState(() {
      _playing = false;
      _paused = true;
    });
  }

  void _resumePlayback() {
    if (!_paused || !_ready || _finished) return;
    _restorePausedNotes();
    _clock.reset();
    _clock.start();
    _timer = Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
    setState(() {
      _playing = true;
      _paused = false;
    });
  }

  /// Re-strike exactly the notes that were still sounding when paused. Off
  /// events for them are still waiting in [_events], so counts stay balanced.
  void _restorePausedNotes() {
    _activeCounts.clear();
    _activeMidis.clear();
    _activeNoteIds.clear();
    final noteIds = _pausedNoteIds.toList()..sort();
    for (final noteIndex in noteIds) {
      if (noteIndex < 0 || noteIndex >= widget.song.notes.length) continue;
      final note = widget.song.notes[noteIndex];
      _activeNoteIds.add(noteIndex);
      _activeCounts[note.midi] = (_activeCounts[note.midi] ?? 0) + 1;
      _activeMidis.add(note.midi);
      final velocity = (note.velocity / 127).clamp(0.25, 1.0).toDouble();
      unawaited(_audio.noteOn(note.midi, velocity));
    }
    _pausedNoteIds.clear();
  }

  void _toggle() {
    if (!_ready) return;
    if (_finished) {
      _startPlayback();
    } else if (_playing) {
      _pausePlayback();
    } else if (_paused) {
      _resumePlayback();
    } else {
      _startPlayback();
    }
  }

  void _tick() {
    if (!_playing) return;
    _currentMs = _baseMs + _clock.elapsedMilliseconds;
    while (_nextEvent < _events.length &&
        _events[_nextEvent].timeMs <= _currentMs) {
      final event = _events[_nextEvent];
      _nextEvent += 1;
      if (event.isOn) {
        _activeNoteIds.add(event.noteIndex);
        _activeCounts[event.midi] = (_activeCounts[event.midi] ?? 0) + 1;
        _activeMidis.add(event.midi);
        unawaited(_audio.noteOn(event.midi, event.velocity));
      } else {
        _activeNoteIds.remove(event.noteIndex);
        final remaining = (_activeCounts[event.midi] ?? 0) - 1;
        if (remaining <= 0) {
          _activeCounts.remove(event.midi);
          _activeMidis.remove(event.midi);
          unawaited(_audio.noteOff(event.midi));
        } else {
          _activeCounts[event.midi] = remaining;
        }
      }
    }
    if (_nextEvent >= _events.length && _currentMs >= _endMs + 80) {
      _finishPlayback();
      return;
    }
    if (mounted) setState(() {});
  }

  void _finishPlayback() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
    unawaited(_audio.stopAll());
    _activeCounts.clear();
    _activeMidis.clear();
    _activeNoteIds.clear();
    _pausedNoteIds.clear();
    _playing = false;
    _paused = false;
    _finished = true;
    _currentMs = _endMs;
    if (mounted) setState(() {});
  }

  String _fmt(int ms) {
    final total = (ms / 1000).floor().clamp(0, 9999);
    final minutes = total ~/ 60;
    final seconds = total % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  List<String> _issues() {
    final song = widget.song;
    final issues = <String>[];
    if (song.outOf88.isNotEmpty) {
      issues.add(
        '超出 88 键：${song.outOf88.length} 个音无法发声（最低 ${pitchName(song.minMidi)} / 最高 ${pitchName(song.maxMidi)}）。',
      );
    } else if (song.outOfC3C6.isNotEmpty) {
      issues.add(
        '有 ${song.outOfC3C6.length} 个音低于 C3（本曲最低 ${pitchName(song.minMidi)}）：模式一/二不可用；本页自动弹奏和模式三可完整试听。',
      );
    }
    if (song.timeSignatureDenominator == 16) {
      issues.add(
        '拍号元数据是 ${song.timeSignatureNumerator}/16，常见歌曲多为 ${song.timeSignatureNumerator}/4；疑似导出工具把拍号分母写错了。自动弹奏按实际音符时长进行，不受影响。',
      );
    }
    return issues;
  }

  @override
  Widget build(BuildContext context) {
    final song = widget.song;
    final issues = _issues();
    final progress = _endMs == 0
        ? 0.0
        : (_currentMs / _endMs).clamp(0.0, 1.0).toDouble();
    final activeNames = _activeMidis.toList()..sort();
    final activeText = activeNames.map(pitchName).join(' · ');

    return Scaffold(
      backgroundColor: const Color(0xFF0B0908),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF17110C), Color(0xFF0B0908), Color(0xFF120E0A)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back, size: 20),
                      color: const Color(0xFFEADDC7),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: Color(0xFFF2E3C9),
                            ),
                          ),
                          const SizedBox(height: 1),
                          const Text(
                            '谱子测试 · 自动弹奏 · 仅试听，不判定不计分',
                            style: TextStyle(
                              fontSize: 9.5,
                              letterSpacing: 0.3,
                              color: Color(0xFF9B8970),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        color: const Color(0x1AE5B567),
                        border: Border.all(color: const Color(0x55E5B567)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.play_circle_outline,
                            size: 13,
                            color: Color(0xFFE5B567),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _tone.shortName,
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFE5B567),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: [
                    _TestInfo(
                      label: '格式',
                      value: song.format == 'midi' ? 'MIDI' : 'MusicXML',
                    ),
                    _TestInfo(label: 'BPM', value: '${song.bpm.round()}'),
                    _TestInfo(
                      label: '拍号',
                      value:
                          '${song.timeSignatureNumerator}/${song.timeSignatureDenominator}',
                      warn: song.timeSignatureDenominator == 16,
                    ),
                    _TestInfo(label: '音符', value: '${song.notes.length}'),
                    _TestInfo(label: '单元', value: '${song.totalUnits}'),
                    _TestInfo(
                      label: '音域',
                      value:
                          '${pitchName(song.minMidi)}–${pitchName(song.maxMidi)}',
                    ),
                    _TestInfo(label: '总长', value: _fmt(_endMs)),
                    _TestInfo(
                      label: '首音',
                      value: song.notes.isEmpty
                          ? '—'
                          : '${(song.notes.first.startMs / 1000).toStringAsFixed(2)}s',
                    ),
                  ],
                ),
                if (issues.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      color: const Color(0x1AFFB74D),
                      border: Border.all(color: const Color(0x55FFB74D)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final issue in issues)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 1.5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: Icon(
                                    Icons.warning_amber_rounded,
                                    size: 13,
                                    color: Color(0xFFE0A24A),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    issue,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      height: 1.45,
                                      color: Color(0xFFE6C58F),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        size: 13,
                        color: Color(0xFF8FD3AE),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          '解析正常：${song.notes.length} 个音符 / ${song.totalUnits} 个单元，未发现音域或拍号异常。',
                          style: const TextStyle(
                            fontSize: 9.5,
                            color: Color(0xFF9EC9B3),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Text(
                        _fmt(_currentMs),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFEADDC7),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 5,
                          backgroundColor: const Color(0x22FFFFFF),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFFE5B567),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _fmt(_endMs),
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: Color(0xFF9B8970),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _finished
                            ? '自动弹奏完成 · 已检查 ${song.notes.length} 个音符'
                            : _paused
                            ? '已暂停 · 点 ▶ 继续'
                            : activeText.isNotEmpty
                            ? '正在发声：$activeText'
                            : '自动弹奏中…',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: _finished
                              ? const Color(0xFF8FD3AE)
                              : activeText.isNotEmpty
                              ? const Color(0xFFE5B567)
                              : const Color(0xFF9B8970),
                        ),
                      ),
                    ),
                    Text(
                      _singleRow ? '单行 · 按音域自动定位' : '双行 · 按音域自动定位',
                      style: const TextStyle(
                        fontSize: 9,
                        color: Color(0xFF8E7C65),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: _error != null
                      ? Center(
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFFE57373),
                            ),
                          ),
                        )
                      : _loading
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 26,
                                height: 26,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Color(0xFFE5B567),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                '正在加载音色 $_loaded/$_total…',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: Color(0xFF9B8970),
                                ),
                              ),
                            ],
                          ),
                        )
                      : IgnorePointer(
                          child: _singleRow
                              ? PracticeKeyboardRow(
                                  key: ValueKey('test_single_$_singleStart'),
                                  whiteStart: _singleStart,
                                  onNoteOn: _noopNoteOn,
                                  onNoteOff: _noopNoteOff,
                                  externalActive: _activeMidis,
                                )
                              : Column(
                                  children: [
                                    Expanded(
                                      child: PracticeKeyboardRow(
                                        key: ValueKey(
                                          'test_upper_$_upperStart',
                                        ),
                                        whiteStart: _upperStart,
                                        visibleWhiteKeys: _rowWhiteCount,
                                        onNoteOn: _noopNoteOn,
                                        onNoteOff: _noopNoteOff,
                                        externalActive: _activeMidis,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Expanded(
                                      child: PracticeKeyboardRow(
                                        key: ValueKey(
                                          'test_lower_$_lowerStart',
                                        ),
                                        whiteStart: _lowerStart,
                                        visibleWhiteKeys: _rowWhiteCount,
                                        onNoteOn: _noopNoteOn,
                                        onNoteOff: _noopNoteOff,
                                        externalActive: _activeMidis,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _TestActionButton(
                      icon: Icons.replay,
                      label: '重播',
                      onTap: _ready ? _startPlayback : null,
                    ),
                    const SizedBox(width: 14),
                    _TestActionButton(
                      icon: _finished
                          ? Icons.replay
                          : _playing
                          ? Icons.pause
                          : Icons.play_arrow,
                      label: _finished
                          ? '再听一次'
                          : _playing
                          ? '暂停'
                          : '继续',
                      primary: true,
                      onTap: _ready ? _toggle : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static void _noopNoteOn(int midi, double velocity) {}

  static void _noopNoteOff(int midi) {}
}

class _TestInfo extends StatelessWidget {
  const _TestInfo({
    required this.label,
    required this.value,
    this.warn = false,
  });

  final String label;
  final String value;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: warn ? const Color(0x1AFFB74D) : const Color(0x0FFFFFFF),
        border: Border.all(
          color: warn ? const Color(0x66FFB74D) : const Color(0x1FFFFFFF),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label ',
            style: const TextStyle(fontSize: 9, color: Color(0xFF8E7C65)),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: warn ? const Color(0xFFE0A24A) : const Color(0xFFEADDC7),
            ),
          ),
        ],
      ),
    );
  }
}

class _TestActionButton extends StatelessWidget {
  const _TestActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: primary
              ? (enabled ? const Color(0xFFE5B567) : const Color(0x44E5B567))
              : const Color(0xFF1D1712),
          border: Border.all(
            color: primary ? const Color(0xFFFFDFA0) : const Color(0x22FFFFFF),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: primary
                  ? (enabled
                        ? const Color(0xFF2A1C08)
                        : const Color(0x882A1C08))
                  : const Color(0xFFCDBBA0),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: primary
                    ? (enabled
                          ? const Color(0xFF2A1C08)
                          : const Color(0x882A1C08))
                    : const Color(0xFFCDBBA0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
