import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:piano_app/song/midi_parser.dart';
import 'package:piano_app/song/musicxml_parser.dart';
import 'package:piano_app/song/song.dart';

void main() {
  group('parseMidi – 用户测试曲（畸形 FF 03 track name）', () {
    late Uint8List fixtureBytes;
    late Song song;

    setUpAll(() {
      fixtureBytes = File('test/fixtures/test_c4_c6.mid').readAsBytesSync();
      song = parseMidi(
        fixtureBytes,
        fileName: '测试曲_C4-C6.mid.smf',
        id: 'test-c4-c6',
      );
    });

    test('fixture 与 assets 副本字节一致', () {
      final assetBytes = File('assets/songs/test_c4_c6.mid').readAsBytesSync();
      expect(assetBytes, fixtureBytes);
      expect(fixtureBytes.length, 362);
    });

    test('元数据：标题/速度/拍号/格式/id', () {
      expect(song.id, 'test-c4-c6');
      // 畸形 track name 仍被完整读出：UTF-8 文本到 0x00 为止。
      expect(song.title, '测试曲 C4-C6');
      expect(song.sourceFileName, '测试曲_C4-C6.mid.smf');
      expect(song.format, 'midi');
      expect(song.bpm, closeTo(100, 1e-9));
      expect(song.timeSignatureNumerator, 4);
      expect(song.timeSignatureDenominator, 4);
      expect(song.sheetXml, isNull);
      expect(song.hasSheet, isFalse);
      expect(song.importedAtMs, greaterThan(0));
    });

    test('统计：35 notes / 23 units / 5 个和弦（3,3,3,4,4）', () {
      expect(song.notes.length, 35);
      expect(song.noteCount, 35);
      expect(song.units.length, 23);
      expect(song.totalUnits, 23);
      final chords = song.units.where((unit) => unit.isChord).toList();
      expect(chords.length, 5);
      expect(chords.map((unit) => unit.noteIndices.length).toList(), <int>[
        3,
        3,
        3,
        4,
        4,
      ]);
    });

    test('每个音符的 (midi, startMs, durationMs) 与手算一致', () {
      const expected = <List<int>>[
        [60, 0, 600],
        [64, 600, 600],
        [67, 1200, 600],
        [72, 1800, 600],
        [60, 2400, 1200],
        [64, 2400, 1200],
        [67, 2400, 1200],
        [65, 3600, 1200],
        [69, 3600, 1200],
        [72, 3600, 1200],
        [62, 4800, 600],
        [65, 5400, 600],
        [69, 6000, 600],
        [74, 6600, 600],
        [67, 7200, 1200],
        [71, 7200, 1200],
        [74, 7200, 1200],
        [60, 8400, 1200],
        [64, 8400, 1200],
        [67, 8400, 1200],
        [72, 8400, 1200],
        [76, 9600, 600],
        [74, 10200, 600],
        [72, 10800, 600],
        [67, 11400, 600],
        [69, 12000, 600],
        [71, 12600, 600],
        [72, 13200, 600],
        [74, 13800, 600],
        [76, 14400, 1200],
        [84, 15600, 1200],
        [60, 16800, 2400],
        [64, 16800, 2400],
        [67, 16800, 2400],
        [72, 16800, 2400],
      ];
      expect(song.notes.length, expected.length);
      for (var i = 0; i < expected.length; i++) {
        final note = song.notes[i];
        expect(
          <int>[note.midi, note.startMs, note.durationMs],
          expected[i],
          reason: 'note #$i (${pitchName(note.midi)})',
        );
        expect(note.velocity, 80, reason: 'note #$i velocity');
        expect(note.endMs, note.startMs + note.durationMs);
      }
    });

    test('单元划分与和弦位置', () {
      expect(song.units.map((unit) => unit.startMs).toList(), <int>[
        0, 600, 1200, 1800, 2400, 3600, 4800, 5400, 6000, 6600, //
        7200, 8400, 9600, 10200, 10800, 11400, 12000, 12600, 13200, //
        13800, 14400, 15600, 16800,
      ]);
      expect(song.units.map((unit) => unit.noteIndices.length).toList(), <int>[
        1,
        1,
        1,
        1,
        3,
        3,
        1,
        1,
        1,
        1,
        3,
        4,
        1,
        1,
        1,
        1,
        1,
        1,
        1,
        1,
        1,
        1,
        4,
      ]);
      // 5 个和弦单元：2400 / 3600 / 7200 / 8400 / 16800 ms。
      expect(
        song.units
            .where((unit) => unit.isChord)
            .map((unit) => unit.startMs)
            .toList(),
        <int>[2400, 3600, 7200, 8400, 16800],
      );
      List<int> chordMidis(int unitIndex) => song.units[unitIndex].noteIndices
          .map((index) => song.notes[index].midi)
          .toList();
      // C4-E4-G4 / F4-A4-C5 / G4-B4-D5 / C4-E4-G4-C5 / C4-E4-G4-C5
      expect(chordMidis(4), <int>[60, 64, 67]);
      expect(chordMidis(5), <int>[65, 69, 72]);
      expect(chordMidis(10), <int>[67, 71, 74]);
      expect(chordMidis(11), <int>[60, 64, 67, 72]);
      expect(chordMidis(22), <int>[60, 64, 67, 72]);
    });

    test('unit / note 索引不变量', () {
      final covered = <int>[];
      for (var position = 0; position < song.units.length; position++) {
        final unit = song.units[position];
        expect(unit.index, position);
        expect(unit.startMs, song.notes[unit.noteIndices.first].startMs);
        expect(unit.noteIndices, isNotEmpty);
        for (var i = 0; i < unit.noteIndices.length; i++) {
          final noteIndex = unit.noteIndices[i];
          if (i > 0) {
            expect(noteIndex, greaterThan(unit.noteIndices[i - 1]));
          }
          expect(song.notes[noteIndex].unitIndex, position);
          expect(
            (song.notes[noteIndex].startMs - unit.startMs).abs(),
            lessThanOrEqualTo(25),
          );
          covered.add(noteIndex);
        }
      }
      expect(covered, List<int>.generate(35, (i) => i));
      // 音符按 onset 升序排列。
      for (var i = 1; i < song.notes.length; i++) {
        expect(
          song.notes[i].startMs,
          greaterThanOrEqualTo(song.notes[i - 1].startMs),
        );
      }
    });

    test('音域 60–84、时长 19200ms、小节与模式适配', () {
      expect(song.minMidi, 60);
      expect(song.maxMidi, 84);
      expect(song.durationMs, 19200);
      expect(song.notes.last.endMs, 19200);
      // bpm 100、4/4 → 一小节 2400 ms。
      expect(song.barMs, closeTo(2400, 1e-9));
      expect(song.notes[0].measure, 1);
      expect(song.notes[4].measure, 2); // 2400 ms
      expect(song.notes[10].measure, 3); // 4800 ms
      expect(song.notes[14].measure, 4); // 7200 ms
      expect(song.notes[21].measure, 5); // 9600 ms
      expect(song.notes[25].measure, 6); // 12000 ms
      expect(song.notes[29].measure, 7); // 14400 ms
      expect(song.notes[31].measure, 8); // 16800 ms
      expect(song.measureForMs(0), 1);
      expect(song.measureForMs(2399), 1);
      expect(song.measureForMs(2400), 2);
      expect(song.measureForMs(19200), 9);
      expect(song.mode1Bases, <int>[60]);
      expect(song.fitsMode1, isTrue);
      expect(song.fitsMode2, isTrue);
      expect(song.fitsMode3, isTrue);
      expect(song.outOfC3C6, isEmpty);
      expect(song.outOf88, isEmpty);
    });

    test('JSON 往返保持不变', () {
      final decoded = Song.fromJson(song.toJson());
      expect(decoded.toJson(), song.toJson());
      expect(decoded.title, '测试曲 C4-C6');
      expect(decoded.notes.length, 35);
      expect(decoded.units.length, 23);
    });

    test('截断的文件不会抛异常（容错）', () {
      final truncated = Uint8List.sublistView(fixtureBytes, 0, 120);
      expect(
        () => parseMidi(truncated, fileName: 'truncated.mid'),
        returnsNormally,
      );
    });
  });

  group('parseMidi – 构造的 format 1 MIDI（running status / 变速 / 鼓轨）', () {
    late Song song;

    setUpAll(() {
      final conductor = <int>[
        ..._vlq(0), 0xFF, 0x51, 0x03, 0x07, 0xA1, 0x20, // 500000 us = 120 bpm
        ..._vlq(0), 0xFF, 0x58, 0x04, 0x03, 0x02, 0x18, 0x08, // 3/4
        ..._vlq(0), 0xFF, 0x03, 0x09, ...ascii.encode('Mini Test'),
        ..._vlq(960), 0xFF, 0x51, 0x03, 0x03, 0xD0, 0x90, // 250000 us = 240 bpm
        ..._vlq(0), 0xFF, 0x2F, 0x00,
      ];
      final piano = <int>[
        ..._vlq(0), 0x90, 0x3C, 0x64, // C4 on, vel 100
        ..._vlq(0), 0x90, 0x40, 0x5A, // E4 on, vel 90
        ..._vlq(480), 0x3C, 0x00, // running status: note on vel 0 = off
        ..._vlq(0), 0x80, 0x40, 0x00, // E4 off
        ..._vlq(0), 0x90, 0x43, 0x50, // G4 on
        ..._vlq(480), 0x43, 0x00, // G4 off (running status)
        ..._vlq(0), 0x90, 0x48, 0x50, // C5 on (tick 960)
        ..._vlq(0), 0x90, 0x4C, 0x50, // E5 on (tick 960)
        ..._vlq(480), 0x48, 0x00, // C5 off (running)
        ..._vlq(0), 0x4C, 0x00, // E5 off (running)
        ..._vlq(0), 0x90, 0x4A, 0x50, // D5 on (tick 1440)
        ..._vlq(240), 0x4A, 0x00, // D5 off (tick 1680, running)
        ..._vlq(0), 0xFF, 0x2F, 0x00,
      ];
      final drums = <int>[
        ..._vlq(0), 0x99, 0x24, 0x64, // channel 10 kick: ignored
        ..._vlq(120), 0x89, 0x24, 0x00,
        ..._vlq(0), 0xFF, 0x2F, 0x00,
      ];
      final bytes = <int>[
        ..._smfHeader(format: 1, trackCount: 3),
        ..._trackChunk(conductor),
        ..._trackChunk(piano),
        ..._trackChunk(drums),
      ];
      song = parseMidi(
        Uint8List.fromList(bytes),
        fileName: 'mini.mid',
        id: 'mini',
      );
    });

    test('元数据', () {
      expect(song.title, 'Mini Test');
      expect(song.bpm, closeTo(120, 1e-9));
      expect(song.timeSignatureNumerator, 3);
      expect(song.timeSignatureDenominator, 4);
      expect(song.format, 'midi');
      expect(song.id, 'mini');
    });

    test('音符（tempo 变化后的时间换算、鼓轨被忽略）', () {
      // 0–960 tick @120bpm = 0–1000 ms；之后 @240bpm = 每 480 tick 250 ms。
      const expected = <List<int>>[
        [60, 0, 500, 100],
        [64, 0, 500, 90],
        [67, 500, 500, 80],
        [72, 1000, 250, 80],
        [76, 1000, 250, 80],
        [74, 1250, 125, 80],
      ];
      expect(song.notes.length, expected.length);
      for (var i = 0; i < expected.length; i++) {
        final note = song.notes[i];
        expect(
          <int>[note.midi, note.startMs, note.durationMs, note.velocity],
          expected[i],
          reason: 'note #$i',
        );
      }
      expect(
        song.notes.where((note) => note.midi == 36),
        isEmpty,
        reason: 'channel 10 percussion must be ignored',
      );
    });

    test('单元、音域、时长、小节', () {
      expect(song.units.length, 4);
      expect(song.units.map((unit) => unit.startMs).toList(), <int>[
        0,
        500,
        1000,
        1250,
      ]);
      expect(song.units.map((unit) => unit.noteIndices.length).toList(), <int>[
        2,
        1,
        2,
        1,
      ]);
      expect(song.minMidi, 60);
      expect(song.maxMidi, 76);
      expect(song.durationMs, 1375);
      // bpm 120、3/4 → 一小节 1500 ms。
      expect(song.barMs, closeTo(1500, 1e-9));
      expect(song.notes.map((note) => note.measure).toSet(), <int>{1});
    });
  });

  group('parseMidi – 畸形 ASCII track name / format 0 / 错误处理', () {
    test('缺少长度字节的纯 ASCII track name 也能读出', () {
      // FF 03 之后直接是 'A' 'B' 'C'，没有 VLQ 长度；0x41 被误读成 65。
      final body = <int>[
        // 文本后的 0x00 既是终止符也是下一个事件的 delta（不消费）：
        ..._vlq(0), 0xFF, 0x03, 0x41, 0x42, 0x43, 0x00,
        0x90, 0x3C, 0x50,
        ..._vlq(480), 0x80, 0x3C, 0x00,
        ..._vlq(0), 0xFF, 0x2F, 0x00,
      ];
      final bytes = Uint8List.fromList(<int>[
        ..._smfHeader(format: 0, trackCount: 1),
        ..._trackChunk(body),
      ]);
      final song = parseMidi(bytes, fileName: 'abc.mid', id: 'abc');
      expect(song.title, 'ABC');
      expect(song.notes.length, 1);
      expect(song.notes.single.midi, 60);
      expect(song.notes.single.startMs, 0);
      expect(song.notes.single.durationMs, 500);
    });

    test('format 0：无 tempo/拍号/曲名时使用默认值', () {
      final body = <int>[
        ..._vlq(0),
        0x90,
        0x3C,
        0x50,
        ..._vlq(480),
        0x80,
        0x3C,
        0x00,
        ..._vlq(0),
        0xFF,
        0x2F,
        0x00,
      ];
      final bytes = Uint8List.fromList(<int>[
        ..._smfHeader(format: 0, trackCount: 1),
        ..._trackChunk(body),
      ]);
      final song = parseMidi(bytes, fileName: 'demo_song.mid', id: 'demo');
      expect(song.title, 'demo_song');
      expect(song.bpm, closeTo(120, 1e-9));
      expect(song.timeSignatureNumerator, 4);
      expect(song.timeSignatureDenominator, 4);
      expect(song.notes.length, 1);
      expect(song.notes.single.midi, 60);
      expect(song.notes.single.startMs, 0);
      expect(song.notes.single.durationMs, 500);
      expect(song.durationMs, 500);
      expect(song.units.length, 1);
      // C4 同时落在 C3–C5 与 C4–C6 两个模式 1 窗口内。
      expect(song.mode1Bases, <int>[48, 60]);
      expect(song.fitsMode1, isTrue);
    });

    test('拒绝非 MIDI / 过短数据', () {
      expect(
        () => parseMidi(Uint8List(0), fileName: 'x.mid'),
        throwsFormatException,
      );
      expect(
        () => parseMidi(
          Uint8List.fromList(ascii.encode('not a midi file')),
          fileName: 'x.mid',
        ),
        throwsFormatException,
      );
      expect(
        () => parseMidi(
          Uint8List.fromList(ascii.encode('MThd but much too short')),
          fileName: 'x.mid',
        ),
        throwsFormatException,
      );
    });

    test('只有鼓轨（通道 10）时抛出 FormatException', () {
      final drums = <int>[
        ..._vlq(0),
        0x99,
        0x24,
        0x64,
        ..._vlq(480),
        0x89,
        0x24,
        0x00,
        ..._vlq(0),
        0xFF,
        0x2F,
        0x00,
      ];
      final bytes = Uint8List.fromList(<int>[
        ..._smfHeader(format: 0, trackCount: 1),
        ..._trackChunk(drums),
      ]);
      expect(
        () => parseMidi(bytes, fileName: 'drums.mid'),
        throwsFormatException,
      );
    });

    test('format 2 不支持', () {
      final body = <int>[
        ..._vlq(0),
        0x90,
        0x3C,
        0x50,
        ..._vlq(480),
        0x80,
        0x3C,
        0x00,
        ..._vlq(0),
        0xFF,
        0x2F,
        0x00,
      ];
      final bytes = Uint8List.fromList(<int>[
        ..._smfHeader(format: 2, trackCount: 1),
        ..._trackChunk(body),
      ]);
      expect(() => parseMidi(bytes, fileName: 'x.mid'), throwsFormatException);
    });
  });

  group('parseMusicXml – 双声部 fixture', () {
    late String fixtureXml;
    late Song song;

    setUpAll(() {
      fixtureXml = File('test/fixtures/simple.musicxml').readAsStringSync();
      song = parseMusicXml(
        fixtureXml,
        fileName: 'simple.musicxml',
        id: 'mx-simple',
      );
    });

    test('元数据与原始 xml 保留', () {
      expect(song.id, 'mx-simple');
      expect(song.title, '测试 MusicXML');
      expect(song.sourceFileName, 'simple.musicxml');
      expect(song.format, 'musicxml');
      expect(song.bpm, closeTo(120, 1e-9));
      expect(song.timeSignatureNumerator, 4);
      expect(song.timeSignatureDenominator, 4);
      expect(song.hasSheet, isTrue);
      expect(song.sheetXml, fixtureXml);
    });

    test('10 个音符：多 part 合并、chord、rest、forward、tie、backup', () {
      const expected = <List<int>>[
        [48, 0, 2000, 1], // C3 whole (part 2), measure 1
        [60, 0, 500, 1], // C4 (part 1) + E4 chord
        [64, 0, 500, 1],
        [62, 1250, 750, 1], // D4 after rest + forward
        [43, 2000, 1000, 2], // G2, measure 2
        [52, 2000, 2000, 2], // E3, voice 2 after <backup>
        [69, 2000, 1000, 2], // A4, two tied quarters merged
        [48, 3000, 1000, 2], // C3
        [71, 3000, 500, 2], // B4
        [72, 3500, 500, 2], // C5
      ];
      expect(song.notes.length, expected.length);
      for (var i = 0; i < expected.length; i++) {
        final note = song.notes[i];
        expect(
          <int>[note.midi, note.startMs, note.durationMs, note.measure],
          expected[i],
          reason: 'note #$i (${pitchName(note.midi)})',
        );
        expect(note.velocity, 80);
      }
    });

    test('单元：5 个（3 个和弦），音域/时长正确', () {
      expect(song.units.length, 5);
      expect(song.units.map((unit) => unit.startMs).toList(), <int>[
        0,
        1250,
        2000,
        3000,
        3500,
      ]);
      expect(song.units.map((unit) => unit.noteIndices.length).toList(), <int>[
        3,
        1,
        3,
        2,
        1,
      ]);
      expect(song.units.where((unit) => unit.isChord).length, 3);
      expect(song.minMidi, 43);
      expect(song.maxMidi, 72);
      expect(song.durationMs, 4000);
      for (var position = 0; position < song.units.length; position++) {
        final unit = song.units[position];
        expect(unit.index, position);
        for (final noteIndex in unit.noteIndices) {
          expect(song.notes[noteIndex].unitIndex, position);
        }
      }
    });
  });

  group('parseMusicXml – 内联小样与错误处理', () {
    test('metronome 速度回退、alter 变音、文件名回退标题', () {
      final xml = _inlineScore('''
    <measure number="1">
      <attributes>
        <divisions>4</divisions>
        <time><beats>4</beats><beat-type>4</beat-type></time>
      </attributes>
      <direction>
        <direction-type>
          <metronome><beat-unit>half</beat-unit><per-minute>60</per-minute></metronome>
        </direction-type>
      </direction>
      <note><pitch><step>C</step><alter>1</alter><octave>4</octave></pitch><duration>4</duration><voice>1</voice></note>
      <note><pitch><step>G</step><octave>4</octave></pitch><duration>12</duration><voice>1</voice></note>
    </measure>''');
      final song = parseMusicXml(
        xml,
        fileName: 'inline_score.xml',
        id: 'inline',
      );
      expect(song.title, 'inline_score');
      expect(song.bpm, closeTo(120, 1e-9)); // half=60 → quarter=120
      expect(song.sheetXml, xml);
      expect(song.notes.length, 2);
      expect(song.notes[0].midi, 61); // C#4
      expect(song.notes[0].startMs, 0);
      expect(song.notes[0].durationMs, 500);
      expect(song.notes[1].midi, 67); // G4
      expect(song.notes[1].startMs, 500);
      expect(song.notes[1].durationMs, 1500);
      expect(song.durationMs, 2000);
      expect(song.units.length, 2);
    });

    test('整小节休止（无 duration）占满小节', () {
      final xml = _inlineScore('''
    <measure number="1">
      <attributes>
        <divisions>1</divisions>
        <time><beats>4</beats><beat-type>4</beat-type></time>
      </attributes>
      <note><rest measure="yes"/><voice>1</voice></note>
    </measure>
    <measure number="2">
      <note><pitch><step>C</step><octave>4</octave></pitch><duration>1</duration><voice>1</voice></note>
    </measure>''');
      final song = parseMusicXml(xml, fileName: 'rest.xml', id: 'rest');
      expect(song.bpm, closeTo(120, 1e-9)); // default tempo
      expect(song.notes.length, 1);
      expect(song.notes.single.midi, 60);
      expect(song.notes.single.startMs, 2000);
      expect(song.notes.single.durationMs, 500);
      expect(song.notes.single.measure, 2);
      expect(song.durationMs, 2500);
    });

    test('非法 XML / score-timewise / 无音符 均抛 FormatException', () {
      expect(
        () => parseMusicXml('<score-partwise><part>', fileName: 'bad.xml'),
        throwsFormatException,
      );
      expect(
        () => parseMusicXml(
          '<score-timewise version="3.1"><part-list/></score-timewise>',
          fileName: 'timewise.xml',
        ),
        throwsFormatException,
      );
      expect(
        () => parseMusicXml('<html></html>', fileName: 'html.xml'),
        throwsFormatException,
      );
      expect(
        () => parseMusicXml(
          '<score-partwise version="3.1"><part-list/></score-partwise>',
          fileName: 'empty.xml',
        ),
        throwsFormatException,
      );
      final restsOnly = _inlineScore('''
    <measure number="1">
      <attributes><divisions>1</divisions></attributes>
      <note><rest/><duration>4</duration></note>
    </measure>''');
      expect(
        () => parseMusicXml(restsOnly, fileName: 'rests.xml'),
        throwsFormatException,
      );
    });
  });
}

