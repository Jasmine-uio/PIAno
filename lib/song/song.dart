/// Data model for an imported song. All modes (1/2/3) read this same object.
///
/// MIDI and MusicXML are normalised into the same package by the parsers in
/// this folder; see docs/SONG_FORMAT.md.
library;

const List<String> _pitchNames = [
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

String pitchName(int midi) => '${_pitchNames[midi % 12]}${midi ~/ 12 - 1}';

class SongNote {
  const SongNote({
    required this.midi,
    required this.startMs,
    required this.durationMs,
    required this.velocity,
    required this.unitIndex,
    required this.measure,
  });

  final int midi;
  final int startMs;
  final int durationMs;

  /// MIDI velocity 1..127.
  final int velocity;

  /// Index into [Song.units]; notes in a chord share a unit index.
  final int unitIndex;

  /// 1-based bar number (0 when unknown).
  final int measure;

  int get endMs => startMs + durationMs;

  Map<String, dynamic> toJson() => {
    'midi': midi,
    'startMs': startMs,
    'durationMs': durationMs,
    'velocity': velocity,
    'unitIndex': unitIndex,
    'measure': measure,
  };

  factory SongNote.fromJson(Map<String, dynamic> json) => SongNote(
    midi: json['midi'] as int,
    startMs: json['startMs'] as int,
    durationMs: json['durationMs'] as int,
    velocity: (json['velocity'] as num?)?.toInt() ?? 80,
    unitIndex: json['unitIndex'] as int,
    measure: (json['measure'] as num?)?.toInt() ?? 0,
  );
}

class SongUnit {
  const SongUnit({
    required this.index,
    required this.startMs,
    required this.noteIndices,
  });

  final int index;
  final int startMs;

  /// Indices into [Song.notes]. Length > 1 means a chord.
  final List<int> noteIndices;

  bool get isChord => noteIndices.length > 1;

  Map<String, dynamic> toJson() => {
    'index': index,
    'startMs': startMs,
    'noteIndices': noteIndices,
  };

  factory SongUnit.fromJson(Map<String, dynamic> json) => SongUnit(
    index: json['index'] as int,
    startMs: json['startMs'] as int,
    noteIndices: (json['noteIndices'] as List).cast<int>(),
  );
}

class OutOfRangeNote {
  const OutOfRangeNote({
    required this.measure,
    required this.midi,
    required this.startMs,
  });

  final int measure;
  final int midi;
  final int startMs;

  String get pitch => pitchName(midi);

  Map<String, dynamic> toJson() => {
    'measure': measure,
    'midi': midi,
    'startMs': startMs,
  };

  factory OutOfRangeNote.fromJson(Map<String, dynamic> json) => OutOfRangeNote(
    measure: json['measure'] as int,
    midi: json['midi'] as int,
    startMs: json['startMs'] as int,
  );
}

class Song {
  const Song({
    required this.id,
    required this.title,
    required this.sourceFileName,
    required this.format,
    required this.bpm,
    required this.timeSignatureNumerator,
    required this.timeSignatureDenominator,
    required this.durationMs,
    required this.notes,
    required this.units,
    required this.minMidi,
    required this.maxMidi,
    this.sheetXml,
    this.backingAudioPath,
    this.importedAtMs = 0,
  });

  final String id;
  final String title;
  final String sourceFileName;

  /// 'midi' or 'musicxml'.
  final String format;
  final double bpm;
  final int timeSignatureNumerator;
  final int timeSignatureDenominator;
  final int durationMs;
  final List<SongNote> notes;
  final List<SongUnit> units;
  final int minMidi;
  final int maxMidi;

  /// Present for MusicXML imports; MIDI imports have no notation data.
  final String? sheetXml;

  /// Optional backing track; not used yet.
  final String? backingAudioPath;
  final int importedAtMs;

  bool get hasSheet => sheetXml != null && sheetXml!.trim().isNotEmpty;
  int get totalUnits => units.length;
  int get noteCount => notes.length;

  /// Mode 1 can show C3–C5 (base 48) and/or C4–C6 (base 60).
  List<int> get mode1Bases => [
    if (minMidi >= 48 && maxMidi <= 72) 48,
    if (minMidi >= 60 && maxMidi <= 84) 60,
  ];

  bool get fitsMode1 => mode1Bases.isNotEmpty;

  /// Mode 2 has lower C3–C5 + upper C4–C6, i.e. C3–C6.
  bool get fitsMode2 => minMidi >= 48 && maxMidi <= 84;

  /// Mode 3 can scroll A0–C8.
  bool get fitsMode3 => minMidi >= 21 && maxMidi <= 108;

  /// All notes outside the C3–C6 range used by modes 1/2, with measure info.
  List<OutOfRangeNote> get outOfC3C6 => [
    for (final note in notes)
      if (note.midi < 48 || note.midi > 84)
        OutOfRangeNote(
          measure: note.measure,
          midi: note.midi,
          startMs: note.startMs,
        ),
  ];

  List<OutOfRangeNote> get outOf88 => [
    for (final note in notes)
      if (note.midi < 21 || note.midi > 108)
        OutOfRangeNote(
          measure: note.measure,
          midi: note.midi,
          startMs: note.startMs,
        ),
  ];

  /// Bar length in milliseconds for a constant tempo.
  double get barMs {
    final safeBpm = bpm > 0 ? bpm : 120.0;
    return 60000.0 /
        safeBpm *
        timeSignatureNumerator *
        4 /
        timeSignatureDenominator;
  }

  int measureForMs(int ms) {
    if (barMs <= 0) return 1;
    return (ms / barMs).floor() + 1;
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'id': id,
    'title': title,
    'sourceFileName': sourceFileName,
    'format': format,
    'bpm': bpm,
    'timeSignatureNumerator': timeSignatureNumerator,
    'timeSignatureDenominator': timeSignatureDenominator,
    'durationMs': durationMs,
    'notes': notes.map((note) => note.toJson()).toList(growable: false),
    'units': units.map((unit) => unit.toJson()).toList(growable: false),
    'minMidi': minMidi,
    'maxMidi': maxMidi,
    if (sheetXml != null) 'sheetXml': sheetXml,
    if (backingAudioPath != null) 'backingAudioPath': backingAudioPath,
    'importedAtMs': importedAtMs,
  };

  factory Song.fromJson(Map<String, dynamic> json) {
    final notes = [
      for (final item in (json['notes'] as List))
        SongNote.fromJson(item as Map<String, dynamic>),
    ];
    final units = [
      for (final item in (json['units'] as List))
        SongUnit.fromJson(item as Map<String, dynamic>),
    ];
    return Song(
      id: json['id'] as String,
      title: json['title'] as String,
      sourceFileName: json['sourceFileName'] as String? ?? '',
      format: json['format'] as String? ?? 'midi',
      bpm: (json['bpm'] as num?)?.toDouble() ?? 120,
      timeSignatureNumerator:
          (json['timeSignatureNumerator'] as num?)?.toInt() ?? 4,
      timeSignatureDenominator:
          (json['timeSignatureDenominator'] as num?)?.toInt() ?? 4,
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      notes: List.unmodifiable(notes),
      units: List.unmodifiable(units),
      minMidi:
          (json['minMidi'] as num?)?.toInt() ??
          (notes.isEmpty
              ? 0
              : notes.map((n) => n.midi).reduce((a, b) => a < b ? a : b)),
      maxMidi:
          (json['maxMidi'] as num?)?.toInt() ??
          (notes.isEmpty
              ? 0
              : notes.map((n) => n.midi).reduce((a, b) => a > b ? a : b)),
      sheetXml: json['sheetXml'] as String?,
      backingAudioPath: json['backingAudioPath'] as String?,
      importedAtMs: (json['importedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}
