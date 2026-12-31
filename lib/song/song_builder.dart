/// Shared normalisation for the MIDI and MusicXML importers.
///
/// Both parsers convert their source into [DraftNote]s on the song clock (ms)
/// and hand them to [buildSong], which produces the single [Song] shape every
/// practice mode consumes: notes sorted by onset, chord units grouped with a
/// 25 ms onset tolerance, measures, range and duration.
///
/// See docs/SONG_FORMAT.md.
library;

import 'song.dart';

/// Onsets at most this many milliseconds apart are merged into one unit.
const int chordOnsetToleranceMs = 25;

/// A note as produced by a parser, before song-level normalisation.
class DraftNote {
  const DraftNote({
    required this.midi,
    required this.startMs,
    required this.durationMs,
    required this.velocity,
    this.measure = 0,
  });

  final int midi;
  final int startMs;
  final int durationMs;

  /// MIDI-style velocity 1..127 (MusicXML has none; the parser uses 80).
  final int velocity;

  /// 1-based bar number when the source knows it (MusicXML); 0 = derive it
  /// from the constant-tempo bar length ([Song.barMs]).
  final int measure;
}

/// A tempo change on the canonical tick timeline.
class TempoEvent {
  const TempoEvent(this.tick, this.bpm);

  final double tick;
  final double bpm;
}

/// Converts absolute ticks to milliseconds, honouring tempo changes.
///
/// Ticks are expressed in PPQ units (see [TempoTimeline.ppq]) or, for SMPTE
/// MIDI divisions, as a fixed number of milliseconds per tick
/// (see [TempoTimeline.fixedMsPerTick]).
class TempoTimeline {
  /// A tempo map for [events]; ticks before the first event use [defaultBpm].
  TempoTimeline.ppq(
    double ticksPerQuarter,
    List<TempoEvent> events, {
    double defaultBpm = 120.0,
  }) {
    if (ticksPerQuarter <= 0) {
      throw ArgumentError.value(ticksPerQuarter, 'ticksPerQuarter');
    }
    _ppq = ticksPerQuarter;
    _fixedMsPerTick = null;
    final sorted = [...events]..sort((a, b) => a.tick.compareTo(b.tick));
    final starts = <double>[0];
    final bpms = <double>[defaultBpm > 0 ? defaultBpm : 120.0];
    for (final event in sorted) {
      final tick = event.tick < 0 ? 0.0 : event.tick;
      final bpm = event.bpm > 0 ? event.bpm : 120.0;
      if (tick == starts.last) {
        bpms[bpms.length - 1] = bpm;
      } else {
        starts.add(tick);
        bpms.add(bpm);
      }
    }
    _starts = starts;
    _bpms = bpms;
    final ms = List<double>.filled(starts.length, 0);
    for (var i = 1; i < starts.length; i++) {
      ms[i] =
          ms[i - 1] +
          (starts[i] - starts[i - 1]) * 60000.0 / bpms[i - 1] / _ppq;
    }
    _msAtStart = ms;
  }

  /// A time resolution where every tick has the same length in milliseconds.
  TempoTimeline.fixedMsPerTick(double msPerTick) {
    _ppq = 1;
    _fixedMsPerTick = msPerTick;
    _starts = const <double>[];
    _bpms = const <double>[];
    _msAtStart = const <double>[];
  }

  late final double _ppq;
  late final double? _fixedMsPerTick;
  late final List<double> _starts;
  late final List<double> _bpms;
  late final List<double> _msAtStart;

  /// Milliseconds from tick 0 to [tick]; negative ticks clamp to 0.
  double msForTick(double tick) {
    final fixed = _fixedMsPerTick;
    if (fixed != null) {
      return (tick < 0 ? 0.0 : tick) * fixed;
    }
    final t = tick < 0 ? 0.0 : tick;
    var lo = 0;
    var hi = _starts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (_starts[mid] <= t) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return _msAtStart[lo] + (t - _starts[lo]) * 60000.0 / _bpms[lo] / _ppq;
  }
}

