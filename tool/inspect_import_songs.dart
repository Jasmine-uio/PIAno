// ignore_for_file: avoid_print, avoid_relative_lib_imports, curly_braces_in_flow_control_structures
import 'dart:io';

import '../lib/song/midi_parser.dart';
import '../lib/song/song.dart';

void main(List<String> args) {
  final dir = Directory(args.isEmpty ? 'tool/import_test_songs' : args.first);
  final files =
      dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.mid'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final name = file.uri.pathSegments.last;
    try {
      final song = parseMidi(file.readAsBytesSync(), fileName: name);
      final notes = song.notes;
      final noteStr = notes
          .take(16)
          .map((n) => '${n.midi}:${n.startMs}+${n.durationMs}')
          .join(' ');
      final unitStr = song.units
          .take(12)
          .map((u) => '${u.startMs}(${u.noteIndices.length})')
          .join(' ');
      print('=== $name ===');
      print(
        'title=${song.title} | fmt=${song.format} | bpm=${song.bpm.toStringAsFixed(1)} | ${song.timeSignatureNumerator}/${song.timeSignatureDenominator} | dur=${song.durationMs}ms | notes=${notes.length} | units=${song.totalUnits}',
      );
      print(
        'range=${pitchName(song.minMidi)}(${song.minMidi})..${pitchName(song.maxMidi)}(${song.maxMidi}) | outC3C6=${song.outOfC3C6.length} | out88=${song.outOf88.length} | fits1=${song.fitsMode1} fits2=${song.fitsMode2} fits3=${song.fitsMode3} | mode1Bases=${song.mode1Bases}',
      );
      print('notes: $noteStr');
      print('units: $unitStr');
      if (song.outOfC3C6.isNotEmpty)
        print(
          'outC3C6: ${song.outOfC3C6.take(8).map((o) => '${o.measure}:${o.pitch}').join(', ')}',
        );
      if (song.outOf88.isNotEmpty)
        print(
          'out88: ${song.outOf88.take(8).map((o) => '${o.measure}:${o.pitch}').join(', ')}',
        );
    } catch (e, st) {
      print('=== $name === FAILED: $e');
      print(st.toString().split('\n').take(4).join('\n'));
    }
  }
}
