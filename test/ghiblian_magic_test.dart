import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:piano_app/song/midi_parser.dart';

/// Ghiblian Magic, transcribed from the 12-bar numbered score shown in the
/// supplied video (1=C, 4/4); the video repeats that page 4 times at ~70.6 BPM.
void main() {
  test('12 Ghiblian Magic C调：12 小节 x4 循环 / 496 音 / 324 单元 / 2:43', () {
    final file = File('test/fixtures/chords/12_ghiblian_magic_c.mid');
    final song = parseMidi(
      file.readAsBytesSync(),
      fileName: 'Ghiblian_Magic.mid',
    );
    expect(song.title, contains('Ghiblian Magic'));
    expect(song.timeSignatureNumerator, 4);
    expect(song.timeSignatureDenominator, 4);
    expect(song.bpm.round(), 71);
    expect(song.notes.length, 496);
    expect(song.totalUnits, 324);
    expect(song.minMidi, 41); // F2
    expect(song.maxMidi, 79); // G5
    expect(song.durationMs, closeTo(163150, 300));
    expect(song.fitsMode1, isFalse);
    expect(song.fitsMode2, isFalse);
    expect(song.fitsMode3, isTrue);
    expect(song.outOf88, isEmpty);
    expect(song.outOfC3C6.length, 24);
    // First two notes: right-hand E5 then F5 after the two-beat rest.
    final firstOnsets = song.units
        .take(2)
        .map((u) => song.notes[u.noteIndices.first].midi)
        .toList();
    expect(firstOnsets, [76, 77]);
  });
}
