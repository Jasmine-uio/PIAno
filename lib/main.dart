import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'metronome.dart';
import 'piano_engine.dart';
import 'practice/key_nav_bar.dart';
import 'practice/piano88_layout.dart';
import 'practice/practice_keyboard.dart';
import 'practice/song_library_page.dart';
import 'piano_layout.dart';
import 'piano_tone.dart';
import 'recording.dart';
import 'recording_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(_overlayStyle);
  runApp(const PianoApp());
}

const _overlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Color(0xFF0B0908),
  systemNavigationBarIconBrightness: Brightness.light,
);

class PianoApp extends StatelessWidget {
  const PianoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PIAno',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD9A24A),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0B0908),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0908),
      body: Stack(
        children: [
          const Positioned.fill(child: _Backdrop()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          color: const Color(0x14FFFFFF),
                          border: Border.all(color: const Color(0x33F2CC8B)),
                        ),
                        child: const Icon(
                          Icons.piano,
                          color: Color(0xFFE5B567),
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PIAno',
                              style: TextStyle(
                                fontSize: 30,
                                height: 1.05,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2.4,
                                color: Color(0xFFF6E8CD),
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              '电子琴 · 4 套音色 · 跟练判定 · 88 键 · 录音回放',
                              style: TextStyle(
                                fontSize: 10,
                                letterSpacing: 0.6,
                                color: Color(0xFF9B8970),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  _HomeCard(
                    icon: Icons.school,
                    title: '跟练模式',
                    subtitle: '导入 MIDI / MusicXML · 三套键盘模式 · 圆环判定与总分',
                    tag: '练习 · 模式一 / 二 / 三',
                    primary: true,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SongLibraryPage(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _HomeCard(
                    icon: Icons.piano,
                    title: '自由演奏',
                    subtitle: '模式一/二/三键盘 · 4 套音色 · 录音回放 · 节拍器',
                    tag: '演奏 · 单行 / 固定双行 / 自由双滚动',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PianoPage(),
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    '练习模式只给总分，不设 S/A/B 评级',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 9.5,
                      letterSpacing: 0.5,
                      color: Color(0xFF8E7C65),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeCard extends StatelessWidget {
  const _HomeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String tag;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 16, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: primary ? const Color(0x1FE5B567) : const Color(0x0FFFFFFF),
          border: Border.all(
            color: primary ? const Color(0x66E5B567) : const Color(0x24F2CC8B),
          ),
          boxShadow: primary
              ? const [BoxShadow(color: Color(0x22000000), blurRadius: 20)]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    color: primary
                        ? const Color(0xFFE5B567)
                        : const Color(0x14FFFFFF),
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: primary
                        ? const Color(0xFF2A1C08)
                        : const Color(0xFFE5B567),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: Color(0xFFF2E3C9),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tag,
                        style: const TextStyle(
                          fontSize: 9,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFBFA77F),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward,
                  size: 18,
                  color: primary
                      ? const Color(0xFFE5B567)
                      : const Color(0xFF8E7C65),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.5,
                letterSpacing: 0.2,
                color: Color(0xFFCDBBA0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PianoPage extends StatefulWidget {
  const PianoPage({super.key});

  @override
  State<PianoPage> createState() => _PianoPageState();
}

class _PianoPageState extends State<PianoPage> {
  // Free play owns the full 88-key range so modes 2/3 can sound every key.
  PianoEngine _engine = PianoEngine(lowMidi: k88LowMidi, highMidi: k88HighMidi);
  final RecordingStore _store = RecordingStore();
  final Metronome _metronome = Metronome();

  PianoTone _tone = kPianoTones.first;
  bool _loading = true;
  String _loadingLabel = '正在加载钢琴采样';
  String? _error;
  int _loaded = 0;
  int _total = k88HighMidi - k88LowMidi + 1;
  int _baseMidi = 60; // mode 1: C4-C6 by default
  bool _sustain = true;
  int _keyboardEpoch = 0;

  // Free-play keyboard mode: 1 = single row, 2 = fixed double, 3 = free double scroll.
  int _mode = 1;
  int _upperStart = kC4WhiteIndex;
  int _lowerStart = kC3WhiteIndex;

  // Performance recording (note/sustain events, not microphone audio).
  bool _recording = false;
  bool _playing = false;
  Recording? _recordingData;
  final List<RecordedEvent> _events = [];
  final Stopwatch _recordWatch = Stopwatch();
  final Stopwatch _playWatch = Stopwatch();
  final Set<int> _activeNotes = {};
  final Set<int> _playbackActive = {};
  final List<Timer> _playbackTimers = [];
  Timer? _clockTimer;
  int _elapsedMs = 0;
  bool _recordInitialSustain = true;

  // Metronome.
  int _bpm = Metronome.defaultBpm;
  bool _metronomeOn = false;
  bool _metronomeReady = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    unawaited(_restoreRecording());
    unawaited(_setupMetronome());
  }

  Future<void> _load() async {
    final engine = _engine;
    try {
      await engine.loadTone(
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
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '采样加载失败：$error';
      });
    }
  }

  Future<void> _setupMetronome() async {
    try {
      await _metronome.init();
      _metronome.setBpm(_bpm);
      if (!mounted) return;
      setState(() => _metronomeReady = true);
    } catch (error) {
      debugPrint('Metronome init failed: $error');
    }
  }

  Future<void> _restoreRecording() async {
    final recording = await _store.load();
    if (!mounted || recording == null || recording.isEmpty) return;
    setState(() {
      _recordingData = recording;
      _elapsedMs = recording.durationMs;
    });
  }

  void _retry() {
    final old = _engine;
    _engine = PianoEngine(lowMidi: k88LowMidi, highMidi: k88HighMidi);
    unawaited(old.dispose());
    setState(() {
      _loading = true;
      _loadingLabel = '正在加载钢琴采样';
      _error = null;
      _loaded = 0;
      _keyboardEpoch += 1;
    });
    unawaited(_load());
  }

  Future<void> _selectTone(PianoTone tone) async {
    if (tone.id == _tone.id || _recording || _loading) return;
    if (_playing) _stopPlayback();
    setState(() {
      _tone = tone;
      _loading = true;
      _loadingLabel = '正在切换到 ${tone.shortName}';
      _loaded = 0;
      _error = null;
      _keyboardEpoch += 1;
    });
    try {
      await _engine.loadTone(
        tone,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _loaded = done;
            _total = total;
          });
        },
      );
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '切换音色失败：$error';
      });
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    for (final timer in _playbackTimers) {
      timer.cancel();
    }
    _playbackTimers.clear();
    _recordWatch.stop();
    _playWatch.stop();
    _metronome.stop();
    unawaited(_metronome.dispose());
    unawaited(_engine.dispose());
    super.dispose();
  }

  void _toggleSustain() {
    if (_playing) return;
    final next = !_sustain;
    _engine.setSustain(next);
    if (_recording) {
      _events.add(
        RecordedEvent(
          timeMs: _recordWatch.elapsedMilliseconds,
          kind: next ? PianoEventKind.sustainOn : PianoEventKind.sustainOff,
        ),
      );
    }
    setState(() => _sustain = next);
  }

  void _applySustain(bool value) {
    _engine.setSustain(value);
    if (!mounted) return;
    setState(() => _sustain = value);
  }

  void _selectMode(int mode) {
    if (_recording || _playing || mode == _mode) return;
    if (mode < 1 || mode > 3) return;
    unawaited(_engine.stopAll());
    _keyboardEpoch += 1;
    setState(() => _mode = mode);
  }

  void _setUpperStart(int value) {
    final next = value.clamp(0, kMaxWhiteStart);
    if (next == _upperStart) return;
    setState(() => _upperStart = next);
  }

  void _setLowerStart(int value) {
    final next = value.clamp(0, kMaxWhiteStart);
    if (next == _lowerStart) return;
    setState(() => _lowerStart = next);
  }

  Future<void> _shiftOctave(int delta) async {
    if (_recording || _playing) return;
    final next = (_baseMidi + delta * 12).clamp(kMinBaseMidi, kMaxBaseMidi);
    if (next == _baseMidi) return;
    await _engine.stopAll();
    if (!mounted) return;
    setState(() {
      _baseMidi = next;
      _keyboardEpoch += 1;
    });
  }

  void _noteOn(int midi, double velocity) {
    _activeNotes.add(midi);
    if (_recording) {
      _events.add(
        RecordedEvent(
          timeMs: _recordWatch.elapsedMilliseconds,
          kind: PianoEventKind.noteOn,
          midi: midi,
          velocity: velocity,
        ),
      );
    }
    unawaited(_engine.noteOn(midi, velocity));
  }

  void _noteOff(int midi) {
    _activeNotes.remove(midi);
    if (_recording) {
      _events.add(
        RecordedEvent(
          timeMs: _recordWatch.elapsedMilliseconds,
          kind: PianoEventKind.noteOff,
          midi: midi,
        ),
      );
    }
    unawaited(_engine.noteOff(midi));
  }

  Future<void> _toggleRecord() async {
    if (_loading || _playing) return;
    if (_recording) {
      await _stopRecording();
      return;
    }
    await _engine.stopAll();
    if (!mounted) return;
    _activeNotes.clear();
    _playbackActive.clear();
    _events.clear();
    _recordInitialSustain = _sustain;
    _recordWatch
      ..reset()
      ..start();
    _startClock();
    setState(() {
      _recording = true;
      _elapsedMs = 0;
      _keyboardEpoch += 1;
    });
  }

  Future<void> _stopRecording() async {
    if (!_recording) return;
    final now = _recordWatch.elapsedMilliseconds;
    for (final midi in _activeNotes.toList(growable: false)) {
      _events.add(
        RecordedEvent(timeMs: now, kind: PianoEventKind.noteOff, midi: midi),
      );
    }
    _recordWatch.stop();
    _stopClock();
    await _engine.stopAll();
    _activeNotes.clear();
    if (!mounted) return;

    final hasNotes = _events.any(
      (event) => event.kind == PianoEventKind.noteOn,
    );
    if (!hasNotes) {
      _events.clear();
      setState(() {
        _recording = false;
        _keyboardEpoch += 1;
        _elapsedMs = _recordingData?.durationMs ?? 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('没有录到音符，保留上一次录音'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final recording = Recording(
      events: List<RecordedEvent>.unmodifiable(_events),
      durationMs: now,
      initialSustain: _recordInitialSustain,
    );
    _events.clear();
    setState(() {
      _recording = false;
      _recordingData = recording;
      _elapsedMs = now;
      _keyboardEpoch += 1;
    });
    unawaited(_store.save(recording));
  }

  Future<void> _togglePlayback() async {
    if (_loading || _recording) return;
    if (_playing) {
      _stopPlayback();
      return;
    }
    final recording = _recordingData;
    if (recording == null || recording.isEmpty) return;
    await _engine.stopAll();
    if (!mounted || _recording) return;

    _applySustain(recording.initialSustain);
    _playbackActive.clear();
    _activeNotes.clear();
    _playWatch
      ..reset()
      ..start();
    _startClock();
    setState(() {
      _playing = true;
      _elapsedMs = 0;
      _keyboardEpoch += 1;
    });
    _schedulePlayback(recording);
  }

  void _schedulePlayback(Recording recording) {
    for (final timer in _playbackTimers) {
      timer.cancel();
    }
    _playbackTimers.clear();
    for (final event in recording.events) {
      _playbackTimers.add(
        Timer(
          Duration(milliseconds: event.timeMs),
          () => _applyPlaybackEvent(event),
        ),
      );
    }
    _playbackTimers.add(
      Timer(Duration(milliseconds: recording.durationMs + 80), _finishPlayback),
    );
  }

  void _applyPlaybackEvent(RecordedEvent event) {
    if (!mounted || !_playing) return;
    switch (event.kind) {
      case PianoEventKind.noteOn:
        final midi = event.midi;
        if (midi == null) return;
        _playbackActive.add(midi);
        unawaited(_engine.noteOn(midi, event.velocity));
        setState(() {});
      case PianoEventKind.noteOff:
        final midi = event.midi;
        if (midi == null) return;
        _playbackActive.remove(midi);
        unawaited(_engine.noteOff(midi));
        setState(() {});
      case PianoEventKind.sustainOn:
        _applySustain(true);
      case PianoEventKind.sustainOff:
        _applySustain(false);
    }
  }

  void _finishPlayback() {
    if (!_playing) return;
    _stopPlayback();
  }

  void _stopPlayback() {
    for (final timer in _playbackTimers) {
      timer.cancel();
    }
    _playbackTimers.clear();
    _stopClock();
    _playWatch.stop();
    _playbackActive.clear();
    unawaited(_engine.stopAll());
    if (!mounted) return;
    setState(() {
      _playing = false;
      _elapsedMs = _recordingData?.durationMs ?? 0;
    });
  }

  void _startClock() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      if (_recording) {
        setState(() => _elapsedMs = _recordWatch.elapsedMilliseconds);
      } else if (_playing) {
        setState(() => _elapsedMs = _playWatch.elapsedMilliseconds);
      }
    });
  }

  void _stopClock() {
    _clockTimer?.cancel();
    _clockTimer = null;
  }

  void _toggleMetronome() {
    if (!_metronomeReady) return;
    if (_metronome.isRunning) {
      _metronome.stop();
      setState(() => _metronomeOn = false);
    } else {
      _metronome.start();
      setState(() => _metronomeOn = true);
    }
  }

  void _changeBpm(int delta) {
    final next = (_bpm + delta).clamp(Metronome.minBpm, Metronome.maxBpm);
    if (next == _bpm) return;
    _metronome.setBpm(next);
    setState(() => _bpm = next);
  }

  String _formatTime(int milliseconds) {
    final totalSeconds = (milliseconds / 1000).floor();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _overlayStyle,
      child: Scaffold(
        backgroundColor: const Color(0xFF0B0908),
        body: Stack(
          children: [
            const Positioned.fill(child: _Backdrop()),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_mode == 1) _buildHeader(),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        child: _loading || _error != null
                            ? _buildStatus()
                            : _buildPlayArea(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: const Color(0x14FFFFFF),
            border: Border.all(color: const Color(0x33F2CC8B)),
          ),
          child: const Icon(Icons.piano, color: Color(0xFFE5B567), size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'PIAno',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 27,
                    height: 1.05,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                    color: const Color(0xFFF6E8CD),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${_tone.subtitle.split(' · ').first} · ${_mode == 3
                    ? 'A0–C8'
                    : _mode == 2
                    ? 'C3–C6'
                    : (_baseMidi == 48 ? 'C3–C5' : 'C4–C6')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.6,
                  color: const Color(0xFF9B8970).withValues(alpha: 0.95),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: const Color(0x0FFFFFFF),
            border: Border.all(color: const Color(0x33F2CC8B)),
          ),
          child: Text(
            '${kPianoTones.length} 音色',
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: Color(0xFFD9BE92),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatus() {
    if (_error != null) {
      return Center(
        key: const ValueKey('error'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 34, color: Color(0xFFE0A24A)),
            const SizedBox(height: 14),
            const Text(
              '加载失败',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFFF0E1C8),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.5,
                  color: Color(0xFFA99478),
                ),
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: _retry,
              icon: const Icon(Icons.refresh, size: 17),
              label: const Text('重新加载'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFE5B567),
                side: const BorderSide(color: Color(0x66E5B567)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Center(
      key: const ValueKey('loading'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: Color(0xFFE5B567),
              backgroundColor: Color(0x22FFFFFF),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            _loadingLabel,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: Color(0xFFEADDC7),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '$_loaded / $_total',
            style: const TextStyle(
              fontSize: 11,
              letterSpacing: 1.2,
              color: Color(0xFF9B8970),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayArea() {
    return LayoutBuilder(
      key: const ValueKey('play'),
      builder: (context, constraints) {
        if (_mode == 1) {
          const chrome = 36.0 + 8 + 44 + 8 + 28 + 8 + 44 + 8 + 10 + 14;
          final available = constraints.maxHeight - chrome;
          final keyboardHeight = math.min(
            constraints.maxWidth * 0.80,
            available.clamp(160.0, 300.0),
          );
          final showShowcase = available - keyboardHeight > 150;
          return Column(
            children: [
              _buildToneBar(),
              const SizedBox(height: 8),
              if (showShowcase)
                Expanded(
                  child: Center(child: _ToneShowcase(tone: _tone)),
                )
              else
                const SizedBox.shrink(),
              _buildTransport(),
              const SizedBox(height: 8),
              _buildModeRow(),
              const SizedBox(height: 8),
              _buildControls(),
              const SizedBox(height: 8),
              SizedBox(
                height: keyboardHeight,
                child: PracticeKeyboardRow(
                  key: ValueKey('free_m1_$_keyboardEpoch'),
                  whiteStart: _baseMidi == 48 ? kC3WhiteIndex : kC4WhiteIndex,
                  onNoteOn: _noteOn,
                  onNoteOff: _noteOff,
                  externalActive: _playbackActive,
                ),
              ),
              const SizedBox(height: 10),
              _buildHint(),
            ],
          );
        }
        // Modes 2/3: one compact horizontal toolbar, then let the two rows
        // own almost the entire remaining screen height.
        return Column(
          children: [
            _buildCompactBar(),
            const SizedBox(height: 6),
            Expanded(
              child: _mode == 2 ? _buildDoubleFixed() : _buildDoubleScroll(),
            ),
          ],
        );
      },
    );
  }

  Widget _buildModeChips() {
    final canSwitch = !_recording && !_playing;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _FreeModeChip(
          label: '模式一',
          selected: _mode == 1,
          enabled: canSwitch,
          onTap: () => _selectMode(1),
        ),
        const SizedBox(width: 5),
        _FreeModeChip(
          label: '模式二',
          selected: _mode == 2,
          enabled: canSwitch,
          onTap: () => _selectMode(2),
        ),
        const SizedBox(width: 5),
        _FreeModeChip(
          label: '模式三',
          selected: _mode == 3,
          enabled: canSwitch,
          onTap: () => _selectMode(3),
        ),
      ],
    );
  }

  Widget _buildModeRow() {
    return Row(
      children: [
        _buildModeChips(),
        const Spacer(),
        const Text(
          '单行 · 八度切换',
          maxLines: 1,
          style: TextStyle(
            fontSize: 9,
            letterSpacing: 0.3,
            color: Color(0xFF8E7C65),
          ),
        ),
      ],
    );
  }

  /// A single compact tone button for modes 2/3, so the toolbar can stay on
  /// one horizontal line instead of stacking tone/transport/mode rows.
  Widget _buildToneMenu() {
    final enabled = !_recording && !_loading;
    return PopupMenuButton<PianoTone>(
      enabled: enabled,
      tooltip: '音色',
      padding: EdgeInsets.zero,
      position: PopupMenuPosition.under,
      color: const Color(0xFF1D1712),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0x33F2CC8B)),
      ),
      initialValue: _tone,
      onSelected: (tone) => unawaited(_selectTone(tone)),
      itemBuilder: (context) => [
        for (final tone in kPianoTones)
          PopupMenuItem<PianoTone>(
            value: tone,
            height: 38,
            child: Row(
              children: [
                Icon(
                  Icons.music_note,
                  size: 14,
                  color: tone.id == _tone.id
                      ? const Color(0xFFE5B567)
                      : const Color(0xFF9B8970),
                ),
                const SizedBox(width: 8),
                Text(
                  tone.name,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: tone.id == _tone.id
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: tone.id == _tone.id
                        ? const Color(0xFFF2E3C9)
                        : const Color(0xFFCDBBA0),
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: const Color(0xFF1D1712),
          border: Border.all(color: const Color(0x22FFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.piano, size: 15, color: Color(0xFFE5B567)),
            const SizedBox(width: 6),
            Text(
              _tone.shortName,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFFEADDC7),
              ),
            ),
            const Icon(
              Icons.arrow_drop_down,
              size: 18,
              color: Color(0xFFCDBBA0),
            ),
          ],
        ),
      ),
    );
  }

  /// Modes 2/3 toolbar: everything horizontal. At >=760dp it is a single row;
  /// on a narrow portrait screen it wraps to two compact rows.
  Widget _buildCompactBar() {
    final canSustain = !_playing;
    final toneMenu = _buildToneMenu();
    final transport = _buildTransport();
    final modes = _buildModeChips();
    final sustain = _SustainButton(
      active: _sustain,
      onTap: canSustain ? _toggleSustain : null,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 760) {
          return SizedBox(
            height: 44,
            child: Row(
              children: [
                toneMenu,
                const SizedBox(width: 6),
                Expanded(child: transport),
                const SizedBox(width: 6),
                Align(alignment: Alignment.center, child: modes),
                const SizedBox(width: 6),
                sustain,
              ],
            ),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  toneMenu,
                  const SizedBox(width: 6),
                  Expanded(child: transport),
                  const SizedBox(width: 6),
                  sustain,
                ],
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 28,
              child: Row(
                children: [
                  modes,
                  const Spacer(),
                  Text(
                    _mode == 2 ? '固定双行 · C3–C6' : '自由双滚动 · 88 键',
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 9,
                      letterSpacing: 0.3,
                      color: Color(0xFF8E7C65),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDoubleFixed() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rowH = ((constraints.maxHeight - 6) / 2).clamp(120.0, 280.0);
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: rowH,
              child: PracticeKeyboardRow(
                key: ValueKey('free_m2u_$_keyboardEpoch'),
                whiteStart: kC4WhiteIndex,
                onNoteOn: _noteOn,
                onNoteOff: _noteOff,
                externalActive: _playbackActive,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: rowH,
              child: PracticeKeyboardRow(
                key: ValueKey('free_m2l_$_keyboardEpoch'),
                whiteStart: kC3WhiteIndex,
                onNoteOn: _noteOn,
                onNoteOff: _noteOff,
                externalActive: _playbackActive,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _navOverlay(Widget child) => Container(
    decoration: const BoxDecoration(color: Color(0xE60B0908)),
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: child,
  );

  Widget _buildDoubleScroll() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rowH = ((constraints.maxHeight - 6) / 2).clamp(120.0, 280.0);
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: rowH,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: PracticeKeyboardRow(
                      key: ValueKey('free_m3u_${_upperStart}_$_keyboardEpoch'),
                      whiteStart: _upperStart,
                      onNoteOn: _noteOn,
                      onNoteOff: _noteOff,
                      externalActive: _playbackActive,
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _navOverlay(
                      KeyNavBar(
                        whiteStart: _upperStart,
                        onChanged: _setUpperStart,
                        onReset: () => _setUpperStart(kC4WhiteIndex),
                        label: '上排',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: rowH,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: PracticeKeyboardRow(
                      key: ValueKey('free_m3l_${_lowerStart}_$_keyboardEpoch'),
                      whiteStart: _lowerStart,
                      onNoteOn: _noteOn,
                      onNoteOff: _noteOff,
                      externalActive: _playbackActive,
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _navOverlay(
                      KeyNavBar(
                        whiteStart: _lowerStart,
                        onChanged: _setLowerStart,
                        onReset: () => _setLowerStart(kC3WhiteIndex),
                        label: '下排',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildToneBar() {
    return SizedBox(
      height: 34,
      child: Row(
        children: [
          const Text(
            '音色',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: Color(0xFF9B8970),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  for (final tone in kPianoTones) ...[
                    _ToneChip(
                      tone: tone,
                      selected: tone.id == _tone.id,
                      onTap: _recording
                          ? null
                          : () => unawaited(_selectTone(tone)),
                    ),
                    if (tone != kPianoTones.last) const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransport() {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xFF1D1712),
        border: Border.all(color: const Color(0x22FFFFFF)),
      ),
      child: Row(
        children: [
          _TransportButton(
            icon: _recording ? Icons.stop : Icons.fiber_manual_record,
            label: _recording ? '停止' : '录音',
            color: const Color(0xFFE57373),
            active: _recording,
            onTap: _playing ? null : () => unawaited(_toggleRecord()),
          ),
          const SizedBox(width: 2),
          _TransportButton(
            icon: _playing ? Icons.stop : Icons.play_arrow,
            label: _playing ? '停止' : '回放',
            color: const Color(0xFFE5B567),
            active: _playing,
            onTap: (_recording || _recordingData == null)
                ? null
                : () => unawaited(_togglePlayback()),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 36,
            child: Text(
              _formatTime(_elapsedMs),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: (_recording || _playing)
                    ? const Color(0xFFEADDC7)
                    : const Color(0xFF9B8970),
              ),
            ),
          ),
          const Spacer(),
          _MetronomeControl(
            ready: _metronomeReady,
            running: _metronomeOn,
            bpm: _bpm,
            beat: _metronome.beat,
            onToggle: _toggleMetronome,
            onSlower: _bpm > Metronome.minBpm ? () => _changeBpm(-5) : null,
            onFaster: _bpm < Metronome.maxBpm ? () => _changeBpm(5) : null,
          ),
        ],
      ),
    );
  }

  Widget _buildControls() {
    final canSustain = !_playing;
    if (_mode != 1) {
      return Row(
        children: [
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: const Color(0xFF1D1712),
              border: Border.all(color: const Color(0x22FFFFFF)),
            ),
            child: Text(
              _mode == 2 ? '上排 C4–C6 · 下排 C3–C5' : '两行独立滚动 · 88 键',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: Color(0xFFCDBBA0),
              ),
            ),
          ),
          const Spacer(),
          _SustainButton(
            active: _sustain,
            onTap: canSustain ? _toggleSustain : null,
          ),
        ],
      );
    }

    final canShift = !_recording && !_playing;
    final canDown = canShift && _baseMidi > kMinBaseMidi;
    final canUp = canShift && _baseMidi < kMaxBaseMidi;
    final lowOctave = _baseMidi ~/ 12 - 1;
    final highOctave = (_baseMidi + kKeyboardSpan) ~/ 12 - 1;

    return Row(
      children: [
        Container(
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: const Color(0xFF1D1712),
            border: Border.all(color: const Color(0x22FFFFFF)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StepButton(
                icon: Icons.remove,
                onTap: canDown ? () => unawaited(_shiftOctave(-1)) : null,
              ),
              SizedBox(
                width: 74,
                child: Text(
                  'C$lowOctave – C$highOctave',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                    color: Color(0xFFEADDC7),
                  ),
                ),
              ),
              _StepButton(
                icon: Icons.add,
                onTap: canUp ? () => unawaited(_shiftOctave(1)) : null,
              ),
            ],
          ),
        ),
        const Spacer(),
        _SustainButton(
          active: _sustain,
          onTap: canSustain ? _toggleSustain : null,
        ),
      ],
    );
  }

  Widget _buildHint() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFFD9A85A),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            '多指和弦 · 按得越低越响 · 可录音回放',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 0.4,
              color: const Color(0xFF8E7C65).withValues(alpha: 0.95),
            ),
          ),
        ),
      ],
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF241B14), Color(0xFF0C0A08)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -180,
            right: -120,
            child: Container(
              width: 380,
              height: 380,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x33E0A34B), Color(0x00E0A34B)],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -180,
            left: -140,
            child: Container(
              width: 420,
              height: 420,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x1FD9A24A), Color(0x00D9A24A)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToneShowcase extends StatelessWidget {
  const _ToneShowcase({required this.tone});

  final PianoTone tone;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 430),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: const Color(0x0DFFFFFF),
          border: Border.all(color: const Color(0x24F2CC8B)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.piano, size: 19, color: Color(0xFFE5B567)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    tone.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      color: Color(0xFFF2E3C9),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              tone.tagline,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                height: 1.4,
                letterSpacing: 0.3,
                color: Color(0xFFC9B696),
              ),
            ),
            const SizedBox(height: 9),
            Text(
              tone.note,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.55,
                color: const Color(0xFF9B8970).withValues(alpha: 0.95),
              ),
            ),
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: const Color(0x0FFFFFFF),
                border: Border.all(color: const Color(0x22F2CC8B)),
              ),
              child: Text(
                '${tone.source} · ${tone.license}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                  color: Color(0xFFBFA77F),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToneChip extends StatelessWidget {
  const _ToneChip({
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final PianoTone tone;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          color: selected ? const Color(0xFFE5B567) : const Color(0xFF1D1712),
          border: Border.all(
            color: selected ? const Color(0xFFFFDFA0) : const Color(0x22FFFFFF),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected
                    ? const Color(0xFF2A1C08)
                    : disabled
                    ? const Color(0x55D9A85A)
                    : const Color(0xFFD9A85A),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              tone.shortName,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                letterSpacing: 0.2,
                color: selected
                    ? const Color(0xFF2A1C08)
                    : disabled
                    ? const Color(0x66CDBBA0)
                    : const Color(0xFFCDBBA0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransportButton extends StatelessWidget {
  const _TransportButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: active ? color.withValues(alpha: 0.20) : Colors.transparent,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: enabled ? color : const Color(0x44FFFFFF),
            ),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                letterSpacing: 0.3,
                color: enabled
                    ? (active ? color : const Color(0xFFCDBBA0))
                    : const Color(0x44FFFFFF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetronomeControl extends StatelessWidget {
  const _MetronomeControl({
    required this.ready,
    required this.running,
    required this.bpm,
    required this.beat,
    required this.onToggle,
    required this.onSlower,
    required this.onFaster,
  });

  final bool ready;
  final bool running;
  final int bpm;
  final ValueNotifier<int> beat;
  final VoidCallback onToggle;
  final VoidCallback? onSlower;
  final VoidCallback? onFaster;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: ready ? onToggle : null,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 30,
            height: 32,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              color: running
                  ? const Color(0xFFE5B567)
                  : const Color(0x0FFFFFFF),
              border: Border.all(
                color: running
                    ? const Color(0xFFFFDFA0)
                    : const Color(0x22FFFFFF),
              ),
            ),
            child: Icon(
              Icons.timer,
              size: 16,
              color: running
                  ? const Color(0xFF2A1C08)
                  : ready
                  ? const Color(0xFFCDBBA0)
                  : const Color(0x44FFFFFF),
            ),
          ),
        ),
        const SizedBox(width: 3),
        ValueListenableBuilder<int>(
          valueListenable: beat,
          builder: (context, value, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 4; i++) ...[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 80),
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: running && value == i
                          ? (i == 0
                                ? const Color(0xFFFFDFA0)
                                : const Color(0xFFE5B567))
                          : const Color(0x33FFFFFF),
                    ),
                  ),
                  if (i != 3) const SizedBox(width: 2),
                ],
              ],
            );
          },
        ),
        const SizedBox(width: 3),
        _MiniButton(
          icon: Icons.remove,
          onTap: onSlower,
          color: const Color(0xFFCDBBA0),
        ),
        SizedBox(
          width: 24,
          child: Text(
            '$bpm',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFFEADDC7),
            ),
          ),
        ),
        _MiniButton(
          icon: Icons.add,
          onTap: onFaster,
          color: const Color(0xFFCDBBA0),
        ),
      ],
    );
  }
}

class _MiniButton extends StatelessWidget {
  const _MiniButton({
    required this.icon,
    required this.onTap,
    required this.color,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 22,
        height: 32,
        child: Icon(
          icon,
          size: 13,
          color: onTap == null ? const Color(0x33FFFFFF) : color,
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 42,
          height: 44,
          child: Icon(
            icon,
            size: 18,
            color: enabled ? const Color(0xFFD8C5A4) : const Color(0x33FFFFFF),
          ),
        ),
      ),
    );
  }
}

class _SustainButton extends StatelessWidget {
  const _SustainButton({required this.active, required this.onTap});

  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: active
              ? (enabled ? const Color(0xFFE5B567) : const Color(0x99E5B567))
              : const Color(0xFF1D1712),
          border: Border.all(
            color: active ? const Color(0xFFFFDFA0) : const Color(0x22FFFFFF),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.music_note,
              size: 17,
              color: active ? const Color(0xFF2A1C08) : const Color(0xFFB9A78D),
            ),
            const SizedBox(width: 5),
            Text(
              '延音',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                color: active
                    ? const Color(0xFF2A1C08)
                    : const Color(0xFFCDBBA0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FreeModeChip extends StatelessWidget {
  const _FreeModeChip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = selected && enabled;
    return GestureDetector(
      onTap: enabled ? onTap : null,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          color: active ? const Color(0xFFE5B567) : const Color(0xFF1D1712),
          border: Border.all(
            color: active ? const Color(0xFFFFDFA0) : const Color(0x22FFFFFF),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: !enabled
                ? const Color(0x55CDBBA0)
                : active
                ? const Color(0xFF2A1C08)
                : const Color(0xFFCDBBA0),
          ),
        ),
      ),
    );
  }
}
