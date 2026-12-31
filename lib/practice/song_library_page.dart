import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../song/midi_parser.dart';
import '../song/musicxml_parser.dart';
import '../song/song.dart';
import '../song/song_store.dart';
import 'practice_page.dart';
import 'song_test_page.dart';

/// Song library: bundled test song + imported MIDI/MusicXML, with mode-fit
/// tags and an out-of-range compatibility hint.
class SongLibraryPage extends StatefulWidget {
  const SongLibraryPage({super.key});

  @override
  State<SongLibraryPage> createState() => _SongLibraryPageState();
}

class _SongLibraryPageState extends State<SongLibraryPage> {
  /// Bundled files are parsed with the same MIDI importer as user files, so
  /// the library doubles as a regression rack for real-world MIDI files.
  static const List<({String id, String asset, String fileName})>
  _bundledSongs = [
    (
      id: 'bundled_test_c4_c6',
      asset: 'assets/songs/test_c4_c6.mid',
      fileName: '测试曲_C4-C6.mid.smf',
    ),
    (
      id: 'bundled_06_kanon_chords',
      asset: 'assets/songs/chords/06_kanon_c_chords.mid',
      fileName: '06_卡农_C调和弦版.mid',
    ),
    (
      id: 'bundled_09_lies_chords',
      asset: 'assets/songs/chords/09_lies_c_chords.mid',
      fileName: '09_Lies_C调和弦版.mid',
    ),
    (
      id: 'bundled_10_departures_chords',
      asset: 'assets/songs/chords/10_departures_c_chords.mid',
      fileName: '10_Departures_C调和弦版.mid',
    ),
    (
      id: 'bundled_11_time_to_love',
      asset: 'assets/songs/chords/11_time_to_love_sheet.mid',
      fileName: '11_Time to Love · 原谱版.mid',
    ),
    (
      id: 'bundled_12_ghiblian_magic',
      asset: 'assets/songs/chords/12_ghiblian_magic_c.mid',
      fileName: '12_Ghiblian_Magic_C调.mid',
    ),
    (
      id: 'bundled_01_xiaoxingxing',
      asset: 'assets/songs/imported/01_xiaoxingxing.mid',
      fileName: '01_小星星.mid',
    ),
    (
      id: 'bundled_02_huanlesong',
      asset: 'assets/songs/imported/02_huanlesong.mid',
      fileName: '02_欢乐颂.mid',
    ),
    (
      id: 'bundled_03_liangzhilaohu',
      asset: 'assets/songs/imported/03_liangzhilaohu.mid',
      fileName: '03_两只老虎.mid',
    ),
    (
      id: 'bundled_04_shengrikuaile',
      asset: 'assets/songs/imported/04_shengrikuaile.mid',
      fileName: '04_生日快乐.mid',
    ),
    (
      id: 'bundled_05_zhuiailisi',
      asset: 'assets/songs/imported/05_zhuiailisi.mid',
      fileName: '05_致爱丽丝开头.mid',
    ),
    (
      id: 'bundled_06_kanon',
      asset: 'assets/songs/imported/06_kanon.mid',
      fileName: '06_卡农简化.mid',
    ),
    (
      id: 'bundled_08_jiyitingliu',
      asset: 'assets/songs/imported/08_jiyitingliu.mid',
      fileName: '08_JiYiTingLiu_theme.mid',
    ),
    (
      id: 'bundled_09_lies',
      asset: 'assets/songs/imported/09_lies.mid',
      fileName: '09_Lies_theme.mid',
    ),
    (
      id: 'bundled_10_departures',
      asset: 'assets/songs/imported/10_departures.mid',
      fileName: '10_Departures_theme.mid',
    ),
  ];

  static Set<String> get _bundledIds => {
    for (final item in _bundledSongs) item.id,
  };

