import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../piano_engine.dart';
import '../piano_tone.dart';
import '../song/song.dart';
import 'key_nav_bar.dart';
import 'piano88_layout.dart';
import 'practice_engine.dart';
import 'practice_keyboard.dart';
import 'practice_settings.dart';
import 'practice_settings_sheet.dart';
import 'song_timeline.dart';

class PracticePage extends StatefulWidget {
  const PracticePage({super.key, required this.song});

  final Song song;

  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  final PracticeSettingsStore _store = PracticeSettingsStore();
  PianoEngine _audio = PianoEngine();
  PracticeEngine? _session;

  PracticeSettings _settings = const PracticeSettings();
  bool _loading = true;
  String? _error;
  bool _ready = false;

  int _mode = 1;
  int _mode1Base = 60;
  int _upperStart = kC4WhiteIndex;
  int _lowerStart = kC3WhiteIndex;

  Timer? _timer;
  Timer? _scrollSaveTimer;
  final Stopwatch _clock = Stopwatch();
  int _baseSongMs = 0;
  int _songTimeMs = 0;
  bool _finished = false;
  bool _started = false;

  final List<_EmojiFx> _emojiFx = [];
  final List<_FlashFx> _flashFx = [];

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scrollSaveTimer?.cancel();
    _clock.stop();
    _persistScrollNow();
    unawaited(_audio.dispose());
    super.dispose();
  }

  int get _preRollMs => _settings.config.effectiveLeadMs + 500;

  int _defaultMode() {
    if (widget.song.fitsMode1) return 1;
    if (widget.song.fitsMode2) return 2;
    return 3;
  }

  bool _modeAvailable(int mode) => switch (mode) {
    1 => widget.song.fitsMode1,
    2 => widget.song.fitsMode2,
    3 => widget.song.fitsMode3,
    _ => false,
  };

  Future<void> _bootstrap() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
        _ready = false;
      });
    }
    final oldAudio = _audio;
    _audio = PianoEngine(lowMidi: k88LowMidi, highMidi: k88HighMidi);
    unawaited(oldAudio.dispose());
    try {
      _settings = await _store.load();
      await _audio.loadTone(toneById(_settings.toneId));
      _audio.setSustain(true);
      if (!mounted) return;
      _mode = _defaultMode();
      _mode1Base = widget.song.mode1Bases.contains(60)
          ? 60
          : (widget.song.mode1Bases.isEmpty
                ? 60
                : widget.song.mode1Bases.first);
      _upperStart = _settings.upperScrollStart >= 0
          ? _settings.upperScrollStart.clamp(0, kMaxWhiteStart)
          : kC4WhiteIndex;
      _lowerStart = _settings.lowerScrollStart >= 0
          ? _settings.lowerScrollStart.clamp(0, kMaxWhiteStart)
          : kC3WhiteIndex;
      _ready = true;
      _startSession();
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '无法加载练习：$error';
      });
    }
  }

  void _startSession({bool autoStart = false}) {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
    _session = PracticeEngine(song: widget.song, config: _settings.config);
    _finished = false;
    _emojiFx.clear();
    _flashFx.clear();
    _clock.reset();
    _baseSongMs = -_preRollMs;
    _songTimeMs = _baseSongMs;
    _started = autoStart && !_settings.performanceMode;
    if (_started) {
      _clock.start();
      _timer = Timer.periodic(
        const Duration(milliseconds: 16),
        (_) => _onTick(),
      );
    }
  }

  void _restart({bool autoStart = true}) {
    if (!_ready) return;
    _startSession(autoStart: autoStart);
    setState(() {});
  }

  void _begin() {
    if (!_ready || _finished || _settings.performanceMode) return;
    if (!_started) {
      _started = true;
      _clock.reset();
      _clock.start();
      _timer ??= Timer.periodic(
        const Duration(milliseconds: 16),
        (_) => _onTick(),
      );
      setState(() {});
    }
  }

  void _togglePlayPause() {
    if (!_ready || _settings.performanceMode) return;
    if (_finished) {
      _restart(autoStart: true);
      return;
    }
    if (!_started) {
      _begin();
      return;
    }
    if (_timer == null) {
      _resumeClock();
    } else {
      _pauseClock();
    }
    setState(() {});
  }

  void _pauseClock() {
    if (_timer == null) return;
    _baseSongMs = _songTimeMs;
    _clock.stop();
    _timer?.cancel();
    _timer = null;
  }

  void _resumeClock() {
    if (!_ready ||
        _finished ||
        _settings.performanceMode ||
        _timer != null ||
        !_started) {
      return;
    }
    _clock.reset();
    _clock.start();
    _timer = Timer.periodic(const Duration(milliseconds: 16), (_) => _onTick());
  }

  void _onTick() {
    if (!mounted ||
        !_ready ||
        !_started ||
        _finished ||
        _settings.performanceMode) {
      return;
    }
    _songTimeMs = _baseSongMs + _clock.elapsedMilliseconds;
    final session = _session;
    if (session != null) {
      final feedbacks = session.advanceTo(_songTimeMs);
      if (_settings.judgingEnabled) _consume(feedbacks);
      if (session.isFinished) {
        _finished = true;
        _timer?.cancel();
        _timer = null;
        _clock.stop();
        _baseSongMs = _songTimeMs;
        setState(() {});
        return;
      }
    }
    _pruneFx();
    setState(() {});
  }

  void _consume(List<PracticeFeedback> feedbacks) {
    for (final feedback in feedbacks) {
      _flashFx.add(
        _FlashFx(
          midi: feedback.midi,
          color: _judgmentColor(feedback.judgment),
          timeMs: _songTimeMs,
        ),
      );
      if (_settings.emojiEnabled) {
        _emojiFx.add(
          _EmojiFx(
            midi: feedback.midi,
            emoji: _emojiFor(feedback.judgment),
            timeMs: _songTimeMs,
          ),
        );
      }
    }
  }

  void _pruneFx() {
    _flashFx.removeWhere((fx) => _songTimeMs - fx.timeMs > 320);
    _emojiFx.removeWhere((fx) => _songTimeMs - fx.timeMs > 900);
  }

  Color _judgmentColor(PracticeJudgment judgment) => switch (judgment) {
    PracticeJudgment.great => const Color(0xFF7EE0B8),
    PracticeJudgment.good => const Color(0xFFB7E38A),
    PracticeJudgment.miss => const Color(0xFFC96969),
  };

  String _emojiFor(PracticeJudgment judgment) => switch (judgment) {
    PracticeJudgment.great => _settings.greatEmoji,
    PracticeJudgment.good => _settings.goodEmoji,
    PracticeJudgment.miss => _settings.missEmoji,
  };

  void _handleNoteOn(int midi, double velocity) {
    if (!_ready) return;
    unawaited(_audio.noteOn(midi, velocity));
    if (_finished || _settings.performanceMode || !_settings.judgingEnabled) {
      return;
    }
    final session = _session;
    if (session == null) return;
    final result = session.press(midi, _songTimeMs);
    if (result.feedbacks.isNotEmpty) {
      _consume(result.feedbacks);
      _pruneFx();
      if (mounted) setState(() {});
    }
  }

  void _handleNoteOff(int midi) {
    if (!_ready) return;
    unawaited(_audio.noteOff(midi));
  }

  void _selectMode(int mode) {
    if (!_modeAvailable(mode) || mode == _mode) return;
    setState(() {
      _mode = mode;
      if (mode == 1 && !widget.song.mode1Bases.contains(_mode1Base)) {
        _mode1Base = widget.song.mode1Bases.contains(60)
            ? 60
            : widget.song.mode1Bases.first;
      }
    });
  }

  void _selectBase(int base) {
    if (!widget.song.mode1Bases.contains(base) || base == _mode1Base) return;
    setState(() => _mode1Base = base);
  }

  void _setUpperStart(int value) {
    final next = value.clamp(0, kMaxWhiteStart);
    if (next == _upperStart) return;
    setState(() => _upperStart = next);
    _scheduleScrollSave();
  }

  void _setLowerStart(int value) {
    final next = value.clamp(0, kMaxWhiteStart);
    if (next == _lowerStart) return;
    setState(() => _lowerStart = next);
    _scheduleScrollSave();
  }

  void _scheduleScrollSave() {
    _settings = _settings.copyWith(
      upperScrollStart: _upperStart,
      lowerScrollStart: _lowerStart,
    );
    _scrollSaveTimer?.cancel();
    _scrollSaveTimer = Timer(const Duration(milliseconds: 500), () {
      unawaited(_store.save(_settings));
    });
  }

  void _persistScrollNow() {
    _settings = _settings.copyWith(
      upperScrollStart: _upperStart,
      lowerScrollStart: _lowerStart,
    );
    unawaited(_store.save(_settings));
  }

  void _togglePerformance() {
    if (!_ready) return;
    final next = _settings.copyWith(
      performanceMode: !_settings.performanceMode,
    );
    _settings = next;
    unawaited(_store.save(next));
    if (next.performanceMode) {
      _pauseClock();
      unawaited(_audio.stopAll());
    } else {
      _resumeClock();
    }
    setState(() {});
  }

  Future<void> _openSettings() async {
    if (!_ready) return;
    final result = await showPracticeSettingsSheet(context, _settings);
    if (!mounted || result == null) return;
    final timingChanged = result.config != _settings.config;
    final performanceChanged =
        result.performanceMode != _settings.performanceMode;
    _settings = result;
    unawaited(_store.save(result));
    if (timingChanged) {
      _startSession();
      _snack('判定参数已更新，已回到准备状态');
    } else if (performanceChanged) {
      if (result.performanceMode) {
        _pauseClock();
        unawaited(_audio.stopAll());
      } else {
        _resumeClock();
      }
    }
    setState(() {});
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  List<RingPrompt> _buildRings() {
    if (!_settings.ringEnabled || _settings.performanceMode) {
      return const <RingPrompt>[];
    }
    final session = _session;
    if (session == null) return const <RingPrompt>[];
    final rings = <RingPrompt>[];
    for (final note in session.notes) {
      if (note.isJudged) continue;
      final lead = session.leadMsForUnit(note.unitIndex);
      final delta = _songTimeMs - note.startMs;
      if (delta < -lead || delta > session.goodWindowMs) continue;
      rings.add(
        RingPrompt(
          midi: note.midi,
          progress: ((delta + lead) / lead).clamp(0.0, 1.0),
        ),
      );
    }
    return rings;
  }

  List<JudgmentFlash> _buildFlashes() {
    if (!_settings.judgingEnabled || _settings.performanceMode) {
      return const <JudgmentFlash>[];
    }
    return [
      for (final fx in _flashFx)
        if (_songTimeMs >= fx.timeMs && _songTimeMs - fx.timeMs <= 320)
          JudgmentFlash(
            midi: fx.midi,
            color: fx.color,
            progress: ((_songTimeMs - fx.timeMs) / 320).clamp(0.0, 1.0),
          ),
    ];
  }

  List<EmojiPop> _buildEmojis() {
    if (!_settings.judgingEnabled ||
        !_settings.emojiEnabled ||
        _settings.performanceMode) {
      return const <EmojiPop>[];
    }
    return [
      for (final fx in _emojiFx)
        if (_songTimeMs >= fx.timeMs && _songTimeMs - fx.timeMs <= 900)
          EmojiPop(
            midi: fx.midi,
            emoji: fx.emoji,
            progress: ((_songTimeMs - fx.timeMs) / 900).clamp(0.0, 1.0),
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final practice = !_settings.performanceMode;
    final showHud =
        _ready &&
        practice &&
        _settings.judgingEnabled &&
        _settings.scoringEnabled;
    return Scaffold(
      backgroundColor: const Color(0xFF0B0908),
      body: Stack(
        children: [
          const Positioned.fill(child: _PracticeBackdrop()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Column(
                children: [
                  _buildTopBar(),
                  if (_ready) ...[
                    const SizedBox(height: 6),
                    _buildModeRow(showScore: showHud),
                  ],
                  if (showHud) _buildHud(),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: _loading || _error != null
                              ? _buildStatus()
                              : _buildModeArea(),
                        ),
                        if (_ready &&
                            !_started &&
                            !_finished &&
                            !_settings.performanceMode)
                          Positioned.fill(child: _buildReadyOverlay()),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_finished && !_settings.performanceMode)
            Positioned.fill(child: _buildEndOverlay()),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    final song = widget.song;
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back, size: 20),
          color: const Color(0xFFEADDC7),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
        ),
        const SizedBox(width: 2),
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
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  color: Color(0xFFF2E3C9),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                '${song.bpm.round()} BPM · ${song.timeSignatureNumerator}/${song.timeSignatureDenominator} · ${song.totalUnits} 单元',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9.5,
                  letterSpacing: 0.3,
                  color: Color(0xFF9B8970),
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _ready && !_settings.performanceMode
              ? _togglePlayPause
              : null,
          icon: Icon(
            _finished
                ? Icons.refresh
                : (!_started || _timer == null
                      ? Icons.play_arrow
                      : Icons.pause),
            size: 22,
          ),
          color: const Color(0xFFE5B567),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
        ),
        IconButton(
          onPressed: _ready && !_settings.performanceMode
              ? () => _restart(autoStart: false)
              : null,
          icon: const Icon(Icons.replay, size: 18),
          color: const Color(0xFFCDBBA0),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 30, minHeight: 34),
        ),
        GestureDetector(
          onTap: _ready ? _togglePerformance : null,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: _settings.performanceMode
                  ? const Color(0xFFE5B567)
                  : const Color(0xFF1D1712),
              border: Border.all(
                color: _settings.performanceMode
                    ? const Color(0xFFFFDFA0)
                    : const Color(0x22FFFFFF),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _settings.performanceMode ? Icons.piano : Icons.school,
                  size: 13,
                  color: _settings.performanceMode
                      ? const Color(0xFF2A1C08)
                      : const Color(0xFFCDBBA0),
                ),
                const SizedBox(width: 4),
                Text(
                  _settings.performanceMode ? '演奏' : '练习',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: _settings.performanceMode
                        ? const Color(0xFF2A1C08)
                        : const Color(0xFFCDBBA0),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 2),
        IconButton(
          onPressed: _ready ? _openSettings : null,
          icon: const Icon(Icons.settings, size: 19),
          color: const Color(0xFFCDBBA0),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
        ),
      ],
    );
  }

  Widget _buildReadyOverlay() {
    return GestureDetector(
      onTap: _begin,
      behavior: HitTestBehavior.opaque,
      child: Container(
        color: const Color(0xCC0B0908),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFE5B567),
                border: Border.all(color: const Color(0xFFFFDFA0)),
                boxShadow: const [
                  BoxShadow(color: Color(0x66000000), blurRadius: 22),
                ],
              ),
              child: const Icon(
                Icons.play_arrow,
                size: 36,
                color: Color(0xFF2A1C08),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '点击开始练习',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                color: Color(0xFFF2E3C9),
              ),
            ),
            const SizedBox(height: 6),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 30),
              child: Text(
                '圆环会在音符到来前提前出现；先点上方 ▶ 也可开始\n练习中可随时暂停/继续；点右上角设置可改难度与表情',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.5,
                  color: Color(0xFF9B8970),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeRow({required bool showScore}) {
    final session = _session;
    return Row(
      children: [
        _ModeChip(
          label: '模式一',
          selected: _mode == 1,
          enabled: widget.song.fitsMode1,
          onTap: () => _selectMode(1),
        ),
        const SizedBox(width: 5),
        _ModeChip(
          label: '模式二',
          selected: _mode == 2,
          enabled: widget.song.fitsMode2,
          onTap: () => _selectMode(2),
        ),
        const SizedBox(width: 5),
        _ModeChip(
          label: '模式三',
          selected: _mode == 3,
          enabled: widget.song.fitsMode3,
          onTap: () => _selectMode(3),
        ),
        const Spacer(),
        if (showScore && session != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '得分',
                style: TextStyle(fontSize: 10, color: Color(0xFF9B8970)),
              ),
              const SizedBox(width: 5),
              Text(
                session.score.toStringAsFixed(1),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFF2E3C9),
                ),
              ),
              const Text(
                ' / 100',
                style: TextStyle(fontSize: 9.5, color: Color(0xFF9B8970)),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildHud() {
    final session = _session;
    if (session == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        children: [
          Row(
            children: [
              _countChip('Great', session.greatCount, const Color(0xFF7EE0B8)),
              const SizedBox(width: 8),
              _countChip('Good', session.goodCount, const Color(0xFFB7E38A)),
              const SizedBox(width: 8),
              _countChip('Miss', session.missCount, const Color(0xFFC96969)),
              const Spacer(),
              Text(
                '${_formatTime(_songTimeMs.clamp(0, widget.song.durationMs))} / ${_formatTime(widget.song.durationMs)}',
                style: const TextStyle(fontSize: 9.5, color: Color(0xFF9B8970)),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: widget.song.durationMs == 0
                  ? 0
                  : (_songTimeMs / widget.song.durationMs).clamp(0.0, 1.0),
              minHeight: 2.5,
              backgroundColor: const Color(0x1FFFFFFF),
              valueColor: const AlwaysStoppedAnimation(Color(0xFFE5B567)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _countChip(String label, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 4),
        Text(
          '$label $count',
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: Color(0xFFCDBBA0),
          ),
        ),
      ],
    );
  }

  Widget _buildStatus() {
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 32, color: Color(0xFFE0A24A)),
            const SizedBox(height: 12),
            const Text(
              '练习加载失败',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Color(0xFFF0E1C8),
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: Color(0xFFA99478),
                ),
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => unawaited(_bootstrap()),
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('重试'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFE5B567),
                side: const BorderSide(color: Color(0x66E5B567)),
              ),
            ),
          ],
        ),
      );
    }
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: Color(0xFFE5B567),
              backgroundColor: Color(0x22FFFFFF),
            ),
          ),
          SizedBox(height: 14),
          Text(
            '正在准备练习…',
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 1,
              color: Color(0xFFBFA77F),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeArea() {
    return switch (_mode) {
      1 => _buildMode1(),
      2 => _buildMode2(),
      _ => _buildMode3(),
    };
  }

  Widget _keyboardRow(int whiteStart) {
    return PracticeKeyboardRow(
      whiteStart: whiteStart,
      onNoteOn: _handleNoteOn,
      onNoteOff: _handleNoteOff,
      rings: _buildRings(),
      flashes: _buildFlashes(),
      emojis: _buildEmojis(),
      ringColor: _settings.ringColor,
      ringSize: _settings.ringSize,
    );
  }

  Widget _buildMode1() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final kbHeight = (constraints.maxHeight * 0.55).clamp(160.0, 280.0);
        final bases = widget.song.mode1Bases;
        return Column(
          children: [
            Expanded(
              child: SongTimeline(
                song: widget.song,
                currentMs: _songTimeMs.toDouble(),
              ),
            ),
            const SizedBox(height: 8),
            if (bases.length > 1)
              Row(
                children: [
                  const Text(
                    '键盘音区',
                    style: TextStyle(fontSize: 10, color: Color(0xFF9B8970)),
                  ),
                  const SizedBox(width: 8),
                  for (final base in bases) ...[
                    _SmallChoice(
                      label: base == 48 ? 'C3–C5' : 'C4–C6',
                      selected: _mode1Base == base,
                      onTap: () => _selectBase(base),
                    ),
                    const SizedBox(width: 6),
                  ],
                  const Spacer(),
                ],
              ),
            SizedBox(
              height: kbHeight,
              child: _keyboardRow(
                _mode1Base == 48 ? kC3WhiteIndex : kC4WhiteIndex,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMode2() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rowH = ((constraints.maxHeight - 44) / 2).clamp(110.0, 240.0);
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _rowLabel('上排 · C4–C6'),
            SizedBox(height: rowH, child: _keyboardRow(kC4WhiteIndex)),
            const SizedBox(height: 6),
            _rowLabel('下排 · C3–C5'),
            SizedBox(height: rowH, child: _keyboardRow(kC3WhiteIndex)),
          ],
        );
      },
    );
  }

  Widget _buildMode3() {
    final noteMidis = [for (final note in widget.song.notes) note.midi];
    return LayoutBuilder(
      builder: (context, constraints) {
        final rowH = ((constraints.maxHeight - 76) / 2).clamp(110.0, 230.0);
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            KeyNavBar(
              whiteStart: _upperStart,
              onChanged: _setUpperStart,
              onReset: () => _setUpperStart(kC4WhiteIndex),
              noteMidis: noteMidis,
              label: '上排',
            ),
            const SizedBox(height: 4),
            SizedBox(height: rowH, child: _keyboardRow(_upperStart)),
            const SizedBox(height: 6),
            KeyNavBar(
              whiteStart: _lowerStart,
              onChanged: _setLowerStart,
              onReset: () => _setLowerStart(kC3WhiteIndex),
              noteMidis: noteMidis,
              label: '下排',
            ),
            const SizedBox(height: 4),
            SizedBox(height: rowH, child: _keyboardRow(_lowerStart)),
          ],
        );
      },
    );
  }

  Widget _rowLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
          color: Color(0xFF9B8970),
        ),
      ),
    ),
  );

  Widget _buildEndOverlay() {
    final session = _session;
    final showScore =
        session != null && _settings.judgingEnabled && _settings.scoringEnabled;
    return Container(
      color: const Color(0xB8000000),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: const Color(0xFF1A1512),
          border: Border.all(color: const Color(0x44F2CC8B)),
          boxShadow: const [
            BoxShadow(color: Color(0x99000000), blurRadius: 30),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '练习完成',
              style: TextStyle(
                fontSize: 12,
                letterSpacing: 2,
                color: Color(0xFF9B8970),
              ),
            ),
            const SizedBox(height: 8),
            if (showScore) ...[
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    session.score.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 46,
                      fontWeight: FontWeight.w800,
                      height: 1,
                      color: Color(0xFFF2E3C9),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 7, left: 4),
                    child: Text(
                      '/ 100',
                      style: TextStyle(fontSize: 12, color: Color(0xFF9B8970)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Great ${session.greatCount}  ·  Good ${session.goodCount}  ·  Miss ${session.missCount}',
                style: const TextStyle(fontSize: 11, color: Color(0xFFCDBBA0)),
              ),
            ] else
              const Text(
                '已关闭判定/计分，本次仅完成演奏。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: Color(0xFFCDBBA0),
                ),
              ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFCDBBA0),
                      side: const BorderSide(color: Color(0x44FFFFFF)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('返回曲库'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _restart,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE5B567),
                      foregroundColor: const Color(0xFF2A1C08),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      '再练一次',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(int milliseconds) {
    final totalSeconds = (milliseconds / 1000).floor();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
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
          color: selected && enabled
              ? const Color(0xFFE5B567)
              : const Color(0xFF1D1712),
          border: Border.all(
            color: selected && enabled
                ? const Color(0xFFFFDFA0)
                : const Color(0x22FFFFFF),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: !enabled
                ? const Color(0x55CDBBA0)
                : selected
                ? const Color(0xFF2A1C08)
                : const Color(0xFFCDBBA0),
          ),
        ),
      ),
    );
  }
}

class _SmallChoice extends StatelessWidget {
  const _SmallChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: selected ? const Color(0x33E5B567) : const Color(0x0FFFFFFF),
          border: Border.all(
            color: selected ? const Color(0xFFE5B567) : const Color(0x22FFFFFF),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? const Color(0xFFEADDC7) : const Color(0xFFCDBBA0),
          ),
        ),
      ),
    );
  }
}

class _EmojiFx {
  const _EmojiFx({
    required this.midi,
    required this.emoji,
    required this.timeMs,
  });
  final int midi;
  final String emoji;
  final int timeMs;
}

class _FlashFx {
  const _FlashFx({
    required this.midi,
    required this.color,
    required this.timeMs,
  });
  final int midi;
  final Color color;
  final int timeMs;
}

class _PracticeBackdrop extends StatelessWidget {
  const _PracticeBackdrop();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF201812), Color(0xFF0B0908)],
        ),
      ),
    );
  }
}
