/// MusicXML (score-partwise) importer — baseline supported feature set.
///
/// Supported: multiple `<part>`s, `<divisions>`, `<time>`, tempo from
/// `<sound tempo>` (plus a metronome fallback), notes with
/// pitch/alter/duration/voice/chord/rest/tie, `<backup>` and `<forward>`,
/// measure numbers, ties merged into one sustained note, whole-measure rests
/// without `<duration>`. Parts are merged into one timeline and sorted by
/// onset; the raw XML is kept in [Song.sheetXml] so a notation view can render
/// the original score.
///
/// Not interpreted: key signatures, articulation/dynamics, slurs, ornaments,
/// tuplet scaling beyond the written `<duration>`, grace-note timing, repeats,
/// `<sound dynamics>`, `<offset>` on directions. See docs/SONG_FORMAT.md.
library;

import 'package:xml/xml.dart';

import 'song.dart';
import 'song_builder.dart';

/// Canonical tick grid for MusicXML: 480 ticks per quarter note.
const double _ticksPerQuarter = 480.0;

/// MusicXML notes carry no velocity; use the same default as the data model.
const int _defaultVelocity = 80;

/// Tempo used when a score has no tempo marking.
const double _defaultBpm = 120.0;

/// Parses a MusicXML document ([xml], `score-partwise`) into a [Song].
///
/// [fileName] is stored as [Song.sourceFileName] and used as the fallback
/// title when the score has no `<work-title>`/`<movement-title>`. [id]
/// defaults to [newSongId]. The original [xml] string is kept verbatim in
/// [Song.sheetXml].
///
/// Throws a [FormatException] when the text is not MusicXML, uses
/// `score-timewise`, or contains no playable notes.
Song parseMusicXml(String xml, {required String fileName, String? id}) {
  final XmlDocument document;
  try {
    document = XmlDocument.parse(xml);
  } on XmlException catch (error) {
    throw FormatException('MusicXML 解析失败：${error.message}');
  }
  final root = document.rootElement;
  final rootName = root.name.local;
  if (rootName != 'score-partwise') {
    if (rootName == 'score-timewise') {
      throw const FormatException(
        '暂不支持 score-timewise 格式的 MusicXML，请先导出为 score-partwise',
      );
    }
    throw FormatException('不是有效的 MusicXML（score-partwise）：根元素为 <$rootName>');
  }

  final parts = root.findElements('part', namespaceUri: '*').toList();
  if (parts.isEmpty) {
    throw const FormatException('MusicXML 中没有找到 <part>');
  }

  final reader = _ScoreReader(parts);
  reader.parse();
  if (reader.drafts.isEmpty) {
    throw const FormatException('MusicXML 中没有可播放的音符');
  }

  final sortedTempos = [...reader.tempos]
    ..sort((a, b) => a.tick.compareTo(b.tick));
  final tempoList = <TempoEvent>[];
  double? lastTick;
  for (final event in sortedTempos) {
    if (lastTick != null && (event.tick - lastTick).abs() <= 1e-6) continue;
    lastTick = event.tick;
    tempoList.add(TempoEvent(event.tick, event.bpm));
  }
  final timeline = TempoTimeline.ppq(_ticksPerQuarter, tempoList);
  final bpm = tempoList.isEmpty ? _defaultBpm : tempoList.first.bpm;

  final notes = <DraftNote>[];
  for (final draft in reader.drafts) {
    final startMs = timeline.msForTick(draft.startTicks).round();
    final endMs = timeline
        .msForTick(draft.startTicks + draft.durationTicks)
        .round();
    notes.add(
      DraftNote(
        midi: draft.midi,
        startMs: startMs,
        durationMs: endMs - startMs,
        velocity: draft.velocity,
        measure: draft.measure,
      ),
    );
  }

  var rawTitle = root
      .getElement('work', namespaceUri: '*')
      ?.getElement('work-title', namespaceUri: '*')
      ?.innerText
      .trim();
  if (rawTitle == null || rawTitle.isEmpty) {
    rawTitle = root
        .getElement('movement-title', namespaceUri: '*')
        ?.innerText
        .trim();
  }
  final title = (rawTitle == null || rawTitle.isEmpty)
      ? titleFromFileName(fileName)
      : rawTitle;

  return buildSong(
    id: id ?? newSongId('musicxml'),
    title: title,
    sourceFileName: fileName,
    format: 'musicxml',
    bpm: bpm,
    timeSignatureNumerator: reader.songBeats,
    timeSignatureDenominator: reader.songBeatType,
    notes: notes,
    sheetXml: xml,
  );
}

class _MxDraft {
  _MxDraft(
    this.midi,
    this.startTicks,
    this.durationTicks,
    this.measure,
    this.velocity,
  );

  final int midi;
  final double startTicks;
  double durationTicks;
  final int measure;
  final int velocity;
}

class _MxTempo {
  const _MxTempo(this.tick, this.bpm);

  final double tick;
  final double bpm;
}

/// Walks every part, turning measures into absolute-tick notes and tempos.
class _ScoreReader {
  _ScoreReader(this.parts);

