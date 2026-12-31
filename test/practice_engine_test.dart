import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:piano_app/practice/practice_engine.dart';
import 'package:piano_app/song/song.dart';

/// Builds a song from unit specs. Every note of a unit shares the unit start;
/// [durationMs] is a lower bound for [Song.durationMs] (the last note end is
/// used when it is later).
Song buildSong(
  List<({int startMs, List<int> midis})> units, {
  int durationMs = 0,
  int noteDurationMs = 200,
}) {
  final notes = <SongNote>[];
  final songUnits = <SongUnit>[];
  var minMidi = 0;
  var maxMidi = 0;
  for (var unitPosition = 0; unitPosition < units.length; unitPosition++) {
    final spec = units[unitPosition];
    final noteIndices = <int>[];
    for (final midi in spec.midis) {
      noteIndices.add(notes.length);
      notes.add(
        SongNote(
          midi: midi,
          startMs: spec.startMs,
          durationMs: noteDurationMs,
          velocity: 80,
          unitIndex: unitPosition,
          measure: 1,
        ),
      );
      if (notes.length == 1) {
        minMidi = midi;
        maxMidi = midi;
      } else {
        if (midi < minMidi) minMidi = midi;
        if (midi > maxMidi) maxMidi = midi;
      }
    }
    songUnits.add(
      SongUnit(
        index: unitPosition,
        startMs: spec.startMs,
        noteIndices: noteIndices,
      ),
    );
  }
  var lastEnd = 0;
  for (final note in notes) {
    if (note.endMs > lastEnd) lastEnd = note.endMs;
  }
  return Song(
    id: 'test-song',
    title: 'Test Song',
    sourceFileName: 'test.mid',
    format: 'midi',
    bpm: 120,
    timeSignatureNumerator: 4,
    timeSignatureDenominator: 4,
    durationMs: math.max(durationMs, lastEnd),
    notes: notes,
    units: songUnits,
    minMidi: minMidi,
    maxMidi: maxMidi,
  );
}

/// Engine with the standard preset over a single note at [startMs].
PracticeEngine oneNote({
  int startMs = 1000,
  int midi = 60,
  PracticeDifficulty difficulty = PracticeDifficulty.standard,
}) {
  return PracticeEngine(
    song: buildSong([
      (startMs: startMs, midis: [midi]),
    ]),
    config: PracticeConfig(difficulty: difficulty),
  );
}

