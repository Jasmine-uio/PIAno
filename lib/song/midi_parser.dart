/// Standard MIDI File (SMF) importer.
///
/// Supported: format 0 and 1, PPQ and SMPTE time divisions, tempo map,
/// time signature, running status, track name, note on/off pairing, drum
/// channel 10 ignored, chord grouping with a 25 ms onset tolerance.
///
/// The parser is deliberately tolerant of the malformed track-name meta event
/// (FF 03) found in some real-world files; see [_readMetaText] and
/// docs/SONG_FORMAT.md. It never asks the user to repair a file first.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'song.dart';
import 'song_builder.dart';

/// Default tempo when a file has no FF 51 event: 120 BPM (500000 us/quarter).
const int _defaultTempoUs = 500000;

/// Upper bound for VLQ values; anything larger is saturation, not a real
/// delta or length. Real MIDI deltas/lengths never come close.
const int _vlqLimit = 0x0FFFFFFF;

/// Parses Standard MIDI File [bytes] (format 0 or 1) into a [Song].
///
/// [fileName] is stored as [Song.sourceFileName] and used as the fallback
/// title when the file has no track name. [id] defaults to [newSongId].
///
/// Throws a [FormatException] when the bytes are not a readable MIDI file,
/// use an unsupported SMF format, or contain no playable notes (channel 10
/// percussion is ignored). Never throws on the malformed FF 03 track name of
/// the sample `测试曲_C4-C6.mid.smf`.
Song parseMidi(Uint8List bytes, {required String fileName, String? id}) {
  if (bytes.length < 14) {
    throw const FormatException('MIDI 数据太短，缺少 MThd 文件头');
  }
  if (_tagAt(bytes, 0) != 'MThd') {
    throw const FormatException('不是有效的 MIDI 文件：缺少 MThd 文件头');
  }
  final view = ByteData.sublistView(bytes);
  final headerLength = view.getUint32(4);
  if (headerLength < 6) {
    throw FormatException('MIDI 文件头长度无效：$headerLength');
  }
  final format = view.getUint16(8);
  final division = view.getUint16(12);
  if (format == 2) {
    throw const FormatException('暂不支持 SMF format 2（多段独立序列）');
  }
  if (format > 2) {
    throw FormatException('不支持的 MIDI 格式：$format');
  }

  // Walk the chunk list; only MTrk chunks are read, other chunks are skipped.
  final tracks = <_TrackData>[];
  var offset = 8 + headerLength;
  while (offset + 8 <= bytes.length) {
    final tag = _tagAt(bytes, offset);
    final length = view.getUint32(offset + 4);
    final dataStart = offset + 8;
    if (dataStart > bytes.length) break;
    var dataEnd = dataStart + length;
    if (dataEnd > bytes.length) dataEnd = bytes.length; // tolerate truncation
    if (tag == 'MTrk') {
      tracks.add(_parseTrack(bytes, dataStart, dataEnd));
    }
    if (length == 0 && tag != 'MTrk') break;
    offset = dataStart + length;
    if (offset <= dataStart) break;
  }
  if (tracks.isEmpty) {
    throw const FormatException('MIDI 文件中没有可读取的音轨（MTrk）');
  }

  final tempos = tracks.first.tempos.isNotEmpty
      ? tracks.first.tempos
      : <_TempoEvent>[for (final track in tracks) ...track.tempos];

  final TempoTimeline timeline;
  if ((division & 0x8000) != 0) {
    // SMPTE division: high byte = negative frames per second, low byte = ticks.
    final fpsRaw = 256 - ((division >> 8) & 0xFF);
    final ticksPerFrame = division & 0xFF;
    if (fpsRaw <= 0 || ticksPerFrame == 0) {
      throw const FormatException('MIDI 时间分辨率（SMPTE）无效');
    }
    final fps = fpsRaw == 29 ? 29.97 : fpsRaw.toDouble();
    timeline = TempoTimeline.fixedMsPerTick(1000.0 / (fps * ticksPerFrame));
  } else {
    if (division == 0) {
      throw const FormatException('MIDI 时间分辨率（PPQ）无效');
    }
    timeline = TempoTimeline.ppq(division.toDouble(), <TempoEvent>[
      for (final tempo in tempos)
        TempoEvent(tempo.tick.toDouble(), 60000000.0 / tempo.usPerQuarter),
    ]);
  }

  // BPM = the first tempo event; default 120 when the file has none.
  var bpm = 60000000.0 / _defaultTempoUs;
  if (tempos.isNotEmpty) {
    var first = tempos.first;
    for (final tempo in tempos) {
      if (tempo.tick < first.tick) first = tempo;
    }
    bpm = 60000000.0 / first.usPerQuarter;
  }

  var numerator = 4;
  var denominator = 4;
  final timeSignatureTrack = tracks.firstWhere(
    (track) => track.timeSignatureNumerator != null,
    orElse: () => tracks.first,
  );
  if (timeSignatureTrack.timeSignatureNumerator != null &&
      timeSignatureTrack.timeSignatureDenominator != null) {
    numerator = timeSignatureTrack.timeSignatureNumerator!;
    denominator = timeSignatureTrack.timeSignatureDenominator!;
  }

  var title = '';
  for (final track in tracks) {
    final name = track.trackName?.trim() ?? '';
    if (name.isNotEmpty) {
      title = name;
      break;
    }
  }
  if (title.isEmpty) title = titleFromFileName(fileName);

  final drafts = <DraftNote>[];
  for (final track in tracks) {
    for (final note in track.notes) {
      final startMs = timeline.msForTick(note.startTick.toDouble()).round();
      final endMs = timeline.msForTick(note.endTick.toDouble()).round();
      drafts.add(
        DraftNote(
          midi: note.midi,
          startMs: startMs,
          durationMs: endMs - startMs,
          velocity: note.velocity,
        ),
      );
    }
  }
  if (drafts.isEmpty) {
    throw const FormatException('MIDI 中没有可播放的音符（通道 10 鼓轨会被忽略）');
  }

  return buildSong(
    id: id ?? newSongId('midi'),
    title: title,
    sourceFileName: fileName,
    format: 'midi',
    bpm: bpm,
    timeSignatureNumerator: numerator,
    timeSignatureDenominator: denominator,
    notes: drafts,
  );
}