  final SongStore _store = const SongStore();
  List<Song> _songs = const [];
  bool _loading = true;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    final saved = await _store.loadAll();
    final byId = {for (final song in saved) song.id: song};
    final songs = <Song>[];
    // Bundled test songs first (fixed order), then user-imported songs.
    for (final item in _bundledSongs) {
      // Always re-read bundled assets so app updates to a built-in song are
      // picked up; fall back to the saved copy only if the asset fails.
      final existing = byId[item.id];
      final bundled = await _loadBundled(item);
      final song = bundled ?? existing;
      if (song != null) {
        songs.add(song);
        if (bundled != null) unawaited(_store.save(bundled));
      }
    }
    for (final song in saved) {
      if (!songs.any((item) => item.id == song.id)) songs.add(song);
    }
    if (!mounted) return;
    setState(() {
      _songs = songs;
      _loading = false;
    });
  }

  Future<Song?> _loadBundled(
    ({String id, String asset, String fileName}) item,
  ) async {
    try {
      final data = await rootBundle.load(item.asset);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      return parseMidi(bytes, fileName: item.fileName, id: item.id);
    } catch (_) {
      return null;
    }
  }

  Future<void> _import() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['mid', 'midi', 'smf', 'xml', 'musicxml'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        _snack('没有读取到文件内容，请重试');
        return;
      }
      final name = file.name;
      final lower = name.toLowerCase();
      final id = 'import_${DateTime.now().microsecondsSinceEpoch}';
      final Song song;
      if (lower.endsWith('.xml') || lower.endsWith('.musicxml')) {
        song = parseMusicXml(
          utf8.decode(bytes, allowMalformed: true),
          fileName: name,
          id: id,
        );
      } else {
        song = parseMidi(bytes, fileName: name, id: id);
      }
      await _store.save(song);
      await _load();
      if (!mounted) return;
      _snack('已导入《${song.title}》');
    } catch (error) {
      if (!mounted) return;
      _snack('导入失败：$error');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _openTest(Song song) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => SongTestPage(song: song)));
  }

  void _openSong(Song song) {
    if (!song.fitsMode1 && !song.fitsMode2 && !song.fitsMode3) {
      _snack('这首曲子的音域超出 88 键（A0–C8），当前无法练习');
      return;
    }
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => PracticePage(song: song)));
  }

  Future<void> _showCompatibility(Song song) async {
    final out = song.outOfC3C6;
    final out88 = song.outOf88;
    final lines = <String>[];
    if (out.isEmpty && out88.isEmpty) {
      lines.add('全部音符都在 C3–C6 内，模式一/二/三均可使用。');
    } else {
      if (out.isNotEmpty) {
        lines.add('超出 C3–C6 的音符（${out.length} 个）：');
        for (final item in out.take(12)) {
          lines.add('  第 ${item.measure} 小节 · ${item.pitch}');
        }
        if (out.length > 12) lines.add('  … 还有 ${out.length - 12} 个');
        lines.add('');
        lines.add('这些音在模式一/二中没有圆环提示；模式三会按完整 88 键显示。');
        lines.add('建议：可在外部把超范围小节整体降八度后重新导入；本版本不会静默移调，也不会自动改写谱面。');
      }
      if (out88.isNotEmpty) {
        lines.add('');
        lines.add('超出 88 键（A0–C8）的音符：${out88.length} 个；这些音无法在模式三中显示/演奏。');
      }
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1512),
        title: const Text(
          '兼容性提示',
          style: TextStyle(fontSize: 16, color: Color(0xFFF2E3C9)),
        ),
        content: SingleChildScrollView(
          child: Text(
            lines.join('\n'),
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.6,
              color: Color(0xFFCDBBA0),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(
              '知道了',
              style: TextStyle(color: Color(0xFFE5B567)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0908),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back, size: 20),
                    color: const Color(0xFFEADDC7),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '跟练 · 曲库',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                            color: Color(0xFFF2E3C9),
                          ),
                        ),
                        SizedBox(height: 1),
                        Text(
                          '导入 MIDI / MusicXML，跟练计分；点“测试”自动弹奏核对',
                          style: TextStyle(
                            fontSize: 9.5,
                            color: Color(0xFF9B8970),
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _importing ? null : () => unawaited(_import()),
                    icon: _importing
                        ? const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF2A1C08),
                            ),
                          )
                        : const Icon(Icons.file_open, size: 15),
                    label: const Text(
                      '导入',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE5B567),
                      foregroundColor: const Color(0xFF2A1C08),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 34),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: const Color(0x0DFFFFFF),
                  border: Border.all(color: const Color(0x1FFFFFFF)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 14,
                      color: Color(0xFFBFA77F),
                    ),
                    SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        '点曲目进入跟练；点右侧“测试”自动弹奏核对导入。模式一单行 C3–C5/C4–C6 · 模式二固定双行 C3–C6 · 模式三双行 88 键滚动；超过 C3–C6 不会偷偷改音。',
                        style: TextStyle(
                          fontSize: 9.5,
                          height: 1.45,
                          color: Color(0xFF9B8970),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _loading
                    ? const Center(
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Color(0xFFE5B567),
                          ),
                        ),
                      )
                    : _songs.isEmpty
                    ? _buildEmpty()
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 12),
                        itemCount: _songs.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) =>
                            _buildSongCard(_songs[index]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.library_music, size: 38, color: Color(0xFF5E5243)),
          const SizedBox(height: 12),
          const Text(
            '还没有曲目',
            style: TextStyle(fontSize: 14, color: Color(0xFFCDBBA0)),
          ),
          const SizedBox(height: 6),
          const Text(
            '点右上角“导入”选择 MIDI / MusicXML 文件',
            style: TextStyle(fontSize: 10.5, color: Color(0xFF8E7C65)),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => unawaited(_import()),
            icon: const Icon(Icons.file_open, size: 15),
            label: const Text('导入曲目'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFE5B567),
              side: const BorderSide(color: Color(0x66E5B567)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSongCard(Song song) {
    final canPlay = song.fitsMode1 || song.fitsMode2 || song.fitsMode3;
    final out = song.outOfC3C6;
    final out88 = song.outOf88;
    return GestureDetector(
      onTap: () => _openSong(song),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: const Color(0x0FFFFFFF),
          border: Border.all(
            color: canPlay ? const Color(0x22F2CC8B) : const Color(0x22FF6B6B),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: canPlay
                          ? const Color(0xFFF2E3C9)
                          : const Color(0xFF9B8970),
                    ),
                  ),
                ),
                if (_bundledIds.contains(song.id))
                  const _Tag(
                    text: '内置测试',
                    color: Color(0xFFBFA77F),
                    background: Color(0x1AF2CC8B),
                  ),
                const SizedBox(width: 5),
                _Tag(
                  text: song.format == 'midi' ? 'MIDI' : 'MusicXML',
                  color: const Color(0xFF9ED9BE),
                  background: Color(0x1A7EE0B8),
                ),
                const SizedBox(width: 2),
                Icon(
                  canPlay ? Icons.chevron_right : Icons.block,
                  size: 18,
                  color: canPlay
                      ? const Color(0xFFBFA77F)
                      : const Color(0xFFC96969),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              '${song.bpm.round()} BPM · ${song.timeSignatureNumerator}/${song.timeSignatureDenominator} · ${song.totalUnits} 判定单元 · ${pitchName(song.minMidi)}–${pitchName(song.maxMidi)}',
              style: const TextStyle(fontSize: 9.5, color: Color(0xFF9B8970)),
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                if (song.fitsMode1)
                  const _Tag(text: '模式一', color: Color(0xFFE5B567)),
                if (song.fitsMode1) const SizedBox(width: 5),
                if (song.fitsMode2)
                  const _Tag(text: '模式二', color: Color(0xFFE5B567)),
                if (song.fitsMode2) const SizedBox(width: 5),
                if (song.fitsMode3)
                  const _Tag(text: '模式三', color: Color(0xFFE5B567)),
                if (!canPlay)
                  const _Tag(text: '超出 88 键', color: Color(0xFFC96969)),
                const Spacer(),
                if (out.isNotEmpty || out88.isNotEmpty)
                  GestureDetector(
                    onTap: () => unawaited(_showCompatibility(song)),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 12,
                            color: out.isNotEmpty
                                ? const Color(0xFFE0A24A)
                                : const Color(0xFFC96969),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            out88.isNotEmpty
                                ? '超出 88 键'
                                : '超出 C3–C6 · ${out.length} 音',
                            style: const TextStyle(
                              fontSize: 9,
                              color: Color(0xFFBFA77F),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () => _openTest(song),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: const Color(0x1AE5B567),
                      border: Border.all(color: const Color(0x55E5B567)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.play_arrow,
                          size: 12,
                          color: Color(0xFFE5B567),
                        ),
                        SizedBox(width: 2),
                        Text(
                          '测试',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFE5B567),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color, this.background});

  final String text;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: background ?? const Color(0x14FFFFFF),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
