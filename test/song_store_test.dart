import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:piano_app/song/midi_parser.dart';
import 'package:piano_app/song/song.dart';
import 'package:piano_app/song/song_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('SongStore', () {
    test('空存储返回空列表（不抛异常）', () async {
      const store = SongStore();
      expect(await store.loadAll(), isEmpty);
    });

    test('保存/读取：最新保存的在前，字段与 sheetXml 完整往返', () async {
      const store = SongStore();
      final first = _song('a', importedAtMs: 1000);
      final second = _song(
        'b',
        importedAtMs: 2000,
        sheetXml: '<score-partwise/>',
      );
      await store.save(first);
      await store.save(second);

      final loaded = await store.loadAll();
      expect(loaded.map((song) => song.id).toList(), <String>['b', 'a']);
      expect(loaded[0].toJson(), second.toJson());
      expect(loaded[1].toJson(), first.toJson());
      expect(loaded[0].sheetXml, '<score-partwise/>');
      expect(loaded[0].hasSheet, isTrue);
      expect(loaded[1].sheetXml, isNull);
      expect(loaded[1].notes.length, 3);
      expect(loaded[1].units.length, 2);
    });

    test('保存到 whale_songs_v1，内容为带 version 的 JSON 文档', () async {
      const store = SongStore();
      await store.save(_song('a'));
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(SongStore.defaultStorageKey);
      expect(raw, isNotNull);
      final decoded = jsonDecode(raw!) as Map<String, dynamic>;
      expect(decoded['version'], 1);
      expect((decoded['songs'] as List).length, 1);
      expect(((decoded['songs'] as List).first as Map)['id'], 'a');
    });

    test('同一 id 再次保存会替换旧条目并移到最前（不重复）', () async {
      const store = SongStore();
      await store.save(_song('a', title: '旧标题'));
      await store.save(_song('b'));
      await store.save(_song('a', title: '新标题', importedAtMs: 3000));

      final loaded = await store.loadAll();
      expect(loaded.map((song) => song.id).toList(), <String>['a', 'b']);
      expect(loaded.length, 2);
      expect(loaded.first.title, '新标题');
      expect(loaded.first.importedAtMs, 3000);
    });

    test('delete 删除指定曲目；删除不存在的 id 无副作用', () async {
      const store = SongStore();
      await store.save(_song('a'));
      await store.save(_song('b'));
      await store.save(_song('c'));
      await store.delete('b');
      expect((await store.loadAll()).map((song) => song.id).toList(), <String>[
        'c',
        'a',
      ]);
      await store.delete('does-not-exist');
      expect((await store.loadAll()).map((song) => song.id).toList(), <String>[
        'c',
        'a',
      ]);
      await store.delete('a');
      await store.delete('c');
      expect(await store.loadAll(), isEmpty);
    });

    test('clear 清空整个曲目库', () async {
      const store = SongStore();
      await store.save(_song('a'));
      await store.save(_song('b'));
      await store.clear();
      expect(await store.loadAll(), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(SongStore.defaultStorageKey), isNull);
    });

    test('自定义 storageKey 与其他 key 隔离', () async {
      const defaultStore = SongStore();
      const otherStore = SongStore(storageKey: 'whale_songs_test');
      await defaultStore.save(_song('a'));
      await otherStore.save(_song('z'));
      expect((await defaultStore.loadAll()).map((s) => s.id).toList(), ['a']);
      expect((await otherStore.loadAll()).map((s) => s.id).toList(), ['z']);
    });

    test('损坏的 JSON 视为空库，不抛异常，之后仍可正常保存', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        SongStore.defaultStorageKey: 'not json at all {{{',
      });
      const store = SongStore();
      expect(await store.loadAll(), isEmpty);

      await store.save(_song('a'));
      expect((await store.loadAll()).map((s) => s.id).toList(), ['a']);
    });

    test('未知结构视为空库', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        SongStore.defaultStorageKey: jsonEncode(<String, dynamic>{
          'version': 1,
          'songs': 'nope',
        }),
      });
      expect(await const SongStore().loadAll(), isEmpty);

      SharedPreferences.setMockInitialValues(<String, Object>{
        SongStore.defaultStorageKey: jsonEncode(<String, dynamic>{
          'hello': 'world',
        }),
      });
      expect(await const SongStore().loadAll(), isEmpty);
    });

    test('坏条目被跳过，好条目保留；重复 id 只保留第一条', () async {
      final good = _song('good', importedAtMs: 500);
      final duplicate = _song('good', title: '重复');
      SharedPreferences.setMockInitialValues(<String, Object>{
        SongStore.defaultStorageKey: jsonEncode(<String, dynamic>{
          'version': 1,
          'songs': <dynamic>[
            good.toJson(),
            'garbage entry',
            42,
            <String, dynamic>{'id': 'broken'},
            <String, dynamic>{
              'id': 'bad-notes',
              'title': 'x',
              'notes': 'oops',
              'units': <dynamic>[],
            },
            duplicate.toJson(),
          ],
        }),
      });
      final loaded = await const SongStore().loadAll();
      expect(loaded.map((song) => song.id).toList(), <String>['good']);
      expect(loaded.single.importedAtMs, 500);
      expect(loaded.single.toJson(), good.toJson());
    });

    test('兼容裸数组格式（无 version 包裹）', () async {
      final song = _song('bare');
      SharedPreferences.setMockInitialValues(<String, Object>{
        SongStore.defaultStorageKey: jsonEncode(<dynamic>[song.toJson()]),
      });
      final loaded = await const SongStore().loadAll();
      expect(loaded.length, 1);
      expect(loaded.single.id, 'bare');
      expect(loaded.single.toJson(), song.toJson());
    });

    test('端到端：解析测试曲 → 保存 → 读取，结果一致', () async {
      final bytes = File('test/fixtures/test_c4_c6.mid').readAsBytesSync();
      final song = parseMidi(
        bytes,
        fileName: '测试曲_C4-C6.mid.smf',
        id: 'fixture-c4-c6',
      );
      const store = SongStore();
      await store.save(song);

      final loaded = await store.loadAll();
      expect(loaded.length, 1);
      final restored = loaded.single;
      expect(restored.toJson(), song.toJson());
      expect(restored.title, '测试曲 C4-C6');
      expect(restored.notes.length, 35);
      expect(restored.units.length, 23);
      expect(restored.fitsMode1, isTrue);
      expect(restored.fitsMode2, isTrue);
      expect(restored.fitsMode3, isTrue);
      expect(restored.durationMs, 19200);
    });
  });
}

