// ignore_for_file: avoid_print, avoid_relative_lib_imports
import 'dart:convert';
import 'dart:io';

import '../lib/song/midi_parser.dart';

void main() {
  final out = Directory('tool/arrangement_sources')
    ..createSync(recursive: true);
  const sources = {
    'kanon': 'tool/import_test_songs/06_kanon.mid',
    'lies': 'tool/import_test_songs/09_lies.mid',
    'departures': 'tool/import_test_songs/10_departures.mid',
  };
  for (final entry in sources.entries) {
    final song = parseMidi(
      File(entry.value).readAsBytesSync(),
      fileName: '${entry.key}.mid',
    );
    final data = {
      'name': entry.key,
      'title': song.title,
      'bpm': song.bpm,
      'durationMs': song.durationMs,
      'notes': [
        for (final n in song.notes)
          {
            'midi': n.midi,
            'startMs': n.startMs,
            'durationMs': n.durationMs,
            'velocity': n.velocity,
          },
      ],
    };
    File('${out.path}/${entry.key}.json').writeAsStringSync(jsonEncode(data));
    print(
      '${entry.key}: ${song.notes.length} notes, bpm=${song.bpm}, dur=${song.durationMs}',
    );
  }
}
