/// Pure-Dart practice judgment and scoring engine (no Flutter dependency).
///
/// One [PracticeEngine] tracks a single attempt of a [Song]. The UI drives it
/// with two calls on the same millisecond clock (0 = start of the attempt):
///
/// * [PracticeEngine.advanceTo] on every tick with the elapsed time; it expires
///   notes whose good window has passed;
/// * [PracticeEngine.press] for every key press with the same elapsed time.
///
/// Both calls return the [PracticeFeedback] records created by that call, in
/// emission order. The complete rule set, field semantics and documented
/// tie-breaks live in `docs/PRACTICE_ENGINE.md`.
library;

import 'dart:collection';
import 'dart:math' as math;

import '../song/song.dart';

/// Judgment of one note, and (through the worst note) of one unit.
///
/// The declaration order is the severity order: great < good < miss.
enum PracticeJudgment { great, good, miss }

/// Difficulty presets for the judgment windows and the ring lead time.
///
/// [greatWindowMs] and [goodWindowMs] are absolute offsets from the note
/// start; [leadMs] is the default time a unit's ring is shown before its
/// start. A [PracticeConfig] can override each of the three individually.
enum PracticeDifficulty {
  easy(greatWindowMs: 60, goodWindowMs: 160, leadMs: 1200),
  standard(greatWindowMs: 40, goodWindowMs: 120, leadMs: 800),
  strict(greatWindowMs: 25, goodWindowMs: 90, leadMs: 500);

  const PracticeDifficulty({
    required this.greatWindowMs,
    required this.goodWindowMs,
    required this.leadMs,
  });

  final int greatWindowMs;
  final int goodWindowMs;
  final int leadMs;
}

/// Timing configuration for one practice attempt.
///
/// The nullable fields override the preset of [difficulty] one by one; the
/// `effective*` getters return the values actually used by [PracticeEngine].
class PracticeConfig {
  const PracticeConfig({
    this.difficulty = PracticeDifficulty.standard,
    this.leadMs,
    this.greatWindowMs,
    this.goodWindowMs,
  });

  final PracticeDifficulty difficulty;

  /// Overrides [PracticeDifficulty.leadMs] when non-null.
  final int? leadMs;

  /// Overrides [PracticeDifficulty.greatWindowMs] when non-null.
  final int? greatWindowMs;

  /// Overrides [PracticeDifficulty.goodWindowMs] when non-null.
  final int? goodWindowMs;

  /// Base ring lead time in milliseconds (before the per-unit auto shrink).
  int get effectiveLeadMs => leadMs ?? difficulty.leadMs;

  /// |press time - note start| at or below which a press is a Great.
  int get effectiveGreatWindowMs => greatWindowMs ?? difficulty.greatWindowMs;

  /// |press time - note start| at or below which a press is a Good.
  int get effectiveGoodWindowMs => goodWindowMs ?? difficulty.goodWindowMs;

  /// Copy with replacements; existing overrides are kept unless replaced.
  PracticeConfig copyWith({
    PracticeDifficulty? difficulty,
    int? leadMs,
    int? greatWindowMs,
    int? goodWindowMs,
  }) {
    return PracticeConfig(
      difficulty: difficulty ?? this.difficulty,
      leadMs: leadMs ?? this.leadMs,
      greatWindowMs: greatWindowMs ?? this.greatWindowMs,
      goodWindowMs: goodWindowMs ?? this.goodWindowMs,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PracticeConfig &&
            other.difficulty == difficulty &&
            other.leadMs == leadMs &&
            other.greatWindowMs == greatWindowMs &&
            other.goodWindowMs == goodWindowMs;
  }

  @override
  int get hashCode =>
      Object.hash(difficulty, leadMs, greatWindowMs, goodWindowMs);

  @override
  String toString() =>
      'PracticeConfig(${difficulty.name}, great=${effectiveGreatWindowMs}ms, '
      'good=${effectiveGoodWindowMs}ms, lead=${effectiveLeadMs}ms)';
}

/// Mutable judgment state of one [SongNote].
///
/// [PracticeEngine] is the only writer; UI code should treat these fields as
/// read-only.
class PracticeNoteState {
  PracticeNoteState({
    required this.noteIndex,
    required this.midi,
    required this.startMs,
    required this.unitIndex,
  });

