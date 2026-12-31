// ignore_for_file: avoid_print, avoid_relative_lib_imports
import 'dart:io';

import '../lib/song/midi_parser.dart';
import '../lib/song/song.dart';

void main(List<String> args) {
  final dir = args.isEmpty ? 'tool/import_test_songs' : args.first;
  final files =
      Directory(dir)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.mid'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final name = file.uri.pathSegments.last;
    final song = parseMidi(file.readAsBytesSync(), fileName: name);
    final counts = List<int>.filled(12, 0);
    for (final n in song.notes) {
      counts[n.midi % 12] += 1;
    }
    const names = [
      'C',
      'C#',
      'D',
      'D#',
      'E',
      'F',
      'F#',
      'G',
      'G#',
      'A',
      'A#',
      'B',
    ];
    final hist = [
      for (var i = 0; i < 12; i++)
        if (counts[i] > 0) '${names[i]}:${counts[i]}',
    ].join(' ');
    final black = <String>[];
    for (final i in [1, 3, 6, 8, 10]) {
      if (counts[i] > 0) black.add('${names[i]}×${counts[i]}');
    }
    print('=== $name ===');
    print('pitch classes: $hist');
    print('black keys: ${black.isEmpty ? 'none' : black.join(' ')}');
    print('notes: ${song.notes.map((n) => pitchName(n.midi)).join(' ')}');
  }
}
