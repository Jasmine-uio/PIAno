import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:piano_app/song/midi_parser.dart';
import 'package:piano_app/song/song.dart';

void main() {
  group('2026-12 用户提供的 9 首 MIDI（真实文件导入回归）', () {
    Song parse(String name) {
      final file = File('test/fixtures/imported/$name');
      return parseMidi(file.readAsBytesSync(), fileName: '$name.mid');
    }

    test('01-06 都解析正确，但拍号元数据是 x/16（导出工具问题）', () {
      const expected =
          <
            String,
            ({int notes, int units, int minMidi, int maxMidi, int num, int den})
          >{
            '01_xiaoxingxing': (
              notes: 42,
              units: 42,
              minMidi: 60,
              maxMidi: 69,
              num: 4,
              den: 16,
            ),
            '02_huanlesong': (
              notes: 30,
              units: 30,
              minMidi: 60,
              maxMidi: 67,
              num: 4,
              den: 16,
            ),
            '03_liangzhilaohu': (
              notes: 32,
              units: 32,
              minMidi: 60,
              maxMidi: 69,
              num: 4,
              den: 16,
            ),
            '04_shengrikuaile': (
              notes: 24,
              units: 24,
              minMidi: 67,
              maxMidi: 79,
              num: 3,
              den: 16,
            ),
            '05_zhuiailisi': (
              notes: 28,
              units: 28,
              minMidi: 60,
              maxMidi: 76,
              num: 4,
              den: 16,
            ),
            '06_kanon': (
              notes: 26,
              units: 26,
              minMidi: 60,
              maxMidi: 72,
              num: 4,
              den: 16,
            ),
          };
      expected.forEach((name, e) {
        final song = parse('$name.mid');
        expect(song.notes.length, e.notes, reason: name);
        expect(song.totalUnits, e.units, reason: name);
        expect(song.minMidi, e.minMidi, reason: name);
        expect(song.maxMidi, e.maxMidi, reason: name);
        expect(song.timeSignatureNumerator, e.num, reason: name);
        expect(song.timeSignatureDenominator, e.den, reason: name);
        expect(song.fitsMode1, isTrue, reason: name);
        expect(song.outOfC3C6, isEmpty, reason: name);
        expect(song.outOf88, isEmpty, reason: name);
      });
    });

    test('08-10 带低音，只能模式三；全部仍在 88 键内', () {
      const expected =
          <
            String,
            ({int notes, int units, int minMidi, int maxMidi, int outC3C6})
          >{
            '08_jiyitingliu': (
              notes: 109,
              units: 54,
              minMidi: 41,
              maxMidi: 79,
              outC3C6: 18,
            ),
            '09_lies': (
              notes: 120,
              units: 62,
              minMidi: 38,
              maxMidi: 76,
              outC3C6: 47,
            ),
            '10_departures': (
              notes: 139,
              units: 77,
              minMidi: 43,
              maxMidi: 76,
              outC3C6: 22,
            ),
          };
      expected.forEach((name, e) {
        final song = parse('$name.mid');
        expect(song.notes.length, e.notes, reason: name);
        expect(song.totalUnits, e.units, reason: name);
        expect(song.minMidi, e.minMidi, reason: name);
        expect(song.maxMidi, e.maxMidi, reason: name);
        expect(song.outOfC3C6.length, e.outC3C6, reason: name);
        expect(song.timeSignatureNumerator, 4, reason: name);
        expect(song.timeSignatureDenominator, 4, reason: name);
        expect(song.fitsMode1, isFalse, reason: name);
        expect(song.fitsMode2, isFalse, reason: name);
        expect(song.fitsMode3, isTrue, reason: name);
        expect(song.outOf88, isEmpty, reason: name);
      });
    });
  });
}