  final List<XmlElement> parts;
  final List<_MxDraft> drafts = <_MxDraft>[];
  final List<_MxTempo> tempos = <_MxTempo>[];
  int songBeats = 4;
  int songBeatType = 4;
  bool _hasSongTime = false;

  void parse() {
    for (final part in parts) {
      _parsePart(part);
    }
  }

  void _parsePart(XmlElement part) {
    var divisions = 1.0;
    var cursor = 0.0;
    var measureStart = 0.0;
    var partBeats = 4;
    var partBeatType = 4;
    final openTies = <String, int>{};
    final measures = part.findElements('measure', namespaceUri: '*').toList();
    for (var index = 0; index < measures.length; index++) {
      final measure = measures[index];
      final measureNumber =
          _measureNumber(measure.getAttribute('number')) ?? (index + 1);
      final implicit =
          (measure.getAttribute('implicit') ?? '').trim().toLowerCase() ==
          'yes';
      double? previousOnset;
      var furthest = measureStart;

      for (final child in measure.childElements) {
        switch (child.name.local) {
          case 'attributes':
            final parsedDivisions = _parseDouble(
              child.getElement('divisions', namespaceUri: '*')?.innerText,
            );
            if (parsedDivisions != null && parsedDivisions > 0) {
              divisions = parsedDivisions;
            }
            final timeEl = child.getElement('time', namespaceUri: '*');
            if (timeEl != null) {
              final signature = _readTimeSignature(timeEl);
              if (signature != null) {
                partBeats = signature.$1;
                partBeatType = signature.$2;
                if (!_hasSongTime) {
                  _hasSongTime = true;
                  songBeats = signature.$1;
                  songBeatType = signature.$2;
                }
              }
            }
            break;
          case 'direction':
            _readDirectionTempo(child, cursor, tempos);
            break;
          case 'sound':
            final tempo = _parseDouble(child.getAttribute('tempo'));
            if (tempo != null && tempo > 0) tempos.add(_MxTempo(cursor, tempo));
            break;
          case 'backup':
            cursor -= _elementTicks(child, divisions) ?? 0;
            if (cursor < measureStart) cursor = measureStart;
            break;
          case 'forward':
            cursor += _elementTicks(child, divisions) ?? 0;
            break;
          case 'note':
            if (child.getElement('grace', namespaceUri: '*') != null) {
              // Grace notes have no <duration>; they are not placed on the
              // timeline in this baseline.
              break;
            }
            final isChord =
                child.getElement('chord', namespaceUri: '*') != null;
            final isRest = child.getElement('rest', namespaceUri: '*') != null;
            final rawDuration = _parseDouble(
              child.getElement('duration', namespaceUri: '*')?.innerText,
            );
            double? ticks;
            if (rawDuration != null && rawDuration >= 0) {
              ticks = rawDuration * _ticksPerQuarter / divisions;
            } else if (isRest && !isChord) {
              // Whole-measure rest written without <duration>.
              final remaining =
                  measureStart + _barTicks(partBeats, partBeatType) - cursor;
              ticks = remaining > 0 ? remaining : 0.0;
            }
            if (ticks == null) break;
            final onset = isChord && previousOnset != null
                ? previousOnset
                : cursor;
            if (!isChord) {
              previousOnset = onset;
              cursor += ticks;
            }
            if (isRest) break;
            final pitchEl = child.getElement('pitch', namespaceUri: '*');
            if (pitchEl == null) break; // unpitched / percussion
            final midi = _pitchToMidi(pitchEl);
            if (midi == null) break;
            final ties = _tieTypes(child);
            final hasStop = ties.contains('stop') || ties.contains('continue');
            final hasStart =
                ties.contains('start') || ties.contains('continue');
            final voice =
                child
                    .getElement('voice', namespaceUri: '*')
                    ?.innerText
                    .trim() ??
                '1';
            final tieKey = '$voice:$midi';
            if (hasStop) {
              final openIndex = openTies[tieKey];
              if (openIndex != null) {
                final previous = drafts[openIndex];
                final expectedEnd =
                    previous.startTicks + previous.durationTicks;
                if ((expectedEnd - onset).abs() <= 1.0) {
                  previous.durationTicks += ticks;
                  if (!hasStart) openTies.remove(tieKey);
                  break;
                }
              }
            }
            drafts.add(
              _MxDraft(midi, onset, ticks, measureNumber, _defaultVelocity),
            );
            if (hasStart) {
              openTies[tieKey] = drafts.length - 1;
            } else {
              openTies.remove(tieKey);
            }
            break;
          default:
            break;
        }
        if (cursor > furthest) furthest = cursor;
      }

      // A measure lasts as long as its content, but never less than one bar
      // of the current time signature — except pickup measures (implicit).
      final contentTicks = furthest - measureStart;
      final nominalTicks = _barTicks(partBeats, partBeatType);
      final advance = implicit
          ? contentTicks
          : (contentTicks > nominalTicks ? contentTicks : nominalTicks);
      measureStart += advance > 0 ? advance : nominalTicks;
      cursor = measureStart;
    }
  }
}