String _tagAt(Uint8List bytes, int offset) =>
    String.fromCharCodes(bytes, offset, offset + 4);

int _clampTick(int tick) {
  if (tick < 0) return 0;
  if (tick > _vlqLimit) return _vlqLimit;
  return tick;
}

class _Vlq {
  const _Vlq(this.value, this.next);

  final int value;
  final int next;
}

/// Reads a variable-length quantity at [pos]; returns null when there is no
/// byte to read. An unterminated value at the end of the buffer saturates
/// instead of looping forever.
_Vlq? _readVlq(Uint8List bytes, int pos, int end) {
  if (pos >= end) return null;
  var value = 0;
  var p = pos;
  while (p < end) {
    final byte = bytes[p++];
    value = (value << 7) | (byte & 0x7F);
    if (value > _vlqLimit) value = _vlqLimit;
    if ((byte & 0x80) == 0) break;
  }
  return _Vlq(value, p);
}

class _MetaText {
  const _MetaText(this.text, this.next);

  final String text;
  final int next;
}

/// Reads a text meta payload starting at [pos] (just after the meta type).
///
/// The FF 03 track name of the sample file has no VLQ length byte at all: the
/// UTF-8 text `E6 B5 8B ...` starts immediately, and its first byte 0xE6 is
/// misread as a VLQ length that runs past the end of the track. Whenever the
/// declared length cannot be right (it exceeds the remaining bytes, or the
/// bytes it points at are not clean text), the payload is re-read as
/// UTF-8 text up to the next 0x00. That 0x00 is NOT consumed: it is the delta
/// of the following event (delta 0 for a note right after the name).
_MetaText _readMetaText(Uint8List bytes, int pos, int end) {
  final textStart = pos;
  final length = _readVlq(bytes, pos, end);
  if (length == null) return _MetaText('', textStart);
  final lenStart = length.next;
  final lenValue = length.value;
  if (lenValue == 0) return _MetaText('', lenStart);
  if (lenValue <= end - lenStart) {
    final textEnd = lenStart + lenValue;
    final strict = _tryDecodeText(bytes, lenStart, textEnd);
    if (strict != null) return _MetaText(strict, textEnd);
    if (!_sliceHasControl(bytes, lenStart, textEnd)) {
      // A valid length whose bytes are not UTF-8 (e.g. GBK): keep the text
      // lossily but advance correctly.
      final lossy = utf8
          .decode(
            Uint8List.sublistView(bytes, lenStart, textEnd),
            allowMalformed: true,
          )
          .trim();
      return _MetaText(lossy, textEnd);
    }
    // The 'length' was really the first text byte; fall through to the scan.
  }
  return _scanMetaText(bytes, textStart, end);
}

