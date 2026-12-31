// ignore_for_file: avoid_print, avoid_relative_lib_imports
import 'dart:io';

import '../lib/song/midi_parser.dart';
import '../lib/song/song.dart';

void main() {
  for (final name in ['06_kanon.mid', '09_lies.mid', '10_departures.mid']) {
    final song = parseMidi(
      File('tool/import_test_songs/$name').readAsBytesSync(),
      fileName: name,
    );
    print('=== $name  bpm=${song.bpm} dur=${song.durationMs} ===');
    for (final unit in song.units) {
      final notes = unit.noteIndices.map((i) => song.notes[i]).toList()
        ..sort((a, b) => a.midi.compareTo(b.midi));
      final text = notes
          .map((n) => '${pitchName(n.midi)}(${n.durationMs})')
          .join(' ');
      print('${unit.startMs.toString().padLeft(6)}  $text');
    }
  }
}
