# 曲目导入与 Song 格式（MIDI / MusicXML）

> 本文说明 `lib/song/` 下的导入链路：`parseMidi`、`parseMusicXml`、`SongStore`，
> 以及它们输出的 `Song` JSON 形状、能力边界和已知限制。数据模型定义见
> [lib/song/song.dart](../lib/song/song.dart)（未改动其已有字段/JSON 形状）。

## 文件清单

| 文件 | 作用 |
| --- | --- |
| `lib/song/song.dart` | 数据模型 `Song` / `SongNote` / `SongUnit` / `OutOfRangeNote`（lead 提供，未改动） |
| `lib/song/song_builder.dart` | 两个解析器共用的规范化：排序、和弦单元分组、小节、时长、音域、标题/ID 生成、tempo 时间轴 `TempoTimeline` |
| `lib/song/midi_parser.dart` | `parseMidi`：SMF format 0/1 解析（含畸形 track name 容错） |
| `lib/song/musicxml_parser.dart` | `parseMusicXml`：`score-partwise` 基线解析 |
| `lib/song/song_store.dart` | `SongStore`：SharedPreferences 曲目库（`whale_songs_v1`） |
| `test/song_parser_test.dart` | 测试曲、构造 MIDI、MusicXML fixture、错误处理 |
| `test/song_store_test.dart` | 曲目库存取/更新/删除/损坏数据容错/端到端 |
| `test/fixtures/test_c4_c6.mid` | 用户测试曲副本（与 `assets/songs/test_c4_c6.mid` 字节一致，362 字节） |
| `test/fixtures/simple.musicxml` | 双声部 MusicXML fixture（chord / rest / forward / tie / backup / tempo） |
| `assets/songs/test_c4_c6.mid` | 内置曲目拷贝（需在 `pubspec.yaml` 的 assets 中加入 `assets/songs/`，由根 agent 处理） |

## API

```dart
// lib/song/midi_parser.dart
Song parseMidi(Uint8List bytes, {required String fileName, String? id});

// lib/song/musicxml_parser.dart
Song parseMusicXml(String xml, {required String fileName, String? id});

// lib/song/song_store.dart
class SongStore {
  const SongStore({this.storageKey = 'whale_songs_v1'});
  static const String defaultStorageKey = 'whale_songs_v1';
  static const int formatVersion = 1;
  Future<List<Song>> loadAll();   // 最新保存的在前；坏数据不抛异常
  Future<void> save(Song song);   // 按 id 覆盖，并移到最前；尽力而为，不抛异常
  Future<void> delete(String id); // 不存在则无操作；不抛异常
  Future<void> clear();           // 删除整个曲目库；不抛异常
}

// lib/song/song_builder.dart（共享工具，一般无需直接调用）
const int chordOnsetToleranceMs = 25;
String newSongId(String format);            // '<format>_<microseconds>'
String titleFromFileName(String fileName);  // 去目录、去 .mid/.smf/.xml 等后缀
Song buildSong({...});
```

两个解析器在输入不可读、格式不支持或没有任何可播放音符时抛 `FormatException`
（中文 message），调用方只需 `try/catch` 这一种异常即可；其它情况（畸形但可恢复）
一律尽量解析。

- `id` 省略时默认为 `midi_<microseconds>` / `musicxml_<microseconds>`；测试或需要幂等时请显式传 `id`。
- `fileName` 会原样写入 `Song.sourceFileName`，并在没有标题时用来推导标题。
- 解析器会把 `importedAtMs` 设为当前时间；`SongStore` 不会改动它（只存原样）。
- `format` 固定为 `'midi'` 或 `'musicxml'`。

## Song JSON 字段