// ---------------------------------------------------------------------------
// Test helpers: a minimal Standard MIDI File writer.
// ---------------------------------------------------------------------------

/// Variable-length quantity, big-endian, high bit set on all but the last byte.
List<int> _vlq(int value) {
  final bytes = <int>[value & 0x7F];
  var remaining = value >> 7;
  while (remaining > 0) {
    bytes.insert(0, (remaining & 0x7F) | 0x80);
    remaining >>= 7;
  }
  return bytes;
}

List<int> _smfHeader({
  required int format,
  required int trackCount,
  int division = 480,
}) => <int>[
  ...ascii.encode('MThd'),
  0x00,
  0x00,
  0x00,
  0x06,
  0x00,
  format,
  (trackCount >> 8) & 0xFF,
  trackCount & 0xFF,
  (division >> 8) & 0xFF,
  division & 0xFF,
];

List<int> _trackChunk(List<int> body) {
  final length = body.length;
  return <int>[
    ...ascii.encode('MTrk'),
    (length >> 24) & 0xFF,
    (length >> 16) & 0xFF,
    (length >> 8) & 0xFF,
    length & 0xFF,
    ...body,
  ];
}

String _inlineScore(String measures) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<score-partwise version="3.1">\n'
    '  <part-list><score-part id="P1"><part-name>P</part-name></score-part></part-list>\n'
    '  <part id="P1">\n'
    '$measures\n'
    '  </part>\n'
    '</score-partwise>\n';
