import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:piano_app/song/midi_parser.dart';

/// Time to Love — the four-page fixed-do sheet (1=C, 4/4, ♩=88, F# major
/// sounding). The imported MIDI is the real recording/arrangement: 1398 notes,
/// 919 groups, B1-F#6, 3:55, with actual note lengths and rests (not QWERTY).
void main() {
  test('11 Time to Love 原谱版：1398 音 / 919 单元 / B1–F#6 / 3:55', () {
    final file = File('test/fixtures/chords/11_time_to_love_sheet.mid');
    final song = parseMidi(
      file.readAsBytesSync(),
      fileName: '11_Time to Love · 原谱版.mid',
    );
    expect(song.title, contains('Time to Love'));
    expect(song.timeSignatureNumerator, 4);
    expect(song.timeSignatureDenominator, 4);
    expect(song.notes.length, 1398);
    expect(song.totalUnits, 919);
    expect(song.minMidi, 35); // B1
    expect(song.maxMidi, 90); // F#6
    expect(song.durationMs, closeTo(234750, 500));
    expect(song.fitsMode1, isFalse);
    expect(song.fitsMode2, isFalse);
    expect(song.fitsMode3, isTrue);
    expect(song.outOf88, isEmpty);
    expect(song.outOfC3C6.length, 213);
    final first = song.units.first;
    expect(first.noteIndices.map((i) => song.notes[i].midi).toList(), [78]);
    final second = song.units[1];
    expect(second.noteIndices.map((i) => song.notes[i].midi).toList(), [85]);
    final third = song.units[2];
    expect(third.noteIndices.map((i) => song.notes[i].midi).toSet(), {82, 59});
  });
}