`Song.toJson()` / `Song.fromJson()` 由 `song.dart` 定义，两个解析器和曲目库共用同一形状：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `version` | int | 固定 `1`（`toJson` 写入，`fromJson` 不校验） |
| `id` | String | 曲目唯一 id，`SongStore` 以它去重 |
| `title` | String | MIDI：track name（FF 03），缺失时用文件名；MusicXML：`<work-title>` → `<movement-title>` → 文件名 |
| `sourceFileName` | String | 导入时的文件名（含扩展名） |
| `format` | String | `'midi'` 或 `'musicxml'` |
| `bpm` | double | MIDI：第一个 tempo 事件换算的 BPM（无 tempo 事件 = 120）；MusicXML：第一个速度标记（无 = 120） |
| `timeSignatureNumerator` / `timeSignatureDenominator` | int | MIDI：第一个 FF 58 拍号；MusicXML：第一个 `<time>`（`common`=4/4、`cut`=2/2）；缺失 = 4/4 |
| `durationMs` | int | 所有音符 `endMs` 的最大值（`startMs + durationMs`） |
| `notes` | List<SongNote> | 按 `startMs` 升序，其次 `midi` 升序，其次 `durationMs` 升序 |
| `units` | List<SongUnit> | `index` 等于数组下标；`noteIndices` 升序且连续；`startMs` = 该单元第一个音符的 `startMs` |
| `minMidi` / `maxMidi` | int | 实际音域（空曲目为 0，但解析器不会产出空曲目） |
| `sheetXml` | String? | MusicXML 原文（与输入字符串完全一致，未重新序列化）；MIDI 为 `null`，`hasSheet` 为 false |
| `backingAudioPath` | String? | 当前未使用（`null` 不写入 JSON） |
| `importedAtMs` | int | 导入/解析时间（epoch ms） |

`SongNote`：`midi`（0–127）、`startMs`、`durationMs`（≥1）、`velocity`（1–127；MusicXML 无力度，固定 80）、`unitIndex`（所属单元下标）、`measure`（1 起始小节号）。
`SongUnit`：`index`、`startMs`、`noteIndices`（长度 > 1 即和弦）。

模式适配由模型自带 getter 计算：`fitsMode1`（`mode1Bases` 含 48 和/或 60）、`fitsMode2`（48–84）、`fitsMode3`（21–108）；越界音符见 `outOfC3C6` / `outOf88`。

## 规范化规则（两个解析器共用，`buildSong`）

1. 音符按 `(startMs, midi, durationMs)` 升序排序；`durationMs` 小于 1 的补成 1。
2. **和弦单元**：以当前单元第一个 onset 为基准，后续 onset 与之相差 **≤ 25 ms** 的音符并入同一单元（`chordOnsetToleranceMs`）；相差 > 25 ms 则开启新单元。所以单元和弦是"同时发声"的近似，而不是严格等 onset。
3. `unit.index` = 单元在 `units` 中的下标；`note.unitIndex` 对应它；单元内 `noteIndices` 升序且连续。
4. `measure`：MusicXML 用源文件 `<measure number>`（非数字/0 时退回顺序号）；MIDI 没有小节信息，按常速小节长度 `barMs = 60000/bpm × 分子 × 4/分母` 计算 `floor(startMs / barMs) + 1`。
5. `durationMs` = 最晚的 `note.endMs`（不含尾部静音；测试曲的 EOT 与最后音符合一）。
6. `minMidi` / `maxMidi` 取实际音符；`midi` 超出 0–127 会被夹到边界（解析器本身不会产生越界值）。
7. 标题规范化：去掉首尾空白；空标题退回 `titleFromFileName`。

## MIDI（`parseMidi`）

### 支持