  /// Index into [Song.notes], and into [PracticeEngine.notes].
  final int noteIndex;

  final int midi;

  /// Note start time in milliseconds on the song clock.
  final int startMs;

  /// Index into [Song.units] / [PracticeEngine.units]; -1 when the note's
  /// [SongNote.unitIndex] does not match any unit.
  final int unitIndex;

  /// Null while the note is still pending.
  PracticeJudgment? judgment;

  /// Time at which [judgment] was assigned: the press time for a press, the
  /// deadline (start + goodWindowMs) for a window expiry, or the trigger time
  /// of a unit-miss cascade.
  int? judgedAtMs;

  bool get isJudged => judgment != null;
  bool get isPending => judgment == null;

  @override
  String toString() =>
      'PracticeNoteState(#$noteIndex midi=$midi start=${startMs}ms '
      'unit=$unitIndex judgment=${judgment?.name})';
}

/// Mutable judgment state of one [SongUnit] (a single note or a chord).
class PracticeUnitState {
  PracticeUnitState({
    required this.unitIndex,
    required this.startMs,
    required List<int> noteIndices,
  }) : noteIndices = List.unmodifiable(noteIndices);

  /// Position of the unit in [Song.units] (the importers set [SongUnit.index]
  /// to the same value).
  final int unitIndex;

  /// Unit start time in milliseconds on the song clock.
  final int startMs;

  /// Indices into [Song.notes] / [PracticeEngine.notes], sorted ascending.
  final List<int> noteIndices;

  /// Null while the unit is unresolved.
  PracticeJudgment? judgment;

  /// Time at which the unit was finalized (the last note's judgment time).
  int? finalizedAtMs;

  bool get resolved => judgment != null;

  bool get isChord => noteIndices.length > 1;

  @override
  String toString() =>
      'PracticeUnitState(#$unitIndex start=${startMs}ms notes=$noteIndices '
      'judgment=${judgment?.name})';
}

/// One emoji-driving feedback event for a judged note.
///
/// Exactly one feedback per unit has [unitFinalized] true: the event at which
/// the unit received its final [PracticeUnitState.judgment]. [unitJudgment] is
/// non-null only on that event.
class PracticeFeedback {
  const PracticeFeedback({
    required this.timeMs,
    required this.midi,
    required this.unitIndex,
    required this.judgment,
    this.unitFinalized = false,
    this.unitJudgment,
  });

  /// Event time on the song clock; never later than the time passed to the
  /// [PracticeEngine.press] / [PracticeEngine.advanceTo] call that produced it.
  ///
  /// * press Great/Good, early-press Miss, wrong-note Miss: the press time;
  /// * window-expiry Miss (advanceTo, or the expiry step of press): the
  ///   deadline `start + goodWindowMs` of the note whose window expired.
  final int timeMs;

  final int midi;

  /// Index into [Song.units] / [PracticeEngine.units].
  final int unitIndex;

  final PracticeJudgment judgment;

  /// True only for the feedback that finalized the unit.
  final bool unitFinalized;

  /// Final unit judgment; non-null if and only if [unitFinalized] is true.
  final PracticeJudgment? unitJudgment;

  @override
  String toString() =>
      'PracticeFeedback(t=${timeMs}ms midi=$midi unit=$unitIndex '
      'judgment=${judgment.name}${unitFinalized ? ' unitFinalized=${unitJudgment?.name}' : ''})';
}

/// What one [PracticeEngine.press] call did.
enum PracticePressDisposition {
  /// The press produced judgments: Great/Good on the pressed note, or Miss on
  /// an early press / wrong note. See [PracticePressResult.feedbacks].
  judged,