/// Reads text from [start] up to (not including) the next 0x00 byte.
_MetaText _scanMetaText(Uint8List bytes, int start, int end) {
  var p = start;
  while (p < end && bytes[p] != 0) {
    p++;
  }
  final text = utf8
      .decode(Uint8List.sublistView(bytes, start, p), allowMalformed: true)
      .trim();
  return _MetaText(text, p);
}

/// Strict UTF-8 decode of a declared text slice; null when the bytes are not
/// clean text (invalid UTF-8 or embedded control characters).
String? _tryDecodeText(Uint8List bytes, int start, int end) {
  var stop = end;
  while (stop > start && bytes[stop - 1] == 0) {
    stop--;
  }
  try {
    final text = utf8.decode(Uint8List.sublistView(bytes, start, stop));
    for (final unit in text.codeUnits) {
      if (unit < 0x20 && unit != 0x09) return null;
    }
    return text.trim();
  } on FormatException {
    return null;
  }
}

bool _sliceHasControl(Uint8List bytes, int start, int end) {
  var stop = end;
  while (stop > start && bytes[stop - 1] == 0) {
    stop--;
  }
  for (var i = start; i < stop; i++) {
    final byte = bytes[i];
    if (byte < 0x20 && byte != 0x09) return true;
  }
  return false;
}

/// Text-like meta events (text, copyright, track name, instrument, lyric,
/// marker, cue point) get the tolerant payload reader.
bool _isTextMeta(int type) => type >= 0x01 && type <= 0x07;

class _TempoEvent {
  const _TempoEvent(this.tick, this.usPerQuarter);

  final int tick;
  final int usPerQuarter;
}

class _OpenNote {
  const _OpenNote(this.startTick, this.velocity, this.order);

  final int startTick;
  final int velocity;
  final int order;
}

class _RawNote {
  const _RawNote(
    this.midi,
    this.startTick,
    this.endTick,
    this.velocity,
    this.order,
  );

  final int midi;
  final int startTick;
  final int endTick;
  final int velocity;
  final int order;
}

class _TrackData {
  final List<_TempoEvent> tempos = <_TempoEvent>[];
  final List<_RawNote> notes = <_RawNote>[];
  String? trackName;
  int? timeSignatureNumerator;
  int? timeSignatureDenominator;
  int endTick = 0;
  int _order = 0;

  int nextOrder() => _order++;
}