- SMF **format 0 / 1**；format 2 抛 `FormatException`。
- 时间分辨率：**PPQ**（常规）；也支持 SMPTE 负帧率分片（`division` 最高位为 1：`fps ∈ {24,25,29.97,30} × ticks/frame` 换算固定 ms/tick）。PPQ 为 0 抛 `FormatException`。
- **tempo map**：读取所有 track 的 FF 51；若 track 0 有 tempo 则只用 track 0 的（format 1 指挥轨惯例），否则汇总所有 track。时间按分段线性从 tick 换算为 ms。第一个 tempo 事件（按 tick 最早）换算 `bpm`；tick 0 之前没有 tempo 时按 120 BPM 处理（规范默认）。
- 拍号：第一个 FF 58（取 track 0 的优先），`denominator = 1 << 移位`；缺失 = 4/4。
- **track name**（FF 03）：取第一条非空名字（优先 track 0）；缺失/空则用文件名推导。同一容错读取器也用于 FF 01–07 文本类 meta。
- **running status**：数据字节复用上一个通道状态；Meta/SysEx 会清空 running status（符合 SMF 规范）。
- **note on/off 配对**：`8n` 与 `9n`+velocity 0 都视为 note off；同通道同音高的重叠 note on 按 FIFO 配对；音高以实际状态字节为准。
- **通道 10（1-based，即 `status & 0x0F == 9`）鼓轨整体忽略**（note on/off 都不产生音符，但不破坏 running status）。
- 支持 1 个数据字节的 `Cn`/`Dn` 与 2 个数据字节的其它通道消息；控制器、弯音、program change 等被跳过。SysEx（F0/F7）按长度跳过。未知 chunk 跳过，只读 `MTrk`。
- 文件被截断（chunk 长度超出实际字节）时按实际剩余字节解析，不抛异常；未闭合的 note on 在 track 末尾（最后一个 tick）收尾。
- 空曲目（没有任何可播放音符，例如只有鼓）抛 `FormatException`。
- 每个音符：`startMs`/`endMs` 由 tempo 时间轴换算后四舍五入到整数 ms，`durationMs = endMs - startMs`；velocity 保留原始值（1–127）。

### 畸形 track name 容错（测试曲的真实问题）

测试文件 `测试曲_C4-C6.mid.smf` 的 track name 写成：

```text
FF 03  E6 B5 8B E8 AF 95 E6 9B B2 20 43 34 2D 43 36  00  90 3C 50 ...
      └──────────── "测试曲 C4-C6"（UTF-8，无 VLQ 长度字节）───┘  └ delta 0 └ note on C4
```

`FF 03` 之后本应是 VLQ 长度，但实际直接是 UTF-8 文本。按 VLQ 读，`E6 B5 8B ...` 会一路延续并得到一个远超剩余字节数的"长度"（本文件读出 `0x333517a1795cc6d920`）。解析器对文本类 meta 的处理（`_readMetaText`）：

1. 读出 VLQ 长度；若 `长度 == 0` → 空文本，正常前进；
2. 若 `长度 ≤ 剩余字节`：严格 UTF-8 解码该切片并要求没有控制字符（0x00–0x1F，除 Tab）；通过则采信（正常文件走这里）；
3. 否则（长度越界，或切片不是干净文本）：**从 `FF 03` 之后重新按 UTF-8 扫描到下一个 `0x00`**，把 `0x00` 之前的字节当文本；**不消费这个 `0x00`**，让它成为下一个事件的 delta；
4. 边界情况：若长度在范围内、能解码但不是合法 UTF-8（例如 GBK 名字），用 `allowMalformed` 有损解码并正常前进（不破坏游标）；若切片含控制字符则判定"长度其实是文本首字节"，走第 3 步。

测试曲走第 3 步：`E6 B5 8B E8 AF 95 E6 9B B2 20 43 34 2D 43 36` → `测试曲 C4-C6`；随后的 `00` 作为 delta（0），`90 3C 50` 就是第一个音符 C4。用户不需要先修文件。

构造的纯 ASCII 畸形名（`FF 03 41 42 43 00 ...`）也由同一逻辑恢复为 `ABC`（测试覆盖）。

### MIDI 限制

- **畸形无长度名字后必须紧跟 delta 0x00**（测试曲正是如此）。若名字后是其它非零 delta，扫描无法无歧义判断文本终点（可能把后续事件字节当一个更长的名字）；此时可能解析失败（抛 `FormatException`）或丢音符。
- 非 UTF-8 名字（如 GBK）不会乱码崩溃，但会显示为替换字符 `�`。
- 只支持 SMF format 0/1，format 2 不支持；不支持 RIFF/RMID 包装（`.rmi`）——需要先解出内层 SMF。
- 只取第一个 tempo 作为 `Song.bpm` 用于小节/指挥；变速在音符时间上生效，但 `measure` 与 `barMs` 仍是首 tempo 常速近似（与模型 `barMs` 的定义一致）。
- 不读取：歌词、marker、key signature、CC（含延音踏板）、pitch bend、力度曲线、多通道分层（所有非鼓通道合并为一条钢琴时间轴）、SMPTE offset、未知 meta 的内容。
- 通道 10 鼓轨不产生音符；若整首曲子只有鼓轨则抛 `FormatException`。
- 音符时间精度为 1 ms（四舍五入），不支持 tick 级别的显示。