  /// The press was too early to count but outside the good window, and less
  /// than 250ms early: no judgment, no feedback, the note stays pending.
  invalid,

  /// The press matched no pending note and no active unit, so nothing
  /// happened. [PracticePressResult.feedbacks] may still hold expiry
  /// feedbacks produced before the press was considered.
  ignored,
}

/// Result of one [PracticeEngine.press] call.
class PracticePressResult {
  PracticePressResult({
    required this.disposition,
    List<PracticeFeedback> feedbacks = const <PracticeFeedback>[],
  }) : feedbacks = List.unmodifiable(feedbacks);

  final PracticePressDisposition disposition;

  /// Every feedback produced by the call: expiry feedbacks first, then the
  /// press's own feedbacks.
  final List<PracticeFeedback> feedbacks;

  @override
  String toString() =>
      'PracticePressResult(${disposition.name}, ${feedbacks.length} feedbacks)';
}

/// Minimum ring lead time used by the auto-shrink formula.
const int _minAutoLeadMs = 300;

/// Margin subtracted from the gap to the next unit by the auto-shrink.
const int _autoLeadGapMarginMs = 50;

/// A press this many milliseconds or more before a note is a Miss.
const int _earlyMissThresholdMs = 250;

/// Extra time added after the last deadline before [PracticeEngine.isFinished].
const int _finishTailMs = 250;

const int _greatScoreTenths = 10;
const int _goodScoreTenths = 7;

/// Judgment and scoring engine for one attempt of a [Song].
class PracticeEngine {
  PracticeEngine({required this.song, required this.config}) {
    _buildStates();
  }

  /// The song being practised.
  final Song song;

  final PracticeConfig config;

  int _currentTimeMs = 0;
  int _lastNoteStartMs = 0;
  List<PracticeNoteState> _notes = <PracticeNoteState>[];
  List<PracticeUnitState> _units = <PracticeUnitState>[];
  List<int> _unitLeadMs = <int>[];
  late UnmodifiableListView<PracticeNoteState> _notesView;
  late UnmodifiableListView<PracticeUnitState> _unitsView;
  final Map<int, int> _unitPositionBySongIndex = <int, int>{};
  final Map<int, List<int>> _noteIndicesByMidi = <int, List<int>>{};

  /// Practice clock: the greatest time ever passed to [advanceTo] or [press].
  int get currentTimeMs => _currentTimeMs;

  /// |delta| <= this is a Great.
  int get greatWindowMs => config.effectiveGreatWindowMs;

  /// |delta| <= this (and > [greatWindowMs]) is a Good.
  int get goodWindowMs => config.effectiveGoodWindowMs;

  /// Base ring lead time before the per-unit auto shrink.
  int get leadMs => config.effectiveLeadMs;

  /// 100 / total number of units: the score value of one unit before its
  /// Great/Good/Miss factor.
  double get unitBaseScore => _units.isEmpty ? 0.0 : 100.0 / _units.length;

  int get totalUnits => _units.length;

  /// Number of units finalized as Great, Good or Miss.
  int get resolvedUnits {
    var count = 0;
    for (final unit in _units) {
      if (unit.resolved) count++;
    }
    return count;
  }

  /// Units judged Great. Counts are per unit, never per note.
  int get greatCount => _countUnits(PracticeJudgment.great);

  /// Units judged Good.
  int get goodCount => _countUnits(PracticeJudgment.good);

  /// Units judged Miss.
  int get missCount => _countUnits(PracticeJudgment.miss);