/// Builds the immutable [Song] package from parser output.
///
/// * Notes are sorted by onset, then pitch, then duration.
/// * Consecutive notes whose onset is at most [chordToleranceMs] after the
///   current unit's first onset are merged into that unit (a chord).
/// * [SongUnit.index] equals the unit's position in [Song.units] and the
///   unit's `noteIndices` are ascending indices into [Song.notes].
/// * [Song.durationMs] is the latest note end; measures missing on a
///   [DraftNote] are derived from [Song.barMs] (constant tempo).
/// * [Song.importedAtMs] defaults to the current time.
Song buildSong({
  required String id,
  required String title,
  required String sourceFileName,
  required String format,
  required double bpm,
  required int timeSignatureNumerator,
  required int timeSignatureDenominator,
  required List<DraftNote> notes,
  String? sheetXml,
  int chordToleranceMs = chordOnsetToleranceMs,
  int? importedAtMs,
}) {
  final safeBpm = bpm.isFinite && bpm > 0 ? bpm : 120.0;
  final numerator = timeSignatureNumerator > 0 ? timeSignatureNumerator : 4;
  final denominator = timeSignatureDenominator > 0
      ? timeSignatureDenominator
      : 4;
  final barMs = 60000.0 / safeBpm * numerator * 4 / denominator;

  final sorted = [...notes]
    ..sort((a, b) {
      var c = a.startMs.compareTo(b.startMs);
      if (c != 0) return c;
      c = a.midi.compareTo(b.midi);
      if (c != 0) return c;
      return a.durationMs.compareTo(b.durationMs);
    });

  final songNotes = <SongNote>[];
  final units = <SongUnit>[];
  int? unitStart;
  var currentUnit = -1;
  var durationMs = 0;
  for (final draft in sorted) {
    final startMs = draft.startMs < 0 ? 0 : draft.startMs;
    final noteDuration = draft.durationMs < 1 ? 1 : draft.durationMs;
    final endMs = startMs + noteDuration;
    if (endMs > durationMs) durationMs = endMs;
    final midi = draft.midi < 0 ? 0 : (draft.midi > 127 ? 127 : draft.midi);
    final velocity = draft.velocity < 1
        ? 1
        : (draft.velocity > 127 ? 127 : draft.velocity);
    final measure = draft.measure > 0
        ? draft.measure
        : (barMs > 0 ? (startMs / barMs).floor() + 1 : 1);
    final noteIndex = songNotes.length;
    if (currentUnit < 0 ||
        unitStart == null ||
        startMs - unitStart > chordToleranceMs) {
      currentUnit = units.length;
      unitStart = startMs;
      units.add(
        SongUnit(
          index: currentUnit,
          startMs: startMs,
          noteIndices: <int>[noteIndex],
        ),
      );
    } else {
      final existing = units[currentUnit];
      units[currentUnit] = SongUnit(
        index: existing.index,
        startMs: existing.startMs,
        noteIndices: <int>[...existing.noteIndices, noteIndex],
      );
    }
    songNotes.add(
      SongNote(
        midi: midi,
        startMs: startMs,
        durationMs: noteDuration,
        velocity: velocity,
        unitIndex: currentUnit,
        measure: measure,
      ),
    );
  }

  var minMidi = 0;
  var maxMidi = 0;
  if (songNotes.isNotEmpty) {
    minMidi = songNotes.first.midi;
    maxMidi = songNotes.first.midi;
    for (final note in songNotes) {
      if (note.midi < minMidi) minMidi = note.midi;
      if (note.midi > maxMidi) maxMidi = note.midi;
    }
  }

  return Song(
    id: id,
    title: title,
    sourceFileName: sourceFileName,
    format: format,
    bpm: safeBpm,
    timeSignatureNumerator: numerator,
    timeSignatureDenominator: denominator,
    durationMs: durationMs,
    notes: List<SongNote>.unmodifiable(songNotes),
    units: List<SongUnit>.unmodifiable(units),
    minMidi: minMidi,
    maxMidi: maxMidi,
    sheetXml: sheetXml,
    importedAtMs: importedAtMs ?? DateTime.now().millisecondsSinceEpoch,
  );
}

/// A fresh unique id for an imported song: `<format>_<microseconds>`.
String newSongId(String format) =>
    '${format}_${DateTime.now().microsecondsSinceEpoch}';

/// Derives a display title from a file name: drops the directory and the
/// known extensions (`.mid`, `.midi`, `.smf`, `.xml`, `.musicxml`, `.mxl`,
/// repeatedly, so `foo.mid.smf` becomes `foo`).
String titleFromFileName(String fileName) {
  var name = fileName.replaceAll('\\', '/');
  final slash = name.lastIndexOf('/');
  if (slash >= 0) name = name.substring(slash + 1);
  const extensions = <String>[
    '.mid',
    '.midi',
    '.smf',
    '.xml',
    '.musicxml',
    '.mxl',
  ];
  var changed = true;
  while (changed) {
    changed = false;
    final lower = name.toLowerCase();
    for (final ext in extensions) {
      if (lower.endsWith(ext) && name.length > ext.length) {
        name = name.substring(0, name.length - ext.length);
        changed = true;
        break;
      }
    }
  }
  final trimmed = name.trim();
  return trimmed.isEmpty ? '未命名曲目' : trimmed;
}