/// Parses one MTrk payload in [start, end) and pairs note on/off events.
_TrackData _parseTrack(Uint8List bytes, int start, int end) {
  final track = _TrackData();
  var pos = start;
  var tick = 0;
  var runningStatus = 0;
  // (channel << 8) | midi  ->  note-ons waiting for their note-off (FIFO).
  final open = <int, List<_OpenNote>>{};

  void closeNote(int channel, int midi, int atTick) {
    final key = (channel << 8) | midi;
    final list = open[key];
    if (list == null || list.isEmpty) return;
    final note = list.removeAt(0);
    if (list.isEmpty) open.remove(key);
    final endTick = atTick < note.startTick ? note.startTick : atTick;
    track.notes.add(
      _RawNote(midi, note.startTick, endTick, note.velocity, note.order),
    );
  }

  while (pos < end) {
    final delta = _readVlq(bytes, pos, end);
    if (delta == null) break;
    pos = delta.next;
    tick = _clampTick(tick + delta.value);
    if (pos >= end) break;

    var status = bytes[pos];
    if (status < 0x80) {
      if (runningStatus == 0) {
        // A stray data byte with no running status: skip it and resync.
        pos++;
        continue;
      }
      status = runningStatus; // pos stays on the first data byte
    } else {
      pos++;
    }

    if (status == 0xFF) {
      runningStatus = 0; // meta events cancel running status
      if (pos >= end) break;
      final type = bytes[pos++];
      if (type == 0x2F) {
        track.endTick = tick;
        break;
      }
      if (_isTextMeta(type)) {
        final meta = _readMetaText(bytes, pos, end);
        pos = meta.next;
        if (type == 0x03 &&
            (track.trackName == null || track.trackName!.isEmpty) &&
            meta.text.isNotEmpty) {
          track.trackName = meta.text;
        }
        continue;
      }
      final length = _readVlq(bytes, pos, end);
      if (length == null) break;
      pos = length.next;
      if (length.value > end - pos) {
        // Unknown malformed meta: stop reading this track.
        pos = end;
        break;
      }
      final payload = pos;
      pos += length.value;
      final len = length.value;
      if (type == 0x51 && len >= 3) {
        final us =
            (bytes[payload] << 16) |
            (bytes[payload + 1] << 8) |
            bytes[payload + 2];
        if (us > 0) track.tempos.add(_TempoEvent(tick, us));
      } else if (type == 0x58 && len >= 2) {
        final sigNumerator = bytes[payload];
        final shift = bytes[payload + 1];
        if (sigNumerator > 0 &&
            shift <= 6 &&
            track.timeSignatureNumerator == null) {
          track.timeSignatureNumerator = sigNumerator;
          track.timeSignatureDenominator = 1 << shift;
        }
      }
      continue;
    }

    if (status == 0xF0 || status == 0xF7) {
      runningStatus = 0; // SysEx cancels running status
      final length = _readVlq(bytes, pos, end);
      if (length == null) break;
      pos = length.next;
      if (length.value > end - pos) {
        pos = end;
        break;
      }
      pos += length.value;
      continue;
    }

    if (status >= 0xF0) {
      // System common/realtime bytes do not belong in an SMF; skip them.
      runningStatus = 0;
      continue;
    }

    // Channel voice message (runningStatus already holds a channel status).
    runningStatus = status;
    final kind = status & 0xF0;
    final channel = status & 0x0F;
    final dataBytes = (kind == 0xC0 || kind == 0xD0) ? 1 : 2;
    if (pos + dataBytes > end) break;
    final data1 = bytes[pos++];
    final data2 = dataBytes == 2 ? bytes[pos++] : 0;
    if (channel == 9) continue; // channel 10 (1-based) is percussion
    final midi = data1 & 0x7F;
    final velocity = data2 & 0x7F;
    if (kind == 0x90 && velocity > 0) {
      final key = (channel << 8) | midi;
      (open[key] ??= <_OpenNote>[]).add(
        _OpenNote(tick, velocity, track.nextOrder()),
      );
    } else if (kind == 0x80 || kind == 0x90) {
      // Note off, or note on with velocity 0 (both are note-off in SMF).
      closeNote(channel, midi, tick);
    }
  }

  // Notes still sounding at the end of the track end at the track's last tick.
  final fallbackEnd = track.endTick > 0 ? track.endTick : tick;
  for (final entry in open.entries) {
    final midi = entry.key & 0xFF;
    for (final note in entry.value) {
      final endTick = fallbackEnd < note.startTick
          ? note.startTick
          : fallbackEnd;
      track.notes.add(
        _RawNote(midi, note.startTick, endTick, note.velocity, note.order),
      );
    }
  }
  if (tick > track.endTick) track.endTick = tick;
  return track;
}