  /// Current score in 0..100: Great 1.0, Good 0.7, Miss 0 of [unitBaseScore].
  ///
  /// Computed from integer tenths, so an all-Great run is exactly 100.0.
  double get score {
    if (_units.isEmpty) return 0.0;
    var tenths = 0;
    for (final unit in _units) {
      if (unit.judgment == PracticeJudgment.great) {
        tenths += _greatScoreTenths;
      } else if (unit.judgment == PracticeJudgment.good) {
        tenths += _goodScoreTenths;
      }
    }
    return 100.0 * tenths / (10 * _units.length);
  }

  /// Per-note states in [Song.notes] order (live read-only view).
  List<PracticeNoteState> get notes => _notesView;

  /// Per-unit states in [Song.units] order (live read-only view).
  List<PracticeUnitState> get units => _unitsView;

  /// Start time of the latest note in the song (0 when there are no notes).
  int get lastNoteStartMs => song.notes.isEmpty ? 0 : _lastNoteStartMs;

  /// Time at which the attempt counts as finished:
  /// max([Song.durationMs], last note start + [goodWindowMs]) + 250.
  int get finishTimeMs {
    final lastDeadline = song.notes.isEmpty
        ? 0
        : _lastNoteStartMs + goodWindowMs;
    return math.max(song.durationMs, lastDeadline) + _finishTailMs;
  }

  /// True once [currentTimeMs] reaches [finishTimeMs].
  bool get isFinished => _currentTimeMs >= finishTimeMs;

  /// Ring lead time for the unit at [unitIndex] (position in [Song.units]).
  ///
  /// Non-last unit: `min(base, max(300, gap - 50))` with
  /// `gap = next.startMs - unit.startMs`. The last unit, and any out-of-range
  /// index, use the base lead.
  int leadMsForUnit(int unitIndex) {
    if (unitIndex < 0 || unitIndex >= _unitLeadMs.length) {
      return config.effectiveLeadMs;
    }
    return _unitLeadMs[unitIndex];
  }

  /// Advances the practice clock to [timeMs] and misses every note whose good
  /// window already closed. Returns the feedbacks created by this call.
  ///
  /// [currentTimeMs] never moves backwards. A Miss is reported at the note's
  /// deadline (`start + goodWindowMs`), not at [timeMs].
  List<PracticeFeedback> advanceTo(int timeMs) {
    final feedbacks = _expireAt(timeMs);
    if (timeMs > _currentTimeMs) _currentTimeMs = timeMs;
    return List<PracticeFeedback>.unmodifiable(feedbacks);
  }

  /// Handles a key press of [midi] at [timeMs] on the practice clock.
  ///
  /// The press first expires notes overdue at [timeMs], then judges the
  /// nearest pending note with [midi] (see `docs/PRACTICE_ENGINE.md`).
  PracticePressResult press(int midi, int timeMs) {
    final feedbacks = <PracticeFeedback>[];
    feedbacks.addAll(_expireAt(timeMs));
    if (timeMs > _currentTimeMs) _currentTimeMs = timeMs;

    final note = _findCandidate(midi, timeMs);
    if (note == null) {
      final activeUnit = _nearestActiveUnit(timeMs);
      if (activeUnit == null) {
        return PracticePressResult(
          disposition: PracticePressDisposition.ignored,
          feedbacks: feedbacks,
        );
      }
      feedbacks.addAll(_missUnit(activeUnit, timeMs));
      return PracticePressResult(
        disposition: PracticePressDisposition.judged,
        feedbacks: feedbacks,
      );
    }

    final delta = timeMs - note.startMs;
    final absDelta = delta.abs();
    if (absDelta <= greatWindowMs) {
      return _judgeNote(note, PracticeJudgment.great, timeMs, feedbacks);
    }
    if (absDelta <= goodWindowMs) {
      return _judgeNote(note, PracticeJudgment.good, timeMs, feedbacks);
    }
    if (delta < 0) {
      if (-delta < _earlyMissThresholdMs) {
        return PracticePressResult(
          disposition: PracticePressDisposition.invalid,
          feedbacks: feedbacks,
        );
      }
      feedbacks.addAll(_missUnit(_units[note.unitIndex], timeMs));
      return PracticePressResult(
        disposition: PracticePressDisposition.judged,
        feedbacks: feedbacks,
      );
    }
    // Defensive: a late press beyond the good window (the expiry step above
    // normally handles this already).
    feedbacks.addAll(_missUnit(_units[note.unitIndex], timeMs));
    return PracticePressResult(
      disposition: PracticePressDisposition.judged,
      feedbacks: feedbacks,
    );
  }