/// Reads tempo from `<sound tempo>` in a direction, or falls back to a
/// `<metronome>` marking (per-minute for the given beat unit, dots included).
void _readDirectionTempo(
  XmlElement direction,
  double cursor,
  List<_MxTempo> tempos,
) {
  var found = false;
  for (final sound in direction.findElements('sound', namespaceUri: '*')) {
    final tempo = _parseDouble(sound.getAttribute('tempo'));
    if (tempo != null && tempo > 0) {
      tempos.add(_MxTempo(cursor, tempo));
      found = true;
    }
  }
  if (found) return;
  for (final type in direction.findElements(
    'direction-type',
    namespaceUri: '*',
  )) {
    for (final metronome in type.findElements('metronome', namespaceUri: '*')) {
      final perMinute = _parseDouble(
        metronome.getElement('per-minute', namespaceUri: '*')?.innerText,
      );
      final beatUnit = metronome
          .getElement('beat-unit', namespaceUri: '*')
          ?.innerText
          .trim()
          .toLowerCase();
      if (perMinute == null || perMinute <= 0 || beatUnit == null) continue;
      final quarters = _beatUnits[beatUnit];
      if (quarters == null) continue;
      var factor = 1.0;
      final dots = metronome
          .findElements('beat-unit-dot', namespaceUri: '*')
          .length;
      for (var i = 0; i < dots; i++) {
        factor *= 1.5;
      }
      tempos.add(_MxTempo(cursor, perMinute * quarters * factor));
    }
  }
}

const Map<String, double> _beatUnits = <String, double>{
  'whole': 4.0,
  'half': 2.0,
  'quarter': 1.0,
  'eighth': 0.5,
  '16th': 0.25,
  '32nd': 0.125,
  '64th': 0.0625,
};

const Map<String, int> _stepSemitones = <String, int>{
  'C': 0,
  'D': 2,
  'E': 4,
  'F': 5,
  'G': 7,
  'A': 9,
  'B': 11,
};

double? _parseDouble(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final value = double.tryParse(trimmed);
  if (value == null || value.isNaN || value.isInfinite) return null;
  return value;
}

/// Length of one bar in canonical ticks.
double _barTicks(int beats, int beatType) =>
    beats * _ticksPerQuarter * 4.0 / beatType;

/// Duration of a `<note>`, `<backup>` or `<forward>` element in ticks.
double? _elementTicks(XmlElement element, double divisions) {
  final value = _parseDouble(
    element.getElement('duration', namespaceUri: '*')?.innerText,
  );
  if (value == null || value < 0) return null;
  return value * _ticksPerQuarter / divisions;
}

(int, int)? _readTimeSignature(XmlElement time) {
  final beats = int.tryParse(
    time.getElement('beats', namespaceUri: '*')?.innerText.trim() ?? '',
  );
  final beatType = int.tryParse(
    time.getElement('beat-type', namespaceUri: '*')?.innerText.trim() ?? '',
  );
  if (beats != null && beatType != null && beats > 0 && beatType > 0) {
    return (beats, beatType);
  }
  final symbol = (time.getAttribute('symbol') ?? '').trim().toLowerCase();
  if (symbol == 'common') return (4, 4);
  if (symbol == 'cut') return (2, 2);
  return null;
}

int? _measureNumber(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final direct = int.tryParse(trimmed);
  if (direct != null && direct > 0) return direct;
  // Numbers such as "1a" or "A1": use the leading digits when present.
  final match = RegExp(r'^\d+').firstMatch(trimmed);
  if (match != null) {
    final value = int.tryParse(match.group(0)!);
    if (value != null && value > 0) return value;
  }
  return null;
}

int? _pitchToMidi(XmlElement pitch) {
  final step = pitch
      .getElement('step', namespaceUri: '*')
      ?.innerText
      .trim()
      .toUpperCase();
  final octave = int.tryParse(
    pitch.getElement('octave', namespaceUri: '*')?.innerText.trim() ?? '',
  );
  if (step == null || octave == null) return null;
  final base = _stepSemitones[step];
  if (base == null) return null;
  final alter =
      _parseDouble(pitch.getElement('alter', namespaceUri: '*')?.innerText) ??
      0;
  final midi = (octave + 1) * 12 + base + alter.round();
  if (midi < 0 || midi > 127) return null;
  return midi;
}

/// Tie types of a note: `<tie>` (playback) first, `<notations><tied>` as fallback.
Set<String> _tieTypes(XmlElement note) {
  final types = <String>{};
  var found = false;
  for (final tie in note.findElements('tie', namespaceUri: '*')) {
    final type = tie.getAttribute('type')?.trim().toLowerCase();
    if (type != null && type.isNotEmpty) {
      types.add(type);
      found = true;
    }
  }
  if (!found) {
    for (final notations in note.findElements('notations', namespaceUri: '*')) {
      for (final tied in notations.findElements('tied', namespaceUri: '*')) {
        final type = tied.getAttribute('type')?.trim().toLowerCase();
        if (type != null && type.isNotEmpty) types.add(type);
      }
    }
  }
  return types;
}