void main() {
  group('difficulty presets and config overrides', () {
    test('presets use the agreed windows and lead', () {
      expect(PracticeDifficulty.easy.greatWindowMs, 60);
      expect(PracticeDifficulty.easy.goodWindowMs, 160);
      expect(PracticeDifficulty.easy.leadMs, 1200);
      expect(PracticeDifficulty.standard.greatWindowMs, 40);
      expect(PracticeDifficulty.standard.goodWindowMs, 120);
      expect(PracticeDifficulty.standard.leadMs, 800);
      expect(PracticeDifficulty.strict.greatWindowMs, 25);
      expect(PracticeDifficulty.strict.goodWindowMs, 90);
      expect(PracticeDifficulty.strict.leadMs, 500);

      final song = buildSong([
        (startMs: 1000, midis: [60]),
      ]);
      for (final difficulty in PracticeDifficulty.values) {
        final engine = PracticeEngine(
          song: song,
          config: PracticeConfig(difficulty: difficulty),
        );
        expect(engine.greatWindowMs, difficulty.greatWindowMs);
        expect(engine.goodWindowMs, difficulty.goodWindowMs);
        expect(engine.leadMsForUnit(0), difficulty.leadMs);
      }

      const defaults = PracticeConfig();
      expect(defaults.difficulty, PracticeDifficulty.standard);
      expect(defaults.effectiveGreatWindowMs, 40);
      expect(defaults.effectiveGoodWindowMs, 120);
      expect(defaults.effectiveLeadMs, 800);
    });

    test('nullable overrides replace preset values one by one', () {
      const config = PracticeConfig(
        difficulty: PracticeDifficulty.strict,
        leadMs: 640,
        greatWindowMs: 50,
        goodWindowMs: 100,
      );
      expect(config.effectiveLeadMs, 640);
      expect(config.effectiveGreatWindowMs, 50);
      expect(config.effectiveGoodWindowMs, 100);

      final engine = PracticeEngine(
        song: buildSong([
          (startMs: 1000, midis: [60]),
        ]),
        config: config,
      );
      expect(engine.greatWindowMs, 50);
      expect(engine.goodWindowMs, 100);
      expect(engine.leadMsForUnit(0), 640);
      // 41ms early is inside the overridden great window (strict's 25 would
      // have judged Good).
      final result = engine.press(60, 959);
      expect(result.feedbacks.single.judgment, PracticeJudgment.great);

      const partial = PracticeConfig(
        difficulty: PracticeDifficulty.easy,
        goodWindowMs: 200,
      );
      expect(partial.effectiveGreatWindowMs, 60);
      expect(partial.effectiveGoodWindowMs, 200);
      expect(partial.effectiveLeadMs, 1200);
    });

    test('overridden windows drive judgment, expiry and the invalid zone', () {
      final onEdge = PracticeEngine(
        song: buildSong([
          (startMs: 1000, midis: [60]),
        ]),
        config: const PracticeConfig(goodWindowMs: 200),
      );
      expect(onEdge.goodWindowMs, 200);
      expect(
        onEdge.press(60, 1200).feedbacks.single.judgment,
        PracticeJudgment.good,
      );

      // 200ms early is inside the overridden good window -> Good, not invalid.
      final early = PracticeEngine(
        song: buildSong([
          (startMs: 1000, midis: [60]),
        ]),
        config: const PracticeConfig(goodWindowMs: 200),
      );
      expect(
        early.press(60, 800).feedbacks.single.judgment,
        PracticeJudgment.good,
      );

      // The expiry deadline moves with the override too.
      final expiring = PracticeEngine(
        song: buildSong([
          (startMs: 1000, midis: [60]),
        ]),
        config: const PracticeConfig(goodWindowMs: 200),
      );
      expect(expiring.advanceTo(1200), isEmpty);
      final missed = expiring.advanceTo(1201);
      expect(missed.single.judgment, PracticeJudgment.miss);
      expect(missed.single.timeMs, 1200);
    });
  });

  group('auto lead', () {
    Song leadSong() => buildSong([
      (startMs: 0, midis: [60]),
      (startMs: 600, midis: [62]),
      (startMs: 1200, midis: [64]),
      (startMs: 1500, midis: [65]),
      (startMs: 2300, midis: [67]),
    ]);

    test(
      'standard lead is min(base, max(300, gap - 50)); last unit uses base',
      () {
        final engine = PracticeEngine(
          song: leadSong(),
          config: const PracticeConfig(),
        );
        // gaps: 600, 600, 300, 800; base 800
        expect(
          [for (var i = 0; i < 5; i++) engine.leadMsForUnit(i)],
          [550, 550, 300, 750, 800],
        );
        expect(engine.leadMsForUnit(-1), 800);
        expect(engine.leadMsForUnit(5), 800);
      },
    );

    test('standard with a 600ms gap gives a 550ms lead', () {
      final engine = PracticeEngine(
        song: buildSong([
          (startMs: 0, midis: [60]),
          (startMs: 600, midis: [62]),
        ]),
        config: const PracticeConfig(),
      );
      expect(engine.leadMsForUnit(0), 550);
      expect(engine.leadMsForUnit(1), 800);
    });

    test('easy and strict clamp the same formula to their own base lead', () {
      final easy = PracticeEngine(
        song: leadSong(),
        config: const PracticeConfig(difficulty: PracticeDifficulty.easy),
      );
      expect(
        [for (var i = 0; i < 5; i++) easy.leadMsForUnit(i)],
        [550, 550, 300, 750, 1200],
      );
      final strict = PracticeEngine(
        song: leadSong(),
        config: const PracticeConfig(difficulty: PracticeDifficulty.strict),
      );
      expect(
        [for (var i = 0; i < 5; i++) strict.leadMsForUnit(i)],
        [500, 500, 300, 500, 500],
      );
    });

    test('a lead override is used as the base', () {
      final engine = PracticeEngine(
        song: leadSong(),
        config: const PracticeConfig(leadMs: 700),
      );
      expect(
        [for (var i = 0; i < 5; i++) engine.leadMsForUnit(i)],
        [550, 550, 300, 700, 700],
      );
    });

    test('gap exactly 300 yields the 300ms floor, gap 351 starts to grow', () {
      final floor = PracticeEngine(
        song: buildSong([
          (startMs: 0, midis: [60]),
          (startMs: 300, midis: [62]),
        ]),
        config: const PracticeConfig(),
      );
      expect(floor.leadMsForUnit(0), 300);
      final growing = PracticeEngine(
        song: buildSong([
          (startMs: 0, midis: [60]),
          (startMs: 351, midis: [62]),
        ]),
        config: const PracticeConfig(),
      );
      expect(growing.leadMsForUnit(0), 301);
    });
  });

  group('single note timing', () {
    test('press within the great window scores Great on both sides and at the boundary', () {
      for (final time in [960, 1000, 1040]) {
        final engine = oneNote();
        final result = engine.press(60, time);
        expect(
          result.disposition,
          PracticePressDisposition.judged,
          reason: 't=$time',
        );
        expect(result.feedbacks, hasLength(1), reason: 't=$time');
        final feedback = result.feedbacks.single;
        expect(feedback.timeMs, time);
        expect(feedback.midi, 60);
        expect(feedback.unitIndex, 0);
        expect(feedback.judgment, PracticeJudgment.great);
        expect(feedback.unitFinalized, isTrue);
        expect(feedback.unitJudgment, PracticeJudgment.great);

        final note = engine.notes.single;
        expect(note.judgment, PracticeJudgment.great);
        expect(note.judgedAtMs, time);
        final unit = engine.units.single;
        expect(unit.judgment, PracticeJudgment.great);
        expect(unit.finalizedAtMs, time);
        expect(unit.resolved, isTrue);
        expect(engine.greatCount, 1);
        expect(engine.goodCount, 0);
        expect(engine.missCount, 0);
        expect(engine.resolvedUnits, 1);
        expect(engine.score, 100.0);
      }
    });

    test(
      'press inside the good window but outside the great window scores Good',
      () {
        for (final time in [880, 959, 1041, 1120]) {
          final engine = oneNote();
          final feedback = engine.press(60, time).feedbacks.single;
          expect(feedback.judgment, PracticeJudgment.good, reason: 't=$time');
          expect(feedback.unitFinalized, isTrue);
          expect(feedback.unitJudgment, PracticeJudgment.good);
          expect(engine.goodCount, 1);
          expect(engine.greatCount, 0);
          expect(engine.score, 70.0);
        }
      },
    );

    test('advanceTo misses a note only once its good window has closed', () {
      final engine = oneNote();
      expect(engine.advanceTo(1120), isEmpty);
      expect(engine.notes.single.judgment, isNull);
      expect(engine.units.single.resolved, isFalse);
      expect(engine.currentTimeMs, 1120);

      final feedbacks = engine.advanceTo(1121);
      expect(feedbacks, hasLength(1));
      final feedback = feedbacks.single;
      expect(feedback.judgment, PracticeJudgment.miss);
      expect(feedback.timeMs, 1120);
      expect(feedback.unitIndex, 0);
      expect(feedback.midi, 60);
      expect(feedback.unitFinalized, isTrue);
      expect(feedback.unitJudgment, PracticeJudgment.miss);
      expect(engine.notes.single.judgment, PracticeJudgment.miss);
      expect(engine.notes.single.judgedAtMs, 1120);
      expect(engine.units.single.finalizedAtMs, 1120);
      expect(engine.missCount, 1);
      expect(engine.greatCount + engine.goodCount, 0);
      expect(engine.score, 0.0);

      expect(
        engine.advanceTo(5000),
        isEmpty,
        reason: 'a unit is judged and reported exactly once',
      );
      expect(engine.missCount, 1);
    });

    test(
      'a late press is resolved by expiry first and does not double count',
      () {
        final engine = oneNote();
        final result = engine.press(60, 1121);
        expect(result.disposition, PracticePressDisposition.ignored);
        expect(result.feedbacks, hasLength(1));
        expect(result.feedbacks.single.judgment, PracticeJudgment.miss);
        expect(result.feedbacks.single.timeMs, 1120);
        expect(engine.missCount, 1);
        expect(engine.missCount + engine.goodCount + engine.greatCount, 1);
      },
    );

    test(
      'an early press within 250ms is invalid: no state change, no feedback',
      () {
        for (final time in [751, 800, 850, 879]) {
          final engine = oneNote();
          final result = engine.press(60, time);
          expect(
            result.disposition,
            PracticePressDisposition.invalid,
            reason: 't=$time',
          );
          expect(result.feedbacks, isEmpty, reason: 't=$time');
          expect(engine.notes.single.judgment, isNull, reason: 't=$time');
          expect(engine.units.single.resolved, isFalse, reason: 't=$time');
          expect(
            engine.greatCount + engine.goodCount + engine.missCount,
            0,
            reason: 't=$time',
          );
          expect(engine.score, 0.0);

          // The note is still judged normally when the key is pressed on time.
          final onTime = engine.press(60, 1000);
          expect(onTime.disposition, PracticePressDisposition.judged);
          expect(onTime.feedbacks.single.judgment, PracticeJudgment.great);
          expect(engine.score, 100.0);
        }
      },
    );

    test('an early press 250ms or more before the note is a Miss', () {
      for (final time in [750, 749, 700]) {
        final engine = oneNote();
        final result = engine.press(60, time);
        expect(
          result.disposition,
          PracticePressDisposition.judged,
          reason: 't=$time',
        );
        expect(result.feedbacks, hasLength(1), reason: 't=$time');
        final feedback = result.feedbacks.single;
        expect(feedback.judgment, PracticeJudgment.miss);
        expect(feedback.timeMs, time);
        expect(feedback.midi, 60);
        expect(feedback.unitFinalized, isTrue);
        expect(feedback.unitJudgment, PracticeJudgment.miss);
        expect(engine.notes.single.judgment, PracticeJudgment.miss);
        expect(engine.notes.single.judgedAtMs, time);
        expect(engine.units.single.finalizedAtMs, time);
        expect(engine.missCount, 1);
        expect(engine.score, 0.0);
      }
    });

    test(
      'the 250ms early-miss threshold is independent of the good window',
      () {
        final engine = oneNote(
          difficulty: PracticeDifficulty.strict,
        ); // good 90
        final early = engine.press(60, 760); // 240ms early
        expect(early.disposition, PracticePressDisposition.invalid);
        expect(early.feedbacks, isEmpty);
        expect(engine.notes.single.judgment, isNull);

        final tooEarly = engine.press(60, 740); // 260ms early
        expect(tooEarly.disposition, PracticePressDisposition.judged);
        expect(tooEarly.feedbacks.single.judgment, PracticeJudgment.miss);
        expect(engine.missCount, 1);
      },
    );

    test('a wrong midi for a pending note does not count as pressing it', () {
      final engine = oneNote();
      // Before the unit's active window opens (lead 800 -> active from 200ms).
      final result = engine.press(61, 150);
      expect(result.disposition, PracticePressDisposition.ignored);
      expect(result.feedbacks, isEmpty);
      expect(engine.notes.single.judgment, isNull);
      expect(
        engine.press(60, 1000).feedbacks.single.judgment,
        PracticeJudgment.great,
      );
    });
  });

  group('wrong note', () {
    Song twoNotes() => buildSong([
      (startMs: 1000, midis: [60]),
      (startMs: 2000, midis: [64]),
    ]);

    test(
      'a wrong key while a unit is active fails the nearest active unit',
      () {
        final engine = PracticeEngine(
          song: twoNotes(),
          config: const PracticeConfig(),
        );
        final result = engine.press(62, 1000);
        expect(result.disposition, PracticePressDisposition.judged);
        expect(result.feedbacks, hasLength(1));
        final feedback = result.feedbacks.single;
        expect(feedback.judgment, PracticeJudgment.miss);
        expect(feedback.midi, 60);
        expect(feedback.unitIndex, 0);
        expect(feedback.timeMs, 1000);
        expect(feedback.unitFinalized, isTrue);
        expect(feedback.unitJudgment, PracticeJudgment.miss);
        expect(engine.notes[0].judgment, PracticeJudgment.miss);
        expect(engine.notes[1].judgment, isNull);
        expect(engine.units[0].resolved, isTrue);
        expect(engine.units[1].resolved, isFalse);
        expect(engine.missCount, 1);

        final onTime = engine.press(64, 2000);
        expect(onTime.feedbacks.single.judgment, PracticeJudgment.great);
        expect(engine.greatCount, 1);
        expect(engine.missCount, 1);
        expect(engine.score, 50.0);
        expect(engine.resolvedUnits, 2);
      },
    );

    test('a wrong key with no active unit is ignored', () {
      final engine = PracticeEngine(
        song: twoNotes(),
        config: const PracticeConfig(),
      );
      // Unit 0 lead 800 -> active from 200ms; unit 1 lead 800 -> from 1200ms.
      final result = engine.press(62, 100);
      expect(result.disposition, PracticePressDisposition.ignored);
      expect(result.feedbacks, isEmpty);
      expect(engine.notes.every((note) => note.judgment == null), isTrue);
      expect(engine.units.every((unit) => !unit.resolved), isTrue);
      expect(engine.score, 0.0);
    });

    test(
      'expiry feedbacks come back even when the press itself is ignored',
      () {
        final engine = PracticeEngine(
          song: buildSong([
            (startMs: 1000, midis: [60]),
            (startMs: 3000, midis: [64]),
          ]),
          config: const PracticeConfig(),
        );
        // Unit 0 active [200, 1120], unit 1 active [2200, 3120]: nothing active
        // at 1500, but unit 0 expired at 1120.
        final result = engine.press(62, 1500);
        expect(result.disposition, PracticePressDisposition.ignored);
        expect(result.feedbacks, hasLength(1));
        expect(result.feedbacks.single.judgment, PracticeJudgment.miss);
        expect(result.feedbacks.single.unitIndex, 0);
        expect(result.feedbacks.single.timeMs, 1120);
        expect(engine.units[0].resolved, isTrue);
        expect(engine.units[1].resolved, isFalse);
      },
    );

    test(
      'an active unit is only failed by a key that matches no pending note',
      () {
        // Two overlapping units: 60 in unit 0 and 64 in unit 1, both at 1000ms.
        final engine = PracticeEngine(
          song: buildSong([
            (startMs: 1000, midis: [60]),
            (startMs: 1000, midis: [64]),
          ]),
          config: const PracticeConfig(),
        );
        // 64 matches the pending note of unit 1, so it is judged Great instead
        // of failing the active unit 0 as a wrong note.
        final result = engine.press(64, 1040);
        expect(result.disposition, PracticePressDisposition.judged);
        expect(result.feedbacks.single.midi, 64);
        expect(result.feedbacks.single.judgment, PracticeJudgment.great);
        expect(result.feedbacks.single.unitIndex, 1);
        expect(engine.units[0].resolved, isFalse);
        expect(engine.units[1].resolved, isTrue);
        expect(engine.greatCount, 1);
        expect(engine.missCount, 0);
      },
    );

    test('ties between active units go to the earlier unit', () {
      // gap 200 -> unit 0 lead 300, unit 1 lead 800; both active at t=1100.
      final engine = PracticeEngine(
        song: buildSong([
          (startMs: 1000, midis: [60]),
          (startMs: 1200, midis: [64]),
        ]),
        config: const PracticeConfig(),
      );
      expect(engine.leadMsForUnit(0), 300);
      final result = engine.press(62, 1100);
      expect(result.feedbacks, hasLength(1));
      expect(result.feedbacks.single.unitIndex, 0);
      expect(result.feedbacks.single.midi, 60);
      expect(engine.units[0].resolved, isTrue);
      expect(engine.units[1].resolved, isFalse);
    });

    test('expiry and the wrong note can both hit in one press', () {
      final engine = PracticeEngine(
        song: buildSong([
          (startMs: 1000, midis: [60]),
          (startMs: 1200, midis: [64]),
        ]),
        config: const PracticeConfig(),
      );
      final result = engine.press(62, 1150);
      expect(result.disposition, PracticePressDisposition.judged);
      expect(result.feedbacks, hasLength(2));
      expect(result.feedbacks[0].unitIndex, 0);
      expect(
        result.feedbacks[0].timeMs,
        1120,
        reason: 'unit 0 expired before the press',
      );
      expect(result.feedbacks[1].unitIndex, 1);
      expect(
        result.feedbacks[1].timeMs,
        1150,
        reason: 'the wrong note happens at the press time',
      );
      expect(result.feedbacks[1].unitFinalized, isTrue);
      expect(engine.missCount, 2);
    });
  });

  group('chords', () {
    Song chordSong() => buildSong([
      (startMs: 1000, midis: [60, 64, 67]),
    ]);

    test(
      'chord notes are judged individually and the unit takes the worst note',
      () {
        final engine = PracticeEngine(
          song: chordSong(),
          config: const PracticeConfig(),
        );
        expect(engine.totalUnits, 1);
        expect(engine.units.single.isChord, isTrue);

        final first = engine.press(60, 1000);
        expect(first.disposition, PracticePressDisposition.judged);
        expect(first.feedbacks.single.judgment, PracticeJudgment.great);
        expect(first.feedbacks.single.unitFinalized, isFalse);
        expect(first.feedbacks.single.unitJudgment, isNull);
        expect(engine.units.single.resolved, isFalse);
        expect(engine.greatCount, 0);

        final second = engine.press(64, 1040);
        expect(second.feedbacks.single.judgment, PracticeJudgment.great);
        expect(second.feedbacks.single.unitFinalized, isFalse);
        expect(engine.units.single.resolved, isFalse);

        final third = engine.press(67, 1100);
        final feedback = third.feedbacks.single;
        expect(feedback.judgment, PracticeJudgment.good);
        expect(feedback.midi, 67);
        expect(feedback.unitFinalized, isTrue);
        expect(feedback.unitJudgment, PracticeJudgment.good);

        expect(engine.units.single.judgment, PracticeJudgment.good);
        expect(engine.units.single.finalizedAtMs, 1100);
        expect(engine.notes.map((note) => note.judgment).toList(), [
          PracticeJudgment.great,
          PracticeJudgment.great,
          PracticeJudgment.good,
        ]);
        expect(engine.greatCount, 0, reason: 'counts are per unit');
        expect(engine.goodCount, 1);
        expect(engine.missCount, 0);
        expect(engine.resolvedUnits, 1);
        expect(engine.score, 70.0);
      },
    );

    test('a missed note makes the whole chord Miss and marks the remaining pending notes', () {
      final engine = PracticeEngine(
        song: chordSong(),
        config: const PracticeConfig(),
      );
      final first = engine.press(60, 1000);
      expect(first.feedbacks.single.judgment, PracticeJudgment.great);

      final missed = engine.advanceTo(1121);
      expect(
        missed,
        hasLength(2),
        reason: 'the two pending notes are reported at once',
      );
      expect(missed[0].midi, 64);
      expect(missed[0].judgment, PracticeJudgment.miss);
      expect(missed[0].timeMs, 1120);
      expect(missed[0].unitFinalized, isTrue);
      expect(missed[0].unitJudgment, PracticeJudgment.miss);
      expect(missed[1].midi, 67);
      expect(missed[1].judgment, PracticeJudgment.miss);
      expect(missed[1].timeMs, 1120);
      expect(missed[1].unitFinalized, isFalse);
      expect(missed[1].unitJudgment, isNull);

      expect(
        engine.notes[0].judgment,
        PracticeJudgment.great,
        reason: 'already judged notes keep their judgment',
      );
      expect(engine.notes[0].judgedAtMs, 1000);
      expect(engine.notes[1].judgment, PracticeJudgment.miss);
      expect(engine.notes[2].judgment, PracticeJudgment.miss);
      expect(engine.units.single.judgment, PracticeJudgment.miss);
      expect(engine.units.single.finalizedAtMs, 1120);
      expect(engine.greatCount, 0);
      expect(engine.missCount, 1);
      expect(engine.score, 0.0);
      expect(engine.advanceTo(2000), isEmpty);
    });

    test('a note judged Miss early drags the whole chord down immediately', () {
      final engine = PracticeEngine(
        song: buildSong([
          (startMs: 1000, midis: [60, 64]),
        ]),
        config: const PracticeConfig(),
      );
      final result = engine.press(64, 700); // 300ms early
      expect(result.disposition, PracticePressDisposition.judged);
      expect(result.feedbacks, hasLength(2));
      expect(result.feedbacks[0].midi, 60);
      expect(result.feedbacks[0].unitFinalized, isTrue);
      expect(result.feedbacks[0].unitJudgment, PracticeJudgment.miss);
      expect(result.feedbacks[1].midi, 64);
      expect(result.feedbacks[1].unitFinalized, isFalse);
      expect(
        result.feedbacks.every(
          (feedback) =>
              feedback.judgment == PracticeJudgment.miss &&
              feedback.timeMs == 700,
        ),
        isTrue,
      );
      expect(engine.notes[0].judgment, PracticeJudgment.miss);
      expect(engine.notes[0].judgedAtMs, 700);
      expect(engine.notes[1].judgment, PracticeJudgment.miss);
      expect(engine.units.single.judgment, PracticeJudgment.miss);
      expect(engine.missCount, 1);
      expect(engine.score, 0.0);
    });

    test(
      're-pressing a judged chord note is a wrong note for the pending notes',
      () {
        final engine = PracticeEngine(
          song: buildSong([
            (startMs: 1000, midis: [60, 64]),
          ]),
          config: const PracticeConfig(),
        );
        final first = engine.press(60, 1000);
        expect(first.feedbacks.single.unitFinalized, isFalse);

        final repeat = engine.press(60, 1005);
        expect(repeat.disposition, PracticePressDisposition.judged);
        expect(repeat.feedbacks, hasLength(1));
        expect(repeat.feedbacks.single.midi, 64);
        expect(repeat.feedbacks.single.judgment, PracticeJudgment.miss);
        expect(repeat.feedbacks.single.unitFinalized, isTrue);
        expect(repeat.feedbacks.single.unitJudgment, PracticeJudgment.miss);
        expect(repeat.feedbacks.single.timeMs, 1005);
        expect(engine.notes[0].judgment, PracticeJudgment.great);
        expect(engine.notes[0].judgedAtMs, 1000);
        expect(engine.units.single.judgment, PracticeJudgment.miss);
        expect(engine.greatCount, 0);
        expect(engine.missCount, 1);
        expect(engine.score, 0.0);
      },
    );

    test('a chord judged entirely Great scores as one Great unit', () {
      final engine = PracticeEngine(
        song: buildSong([
          (startMs: 1000, midis: [60, 64, 67]),
        ]),
        config: const PracticeConfig(),
      );
      engine.press(60, 1000);
      engine.press(64, 1000);
      final last = engine.press(67, 1000);
      expect(last.feedbacks.single.unitFinalized, isTrue);
      expect(last.feedbacks.single.unitJudgment, PracticeJudgment.great);
      expect(engine.greatCount, 1);
      expect(engine.resolvedUnits, 1);
      expect(engine.score, 100.0);
    });
  });

  group('scoring and counts', () {
    test('counts are per unit, not per note', () {
      final song = buildSong([
        (startMs: 1000, midis: [60, 64, 67]),
        (startMs: 2000, midis: [72]),
      ]);
      final engine = PracticeEngine(song: song, config: const PracticeConfig());
      expect(engine.totalUnits, 2);
      expect(engine.unitBaseScore, 50.0);
      expect(engine.score, 0.0);

      for (final midi in [60, 64, 67]) {
        final result = engine.press(midi, 1000);
        expect(result.feedbacks.single.judgment, PracticeJudgment.great);
      }
      expect(
        engine.greatCount,
        1,
        reason: 'three great notes = one great unit',
      );
      expect(engine.resolvedUnits, 1);
      expect(engine.score, 50.0);

      final last = engine.press(72, 2000);
      expect(last.feedbacks.single.unitFinalized, isTrue);
      expect(engine.greatCount, 2);
      expect(engine.goodCount, 0);
      expect(engine.missCount, 0);
      expect(engine.resolvedUnits, 2);
      expect(engine.score, 100.0);
    });

    test('a perfect run scores exactly 100', () {
      final song = buildSong([
        (startMs: 1000, midis: [60]),
        (startMs: 2000, midis: [62, 65, 69]),
        (startMs: 3000, midis: [64]),
        (startMs: 4000, midis: [67, 71]),
      ]);
      final engine = PracticeEngine(song: song, config: const PracticeConfig());
      expect(engine.unitBaseScore, 25.0);
      engine.press(60, 1000);
      engine.press(62, 2000);
      engine.press(65, 2000);
      engine.press(69, 2000);
      engine.press(64, 3000);
      engine.press(67, 4000);
      engine.press(71, 4000);
      expect(engine.resolvedUnits, 4);
      expect(engine.greatCount, 4);
      expect(engine.goodCount, 0);
      expect(engine.missCount, 0);
      expect(engine.score, 100.0);
      expect(engine.isFinished, isFalse);
    });

    test('Great is 1.0, Good is 0.7 and Miss is 0 of the unit base score', () {
      final song = buildSong([
        (startMs: 1000, midis: [60, 64, 67]),
        (startMs: 2000, midis: [70]),
        (startMs: 3000, midis: [72]),
      ]);
      final engine = PracticeEngine(song: song, config: const PracticeConfig());
      // Unit 0: chord played entirely Great -> unit Great.
      engine.press(60, 1000);
      engine.press(64, 1000);
      engine.press(67, 1000);
      // Unit 1: Good (80ms late).
      final good = engine.press(70, 2080);
      expect(good.feedbacks.single.judgment, PracticeJudgment.good);
      // Unit 2: expires.
      final missed = engine.advanceTo(3300);
      expect(missed, hasLength(1));
      expect(missed.single.unitIndex, 2);
      expect(missed.single.timeMs, 3120);

      expect(engine.greatCount, 1);
      expect(engine.goodCount, 1);
      expect(engine.missCount, 1);
      expect(engine.resolvedUnits, 3);
      expect(engine.unitBaseScore, closeTo(100 / 3, 1e-9));
      expect(engine.score, closeTo(100 * 17 / 30, 1e-9));
    });

    test('two Great units and one Good unit score exactly 90', () {
      final song = buildSong([
        (startMs: 1000, midis: [60]),
        (startMs: 2000, midis: [62]),
        (startMs: 3000, midis: [64]),
      ]);
      final engine = PracticeEngine(song: song, config: const PracticeConfig());
      engine.press(60, 1000);
      engine.press(62, 2000);
      final good = engine.press(64, 3080);
      expect(good.feedbacks.single.judgment, PracticeJudgment.good);
      expect(engine.score, 90.0);
    });

    test('only resolved units contribute to the score', () {
      final song = buildSong([
        (startMs: 1000, midis: [60]),
        (startMs: 2000, midis: [62, 64]),
        (startMs: 3000, midis: [66]),
      ]);
      final engine = PracticeEngine(song: song, config: const PracticeConfig());
      engine.press(60, 1000);
      expect(engine.score, closeTo(100 / 3, 1e-9));
      expect(engine.resolvedUnits, 1);
      expect(engine.totalUnits, 3);
      expect(engine.greatCount, 1);
      expect(
        engine.greatCount + engine.goodCount + engine.missCount,
        engine.resolvedUnits,
      );
    });
  });

  group('press selection', () {
    test('the nearest pending note with the same midi is judged first', () {
      final song = buildSong([
        (startMs: 1000, midis: [60]),
        (startMs: 1080, midis: [60]),
        (startMs: 1200, midis: [60]),
      ]);
      final engine = PracticeEngine(song: song, config: const PracticeConfig());
      final result = engine.press(60, 1070);
      expect(result.disposition, PracticePressDisposition.judged);
      expect(
        result.feedbacks.single.unitIndex,
        1,
        reason: '10ms beats 70ms and 130ms',
      );
      expect(result.feedbacks.single.judgment, PracticeJudgment.great);
      expect(engine.notes[0].judgment, isNull);
      expect(engine.notes[1].judgment, PracticeJudgment.great);
      expect(engine.notes[2].judgment, isNull);
      expect(engine.greatCount, 1);
      expect(engine.resolvedUnits, 1);
    });

    test('ties on the absolute delta go to the earlier note', () {
      final song = buildSong([
        (startMs: 1000, midis: [60]),
        (startMs: 1040, midis: [60]),
      ]);
      final engine = PracticeEngine(song: song, config: const PracticeConfig());
      final tie = engine.press(60, 1020);
      expect(tie.feedbacks.single.unitIndex, 0);
      expect(tie.feedbacks.single.judgment, PracticeJudgment.great);
      expect(engine.notes[0].judgment, PracticeJudgment.great);
      expect(engine.notes[1].judgment, isNull);

      final second = engine.press(60, 1040);
      expect(second.feedbacks.single.unitIndex, 1);
      expect(second.feedbacks.single.judgment, PracticeJudgment.great);
      expect(engine.greatCount, 2);
      expect(engine.score, 100.0);
    });
  });

  group('repeat presses and resolved units', () {
    test('pressing the same key again does not judge or score twice', () {
      final engine = oneNote();
      final first = engine.press(60, 1000);
      expect(first.feedbacks, hasLength(1));
      expect(engine.score, 100.0);

      final second = engine.press(60, 1000);
      expect(second.disposition, PracticePressDisposition.ignored);
      expect(second.feedbacks, isEmpty);
      expect(engine.greatCount, 1);
      expect(engine.resolvedUnits, 1);
      expect(engine.score, 100.0);
      expect(engine.notes.single.judgment, PracticeJudgment.great);
      expect(engine.notes.single.judgedAtMs, 1000);

      final third = engine.press(60, 1020);
      expect(third.disposition, PracticePressDisposition.ignored);
      expect(third.feedbacks, isEmpty);
      expect(engine.greatCount, 1);
      expect(engine.score, 100.0);
    });

    test(
      'a resolved unit is never judged again by a press or by advanceTo',
      () {
        final engine = oneNote();
        engine.press(60, 1000);
        engine.advanceTo(1500);
        expect(engine.greatCount, 1);
        expect(engine.missCount, 0);
        expect(engine.units.single.judgment, PracticeJudgment.great);
        expect(engine.notes.single.judgment, PracticeJudgment.great);
        expect(engine.notes.single.judgedAtMs, 1000);
        expect(engine.score, 100.0);
      },
    );
  });

  group('advanceTo', () {
    test(
      'currentTimeMs never moves backwards; expiry feedback uses deadlines',
      () {
        final song = buildSong([
          (startMs: 1000, midis: [60]),
          (startMs: 2000, midis: [62]),
        ]);
        final engine = PracticeEngine(
          song: song,
          config: const PracticeConfig(),
        );
        expect(engine.advanceTo(500), isEmpty);
        expect(engine.currentTimeMs, 500);
        engine.advanceTo(400);
        expect(engine.currentTimeMs, 500, reason: 'time is monotonic');
        expect(engine.advanceTo(1120), isEmpty);

        final feedbacks = engine.advanceTo(5000);
        expect(feedbacks, hasLength(2));
        expect(feedbacks[0].midi, 60);
        expect(feedbacks[0].timeMs, 1120);
        expect(feedbacks[0].unitFinalized, isTrue);
        expect(feedbacks[1].midi, 62);
        expect(feedbacks[1].timeMs, 2120);
        expect(feedbacks[1].unitFinalized, isTrue);
        expect(engine.currentTimeMs, 5000);
        expect(engine.missCount, 2);
        expect(engine.score, 0.0);
        expect(engine.advanceTo(6000), isEmpty);
      },
    );
  });

  group('finish', () {
    test('finish time is max(duration, last note start + good) + 250', () {
      // Note duration 50ms: last note end 1050, last note deadline 1120.
      final short = PracticeEngine(
        song: buildSong([
          (startMs: 1000, midis: [60]),
        ], noteDurationMs: 50),
        config: const PracticeConfig(),
      );
      expect(short.finishTimeMs, 1370);
      short.advanceTo(1369);
      expect(short.isFinished, isFalse);
      short.advanceTo(1370);
      expect(short.isFinished, isTrue);
      expect(short.resolvedUnits, short.totalUnits);

      final long = PracticeEngine(
        song: buildSong([
          (startMs: 1000, midis: [60]),
        ], durationMs: 5000),
        config: const PracticeConfig(),
      );
      expect(
        long.finishTimeMs,
        5250,
        reason: 'duration dominates, the tail is still added',
      );
      long.advanceTo(5249);
      expect(long.isFinished, isFalse);
      expect(
        long.units.single.resolved,
        isTrue,
        reason: 'the note expired long before the end',
      );
      long.advanceTo(5250);
      expect(long.isFinished, isTrue);
    });

    test('advancing to the finish time resolves every unit', () {
      final song = buildSong([
        (startMs: 1000, midis: [60]),
        (startMs: 2000, midis: [62, 64]),
        (startMs: 3000, midis: [66]),
      ], durationMs: 4000);
      final engine = PracticeEngine(song: song, config: const PracticeConfig());
      engine.press(60, 1000);
      expect(engine.finishTimeMs, 4250);

      final feedbacks = engine.advanceTo(engine.finishTimeMs);
      expect(engine.isFinished, isTrue);
      expect(engine.resolvedUnits, 3);
      expect(engine.greatCount, 1);
      expect(engine.missCount, 2);
      expect(
        feedbacks,
        hasLength(3),
        reason: 'two notes of the chord + one single note',
      );
      expect(
        feedbacks.every(
          (feedback) => feedback.judgment == PracticeJudgment.miss,
        ),
        isTrue,
      );
      expect(engine.score, closeTo(100 / 3, 1e-9));

      final afterFinish = engine.press(66, engine.finishTimeMs);
      expect(afterFinish.disposition, PracticePressDisposition.ignored);
      expect(afterFinish.feedbacks, isEmpty);
      expect(engine.resolvedUnits, 3);
      expect(engine.advanceTo(engine.finishTimeMs), isEmpty);
    });

    test('press also advances currentTimeMs', () {
      final engine = oneNote();
      engine.press(60, 1000);
      expect(engine.currentTimeMs, 1000);
      expect(engine.isFinished, isFalse);
      engine.advanceTo(1450);
      expect(engine.isFinished, isTrue);
    });
  });

  group('reset', () {
    test('reset clears every state so the attempt can be replayed', () {
      final song = buildSong([
        (startMs: 1000, midis: [60, 64]),
        (startMs: 2000, midis: [66]),
      ], durationMs: 3000);
      final engine = PracticeEngine(song: song, config: const PracticeConfig());
      engine.press(60, 1000);
      engine.press(64, 1000);
      engine.advanceTo(4000);
      expect(engine.score, 50.0);
      expect(engine.isFinished, isTrue);

      engine.reset();
      expect(engine.currentTimeMs, 0);
      expect(engine.isFinished, isFalse);
      expect(engine.resolvedUnits, 0);
      expect(engine.greatCount + engine.goodCount + engine.missCount, 0);
      expect(engine.score, 0.0);
      expect(
        engine.notes.every(
          (note) => note.judgment == null && note.judgedAtMs == null,
        ),
        isTrue,
      );
      expect(
        engine.units.every(
          (unit) => !unit.resolved && unit.finalizedAtMs == null,
        ),
        isTrue,
      );
      expect(engine.notes, hasLength(3));
      expect(engine.units, hasLength(2));
      expect(engine.leadMsForUnit(0), 800);

      // Replaying works and emits fresh feedback.
      final first = engine.press(60, 1000);
      expect(first.feedbacks.single.judgment, PracticeJudgment.great);
      expect(first.feedbacks.single.unitFinalized, isFalse);
      final second = engine.press(64, 1000);
      expect(second.feedbacks.single.unitFinalized, isTrue);
      engine.advanceTo(4000);
      expect(engine.greatCount, 1);
      expect(engine.missCount, 1);
      expect(engine.isFinished, isTrue);
      expect(engine.score, 50.0);
    });
  });

  group('state mapping', () {
    test('engine exposes one state per song note and unit, in song order', () {
      final song = buildSong([
        (startMs: 1000, midis: [60, 64]),
        (startMs: 2000, midis: [67]),
      ]);
      final engine = PracticeEngine(song: song, config: const PracticeConfig());
      expect(engine.notes, hasLength(song.notes.length));
      expect(engine.units, hasLength(song.units.length));
      expect(engine.notes.map((note) => note.noteIndex).toList(), [0, 1, 2]);
      expect(engine.notes.map((note) => note.midi).toList(), [60, 64, 67]);
      expect(engine.notes.map((note) => note.startMs).toList(), [
        1000,
        1000,
        2000,
      ]);
      expect(engine.notes.map((note) => note.unitIndex).toList(), [0, 0, 1]);
      expect(engine.units.map((unit) => unit.unitIndex).toList(), [0, 1]);
      expect(engine.units.map((unit) => unit.startMs).toList(), [1000, 2000]);
      expect(engine.units[0].noteIndices, [0, 1]);
      expect(engine.units[0].isChord, isTrue);
      expect(engine.units[1].isChord, isFalse);
      expect(engine.notes[0].isPending, isTrue);
      expect(engine.notes[0].isJudged, isFalse);
      expect(
        song.notes[0].unitIndex,
        0,
        reason: 'song units are indexed by position',
      );
      expect(engine.song, same(song));
    });
  });

  group('empty song', () {
    test('an empty song is safe to drive', () {
      final engine = PracticeEngine(
        song: buildSong([], durationMs: 1000),
        config: const PracticeConfig(),
      );
      expect(engine.notes, isEmpty);
      expect(engine.units, isEmpty);
      expect(engine.totalUnits, 0);
      expect(engine.resolvedUnits, 0);
      expect(engine.unitBaseScore, 0.0);
      expect(engine.score, 0.0);
      expect(engine.leadMsForUnit(0), 800);
      expect(engine.isFinished, isFalse);
      expect(engine.advanceTo(500), isEmpty);
      final ignored = engine.press(60, 500);
      expect(ignored.disposition, PracticePressDisposition.ignored);
      expect(ignored.feedbacks, isEmpty);
      expect(engine.advanceTo(1250), isEmpty);
      expect(engine.isFinished, isTrue);
      expect(engine.score, 0.0);
    });
  });
}