## MusicXML（`parseMusicXml`）

### 支持

- 仅 `score-partwise`；`score-timewise` 抛 `FormatException`（提示先转换）。
- 多 `<part>`：逐 part 解析后 **合并到同一时间轴**（按 onset 排序），part 间同时发声的音符会被并成和弦单元（25 ms 容差）。
- `<attributes>`：`<divisions>`（可在小节中变化）、`<time>`（`beats` / `beat-type`，取第一组；支持 `symbol="common"`→4/4、`symbol="cut"`→2/2）。
- 速度：`<sound tempo="…"/>`（`<direction>` 内或 `<measure>` 直接子元素）；若 `<direction>` 没有 `sound tempo`，回退到 `<metronome>`：`per-minute × beat-unit 的拍数 × 附点(1.5^dots)`，beat-unit 支持 whole/half/quarter/eighth/16th/32nd/64th。速度变化按出现位置进入 `TempoTimeline`；`bpm` = 按 tick 最早的第一个速度标记。
- `<note>`：
  - `<pitch>`（`step` + `octave` + 可选 `alter`，`alter` 四舍五入到半音；midi = `(octave+1)*12 + step + alter`）；
  - `<duration>`（支持小数；按 `divisions` 转为内部 480 PPQ 的 tick，再经 tempo 时间轴换算 ms）；
  - `<voice>` 仅用于 tie 配对（不拆声部，全部并入同一时间轴）；
  - `<chord/>`：与上一个非和弦音符共享 onset，不推进游标；
  - `<rest>`：只推进游标；无 `<duration>` 的整小节休止（`<rest measure="yes"/>`）按当前拍号补满该小节；
  - `<tie type="start|stop|continue"/>`（缺失时回退 `<notations><tied>`）：同 voice 同音高且首尾相接（±1 tick）的后继音符合并成**一个持续音**，延长 `durationMs`；
  - `<grace/>` 跳过（不占时间轴）；`<unpitched>` 跳过。
- `<backup>` / `<forward>`：按 `<duration>` 在**小节内**移动游标（`backup` 不会退到小节起点之前），从而支持同一 part 的多声部记谱。
- 小节长度：取该小节内到达的最远位置与当前拍号标称长度的**较大者**（不超过则不短于一小节）；`implicit="yes"` 的弱起小节按实际内容长度。
- 小节号：`<measure number="12">`；非数字/0 时退回顺序号；`measure` 字段直接写入每个音符。
- 标题：`<work><work-title>` → `<movement-title>` → 文件名。
- `sheetXml`：**保留输入字符串原文**（不重新序列化、不裁剪），供五线谱视图使用。
- 所有命中 `<part>`/`<measure>`/`<note>` 的查找按 local name 匹配（`namespaceUri: '*'`），带默认命名空间的文档也能读。
- 非法 XML、根元素不是 `score-partwise`、没有 `<part>`、没有任何可播放音符 → `FormatException`。

### MusicXML 限制

- 不解释：调号、拍号变化以外的记谱属性（clef/transpose/staff 布局）、力度与渐变（`<sound dynamics>`、`<dynamics>` 均忽略，velocity 固定 80）、连音线/圆滑线（slur）、装饰音、`<offset>` 方向偏移、反复记号（`<repeat>`/ending，不展开）、tuplet 的 `time-modification`（只按写出的 `<duration>` 计算，多数导出器已给出缩放后的 duration，因此通常正确）、`<voice>` 声部独立布局、打击乐（`<unpitched>` 跳过）。
- 速度只识别 `sound tempo` 与 metronome 回退；两者都没有时用 120 BPM。多个 part 在同一 tick 给出冲突速度时，取文档顺序靠前 part 的。
- 若某个 part 的小节内容比标称拍号短且没有 `implicit`，按标称小节长度补齐（保证各 part 对齐）；此时该 part 的后续音符位置可能与源文件编辑器中的弱起语义不同。
- `<chord/>` 只跟随前一个非和弦音符；不同声部在同一时刻的音符通过 25 ms 容差合并（与 MIDI 一致），极快的音型（相邻 onset ≤ 25 ms，如 400 BPM 的十六分音符）可能被误并成和弦。
- `divisions` 缺失时按 1 处理（规范要求首小节提供 `<divisions>`）；`alter` 只取整半音（微分音忽略小数）。
- 不内嵌字体/排版数据，不解析 `.mxl` 压缩包（需要先解压出 `score.xml` 再调用）。