Song _song(
  String id, {
  String? title,
  int importedAtMs = 1000,
  String? sheetXml,
}) => Song(
  id: id,
  title: title ?? '曲目 $id',
  sourceFileName: '$id.mid',
  format: sheetXml == null ? 'midi' : 'musicxml',
  bpm: 100,
  timeSignatureNumerator: 4,
  timeSignatureDenominator: 4,
  durationMs: 1000,
  notes: const <SongNote>[
    SongNote(
      midi: 60,
      startMs: 0,
      durationMs: 500,
      velocity: 80,
      unitIndex: 0,
      measure: 1,
    ),
    SongNote(
      midi: 64,
      startMs: 0,
      durationMs: 500,
      velocity: 90,
      unitIndex: 0,
      measure: 1,
    ),
    SongNote(
      midi: 67,
      startMs: 500,
      durationMs: 500,
      velocity: 80,
      unitIndex: 1,
      measure: 1,
    ),
  ],
  units: const <SongUnit>[
    SongUnit(index: 0, startMs: 0, noteIndices: <int>[0, 1]),
    SongUnit(index: 1, startMs: 500, noteIndices: <int>[2]),
  ],
  minMidi: 60,
  maxMidi: 67,
  sheetXml: sheetXml,
  importedAtMs: importedAtMs,
);