  /// Restarts the attempt: every note is pending, every unit is unresolved,
  /// counters and [currentTimeMs] are reset. Re-fetch [notes] / [units]
  /// afterwards; the lists are rebuilt.
  void reset() {
    _buildStates();
  }

  int _countUnits(PracticeJudgment judgment) {
    var count = 0;
    for (final unit in _units) {
      if (unit.judgment == judgment) count++;
    }
    return count;
  }

  void _buildStates() {
    _unitPositionBySongIndex.clear();
    final unitStates = <PracticeUnitState>[];
    for (var position = 0; position < song.units.length; position++) {
      final unit = song.units[position];
      _unitPositionBySongIndex[unit.index] = position;
      final noteIndices = <int>[
        for (final index in unit.noteIndices)
          if (index >= 0 && index < song.notes.length) index,
      ]..sort();
      unitStates.add(
        PracticeUnitState(
          unitIndex: position,
          startMs: unit.startMs,
          noteIndices: noteIndices,
        ),
      );
    }

    _noteIndicesByMidi.clear();
    final noteStates = <PracticeNoteState>[];
    var lastStart = 0;
    for (var index = 0; index < song.notes.length; index++) {
      final note = song.notes[index];
      noteStates.add(
        PracticeNoteState(
          noteIndex: index,
          midi: note.midi,
          startMs: note.startMs,
          unitIndex: _unitPositionBySongIndex[note.unitIndex] ?? -1,
        ),
      );
      (_noteIndicesByMidi[note.midi] ??= <int>[]).add(index);
      if (index == 0 || note.startMs > lastStart) lastStart = note.startMs;
    }

    _units = unitStates;
    _notes = noteStates;
    _lastNoteStartMs = lastStart;
    _notesView = UnmodifiableListView<PracticeNoteState>(_notes);
    _unitsView = UnmodifiableListView<PracticeUnitState>(_units);
    _unitLeadMs = <int>[
      for (var i = 0; i < _units.length; i++) _computeLeadMs(i),
    ];
    _currentTimeMs = 0;
  }

  int _computeLeadMs(int unitIndex) {
    final base = config.effectiveLeadMs;
    if (unitIndex < 0 || unitIndex + 1 >= _units.length) return base;
    final gap = _units[unitIndex + 1].startMs - _units[unitIndex].startMs;
    return math.min(base, math.max(_minAutoLeadMs, gap - _autoLeadGapMarginMs));
  }

  /// Misses every pending note overdue at [timeMs] and cascades to its unit.
  List<PracticeFeedback> _expireAt(int timeMs) {
    final feedbacks = <PracticeFeedback>[];
    for (final unit in _units) {
      if (unit.resolved) continue;
      int? triggerTimeMs;
      for (final noteIndex in unit.noteIndices) {
        final note = _notes[noteIndex];
        if (note.judgment != null) continue;
        final deadline = note.startMs + goodWindowMs;
        if (timeMs > deadline &&
            (triggerTimeMs == null || deadline < triggerTimeMs)) {
          triggerTimeMs = deadline;
        }
      }
      if (triggerTimeMs != null) {
        feedbacks.addAll(_missUnit(unit, triggerTimeMs));
      }
    }
    return feedbacks;
  }