## 测试曲解析结果（`test/fixtures/test_c4_c6.mid`）

文件：362 字节，MThd format 0，1 track，PPQ 480；tempo 600000 µs/四分（**100 BPM**）、拍号 4/4、畸形 track name。

| 项 | 结果 |
| --- | --- |
| `title` | `测试曲 C4-C6` |
| `bpm` | `100` |
| 拍号 | 4/4 |
| `notes` | **35** |
| `units` | **23**（含 **5** 个和弦单元，音数分别为 3、3、3、4、4） |
| `minMidi` / `maxMidi` | 60（C4） / 84（C6） |
| `durationMs` | **19200** |
| `fitsMode1` | `true`，`mode1Bases == [60]`（C4–C6） |
| `fitsMode2` | `true` |
| `fitsMode3` | `true` |
| 小节 | 8 小节（`barMs = 2400`；音符合法覆盖 1–8 小节） |
| `outOfC3C6` / `outOf88` | 空 |
| `sheetXml` | `null`（`hasSheet == false`） |

音符表（`midi / 音名 / startMs / durationMs`）：

| # | 音 | startMs | durMs | # | 音 | startMs | durMs |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | C4 | 0 | 600 | 18 | E4 | 8400 | 1200 |
| 1 | E4 | 600 | 600 | 19 | G4 | 8400 | 1200 |
| 2 | G4 | 1200 | 600 | 20 | C5 | 8400 | 1200 |
| 3 | C5 | 1800 | 600 | 21 | E5 | 9600 | 600 |
| 4 | C4 | 2400 | 1200 | 22 | D5 | 10200 | 600 |
| 5 | E4 | 2400 | 1200 | 23 | C5 | 10800 | 600 |
| 6 | G4 | 2400 | 1200 | 24 | G4 | 11400 | 600 |
| 7 | F4 | 3600 | 1200 | 25 | A4 | 12000 | 600 |
| 8 | A4 | 3600 | 1200 | 26 | B4 | 12600 | 600 |
| 9 | C5 | 3600 | 1200 | 27 | C5 | 13200 | 600 |
| 10 | D4 | 4800 | 600 | 28 | D5 | 13800 | 600 |
| 11 | F4 | 5400 | 600 | 29 | E5 | 14400 | 1200 |
| 12 | A4 | 6000 | 600 | 30 | C6 | 15600 | 1200 |
| 13 | D5 | 6600 | 600 | 31 | C4 | 16800 | 2400 |
| 14 | G4 | 7200 | 1200 | 32 | E4 | 16800 | 2400 |
| 15 | B4 | 7200 | 1200 | 33 | G4 | 16800 | 2400 |
| 16 | D5 | 7200 | 1200 | 34 | C5 | 16800 | 2400 |
| 17 | C4 | 8400 | 1200 |   |      |      |      |

5 个和弦单元：2400 ms（C4-E4-G4）、3600 ms（F4-A4-C5）、7200 ms（G4-B4-D5）、8400 ms（C4-E4-G4-C5）、16800 ms（C4-E4-G4-C5）。
其余 18 个单元为单音。`durationMs = 16800 + 2400 = 19200`。

## 曲目库（`SongStore`）