  /// Finalizes [unit] as Miss at [timeMs]: every still-pending note becomes
  /// Miss; notes already judged Great/Good keep their judgment and their
  /// feedback. Already-resolved units are left untouched.
  List<PracticeFeedback> _missUnit(PracticeUnitState unit, int timeMs) {
    final feedbacks = <PracticeFeedback>[];
    if (unit.resolved) return feedbacks;
    unit.judgment = PracticeJudgment.miss;
    unit.finalizedAtMs = timeMs;
    var finalizationReported = false;
    for (final noteIndex in unit.noteIndices) {
      final note = _notes[noteIndex];
      if (note.judgment != null) continue;
      note.judgment = PracticeJudgment.miss;
      note.judgedAtMs = timeMs;
      feedbacks.add(
        PracticeFeedback(
          timeMs: timeMs,
          midi: note.midi,
          unitIndex: unit.unitIndex,
          judgment: PracticeJudgment.miss,
          unitFinalized: !finalizationReported,
          unitJudgment: finalizationReported ? null : PracticeJudgment.miss,
        ),
      );
      finalizationReported = true;
    }
    return feedbacks;
  }

  PracticePressResult _judgeNote(
    PracticeNoteState note,
    PracticeJudgment judgment,
    int timeMs,
    List<PracticeFeedback> feedbacks,
  ) {
    final unit = _units[note.unitIndex];
    note.judgment = judgment;
    note.judgedAtMs = timeMs;
    var unitFinalized = false;
    PracticeJudgment? unitJudgment;
    if (_allNotesJudged(unit)) {
      final worst = _worstJudgment(unit);
      unit.judgment = worst;
      unit.finalizedAtMs = timeMs;
      unitFinalized = true;
      unitJudgment = worst;
    }
    feedbacks.add(
      PracticeFeedback(
        timeMs: timeMs,
        midi: note.midi,
        unitIndex: unit.unitIndex,
        judgment: judgment,
        unitFinalized: unitFinalized,
        unitJudgment: unitJudgment,
      ),
    );
    return PracticePressResult(
      disposition: PracticePressDisposition.judged,
      feedbacks: feedbacks,
    );
  }

  bool _allNotesJudged(PracticeUnitState unit) {
    for (final noteIndex in unit.noteIndices) {
      if (_notes[noteIndex].judgment == null) return false;
    }
    return true;
  }

  PracticeJudgment _worstJudgment(PracticeUnitState unit) {
    var worst = PracticeJudgment.great;
    for (final noteIndex in unit.noteIndices) {
      final judgment = _notes[noteIndex].judgment;
      if (judgment == PracticeJudgment.miss) return PracticeJudgment.miss;
      if (judgment == PracticeJudgment.good) worst = PracticeJudgment.good;
    }
    return worst;
  }

  PracticeNoteState? _findCandidate(int midi, int timeMs) {
    final candidates = _noteIndicesByMidi[midi];
    if (candidates == null) return null;
    PracticeNoteState? best;
    var bestAbsDelta = 0;
    for (final noteIndex in candidates) {
      final note = _notes[noteIndex];
      if (note.judgment != null) continue;
      final unitPosition = note.unitIndex;
      if (unitPosition < 0 || _units[unitPosition].resolved) continue;
      final absDelta = (timeMs - note.startMs).abs();
      if (best == null ||
          absDelta < bestAbsDelta ||
          (absDelta == bestAbsDelta && note.startMs < best.startMs)) {
        best = note;
        bestAbsDelta = absDelta;
      }
    }
    return best;
  }

  PracticeUnitState? _nearestActiveUnit(int timeMs) {
    PracticeUnitState? best;
    var bestDistance = 0;
    for (final unit in _units) {
      if (unit.resolved) continue;
      final start = unit.startMs;
      if (timeMs < start - leadMsForUnit(unit.unitIndex)) continue;
      if (timeMs > start + goodWindowMs) continue;
      final distance = (timeMs - start).abs();
      if (best == null ||
          distance < bestDistance ||
          (distance == bestDistance && start < best.startMs)) {
        best = unit;
        bestDistance = distance;
      }
    }
    return best;
  }
}