- 存储键：`whale_songs_v1`（可在构造时传 `storageKey` 覆盖，测试用）。
- 文档形状：`{"version": 1, "songs": [Song.toJson(), ...]}`，整库存一个字符串。
- 读取：空值/空串 → `[]`；非法 JSON → `[]`；(`songs` 不是数组或顶层不是数组/对象) → `[]`；逐条 `Song.fromJson`，失败或被跳过的条目不会影响其它条目；重复 `id` 只保留第一条。兼容**裸数组**（无 `version` 包裹）以便迁移。
- 写入：`save` 把歌曲放到最前并用相同 `id` 去重（先保存、后保存同 id → 只留最新、顺序提前）；`delete` 删除指定 id（不存在直接返回，不重写）；`clear` 删除整个 key。
- 所有方法都不抛异常（内部 `try/catch`，与 `RecordingStore` 一致的 best-effort 语义）；SharePreferences 不可用时 `loadAll()` 返回空列表、`save` 静默失败。
- 序列化包含 `sheetXml`（MusicXML 原文），因此保存的 MusicXML 曲目读回后 `hasSheet` 仍为 true。
- 测试中使用 `SharedPreferences.setMockInitialValues`，见 `test/song_store_test.dart`（含"解析测试曲 → 保存 → 读取后 `toJson()` 完全一致"的端到端用例）。

## 测试

```powershell
$env:FLUTTER_STORAGE_BASE_URL='https://storage.flutter-io.cn'
$env:PUB_HOSTED_URL='https://pub.flutter-io.cn'
$env:JAVA_HOME='D:\dev\jdk-17.0.21.1+2'
$env:Path='D:\dev\flutter\bin;' + $env:Path
cd D:\workplace\piano_app
flutter test test/song_parser_test.dart test/song_store_test.dart   # 即 test/song_*
flutter analyze lib/song test/song_parser_test.dart test/song_store_test.dart
```

- `test/song_parser_test.dart`：测试曲（逐音符表、单元表、索引不变量、模式适配、JSON 往返、截断容错）、构造 format 1 MIDI（running status、变速 tempo map、鼓轨忽略、3/4）、畸形 ASCII 名字、format 0 默认值、错误输入、MusicXML fixture（多 part/chord/rest/forward/tie/backup）、内联 MusicXML（metronome 回退、alter、整小节休止、错误输入）。
- `test/song_store_test.dart`：空存储、保存顺序与完整往返、存储文档形状、同 id 覆盖、delete/clear、自定义 key、损坏 JSON、未知结构、坏条目跳过、裸数组兼容、端到端。

## 与任务/模型说明的差异与补充

- **没有新增或修改 `Song`/`SongNote`/`SongUnit` 的任何字段或 JSON 形状**；新增了内部共享文件 `lib/song/song_builder.dart`（不属于模型 API）。
- **抛错约定**：任务未规定错误处理；这里统一为 `FormatException`（含无法解析、format 2、score-timewise、没有可播放音符），UI 可统一 `try/catch` 展示 message。
- **`importedAtMs`**：模型默认 0；解析器在解析时盖章为当前时间，`SongStore` 原样保存不清洗。若根 agent 想自行控制导入时间，可在保存前重建 `Song` 覆盖该字段，或在后续迭代中给 `Song` 加 `copyWith`（本次未改模型）。
- **`SongUnit.startMs`**：取单元内最早 onset（= 排序后第一个音符的 `startMs`），与 `PracticeEngine` 的单元起点语义一致；单元内音符的 onset 最多相差 25 ms。
- **`unit.index` 与数组下标一致**、`noteIndices` 升序连续——满足 `practice_engine.dart` 的注释约定（"the importers set SongUnit.index to the same value"）。
- **MIDI 的 `measure` 用首 tempo 常速近似**（与 `Song.barMs`/`measureForMs` 的自洽算法一致）；MusicXML 用源文件小节号，两者可能对同一曲子给出不同的小节编号，这是模型定义决定的。
- **`SheetXml` 仅 MusicXML 有**；MIDI 不生成乐谱，`hasSheet` 为 false。
- **MIDI 的 "第一个 tempo"** 取 tick 最早的 tempo 事件（不一定是文件里出现的第一条，以防多 track 乱序）。
- **assets 登记**：`assets/songs/test_c4_c6.mid` 已放置，但 `pubspec.yaml` 的 `assets:` 需由根 agent 加 `- assets/songs/`（本任务未改 `pubspec.yaml`）。
- **未做**：APK 构建/真机安装（按要求不并行干扰 UI）、`main.dart` 集成（由根 agent 接入 `parseMidi`/`parseMusicXml`/`SongStore`）。
