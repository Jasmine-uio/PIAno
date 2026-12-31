# 练习判定引擎（PracticeEngine）

纯 Dart 的判定/计分核心，供练习模式（模式 1/2/3 的“跟着弹”玩法）共用。

- 代码：`lib/practice/practice_engine.dart`（只依赖 `lib/song/song.dart`，不依赖 Flutter）
- 测试：`test/practice_engine_test.dart`（`flutter test test/practice_engine_test.dart`）
- 数据模型：`Song` / `SongUnit` / `SongNote`（见 `docs/SONG_FORMAT.md`）

一个 `PracticeEngine` 实例对应“一次练习”：它持有每个音（`PracticeNoteState`）和每个 unit（`PracticeUnitState`）的判定状态，UI 只负责用时钟驱动它并展示返回的 `PracticeFeedback`。

## 1. 如何驱动

```dart
final engine = PracticeEngine(
  song: song,
  config: const PracticeConfig(difficulty: PracticeDifficulty.standard),
);
final clock = Stopwatch()..start();

// 每帧（Ticker / 定时器，约 16ms 一次）：
final feedbacks = engine.advanceTo(clock.elapsedMilliseconds);

// 每次琴键按下：
final result = engine.press(midi, clock.elapsedMilliseconds);
// result.disposition 见下文；result.feedbacks 与 advanceTo 的返回值一样，
// 都包含本次调用新产生的全部反馈（press 的结果里先放到期反馈，再放按键反馈）。
```

- 时间轴：毫秒，0 = 本次练习开始；`press` / `advanceTo` 必须用同一个时钟。
- 反馈只会在 `advanceTo` / `press` 的返回值里出现一次；UI 把两次调用返回的 feedback 依次消费即可（emoji、音效、更新分数）。
- 每个 unit 恰好有一个 `unitFinalized == true` 的 feedback：此时该 unit 的 `judgment` 与 `finalizedAtMs` 已写入 `engine.units[i]`，`engine.score`、`greatCount/goodCount/missCount`、`resolvedUnits` 也已更新。UI 以这个标记作为“该 unit 结算一次”的信号。
- 练习结束：继续每帧 `advanceTo`，当 `advanceTo(engine.finishTimeMs)` 之后所有 unit 都已 resolved 且 `engine.isFinished == true`。停在最后不调 `advanceTo` 不会自动结束。
- 重来：`engine.reset()` 会重建内部状态列表，之后请重新读取 `engine.notes` / `engine.units`（旧列表视图不再更新）。

## 2. 难度与配置

| 难度 | Great（|delta| ≤） | Good（|delta| ≤） | 基础提前量 lead |
| --- | --- | --- | --- |
| easy | 60ms | 160ms | 1200ms |
| standard | 40ms | 120ms | 800ms |
| strict | 25ms | 90ms | 500ms |

`PracticeConfig(difficulty: ..., leadMs: ..., greatWindowMs: ..., goodWindowMs: ...)`：三个可空字段分别覆盖预设值；有效值通过 `effectiveLeadMs` / `effectiveGreatWindowMs` / `effectiveGoodWindowMs` 读取，也可以直接从 `PracticeDifficulty.xxx.greatWindowMs / goodWindowMs / leadMs` 读预设。`engine.greatWindowMs` / `engine.goodWindowMs` 返回生效值，`engine.leadMs` 返回生效的基础提前量。

delta = 按键时刻 − 音符 startMs。

## 3. 圆环提前量（auto lead）

`leadMsForUnit(unitIndex)`（`unitIndex` = `song.units` 中的位置，即 `engine.units[i].unitIndex`）：

- 若还有下一个 unit：`lead = min(base, max(300, gap - 50))`，其中 `gap = next.startMs - unit.startMs`；
- 最后一个 unit：`lead = base`；
- 越界下标：返回 `base`。

例（standard，base = 800）：gap 600 → 550；gap 300 → 300；gap 800 → 750；最后 unit → 800。600ms 间隔下 standard 的 lead 正是 **550ms**。

## 4. 单音判定规则（press）

`press(midi, t)` 的执行顺序：

1. 先按 `t` 做一次到期检查（同 `advanceTo(t)`），到期的 Miss 反馈放进结果最前面；`currentTimeMs = max(currentTimeMs, t)`。
2. 在“unit 未完成”的 pending 音里找 **midi 相同、|t − startMs| 最小** 的音（tie 取 startMs 更早者，再 tie 取 noteIndex 更小者）。
3. 找到候选，令 delta = t − startMs：

   | 条件 | 结果 |
   | --- | --- |
   | `|delta| <= great` | Great（此音判 Great） |
   | `great < |delta| <= good` | Good（此音判 Good） |
   | `delta < -good` 且 `-delta < 250` | **invalid**：不判、不计、不反馈，音符保持 pending |
   | `delta < -good` 且 `-delta >= 250` | **Miss**：此音 Miss，并立即把该 unit 其余 pending 音也标 Miss（unit Miss） |

4. 找不到候选：检查“活跃”的 pending unit（未完成，且 `t >= unit.startMs - leadMsForUnit(i)` 且 `t <= unit.startMs + goodWindowMs`）。
   - 有：取 `|t − unit.startMs|` 最近者（tie 取更早的 unit），把该 unit 的所有 pending 音判 Miss（**wrong note**）；结果 `disposition = judged`。
   - 没有：`disposition = ignored`，不改变任何判定（`feedbacks` 仍可能含第 1 步到期的 Miss）。

时间轴示意（standard：great=40、good=120；音符 start=1000）：

```
  t <= 750      : 提前 >= 250ms              -> Miss（连带整个 unit）
  751 .. 879    : 提前 >= 120ms 但 < 250ms   -> invalid（不判、不计、不反馈，音符继续）
  880 .. 959    : Good（提前 120..41ms）
  960 .. 1040   : Great（±40ms，含边界）
  1041 .. 1120  : Good（迟到 41..120ms）
  t >= 1121     : 已过 good 窗口 -> 到期 Miss（press 的第 1 步 / advanceTo）
```

说明：`invalid` 仅存在于“提前”一侧——迟到超过 good 窗口的音会先被第 1 步的到期检查判 Miss，不会出现“迟到但不算”的情况。

## 5. 到期 Miss（advanceTo / press 的第 1 步）

- 对每个未完成的 unit：若存在 pending 音满足 `t > startMs + goodWindowMs`，则该 unit 判 Miss。
- 触发时刻 `trigger` = 这些逾期 pending 音中最早的 `startMs + goodWindowMs`。
- 该 unit 的全部 pending 音在 `trigger` 时刻标 Miss（`judgedAtMs = trigger` 并发 feedback，`timeMs = trigger`）；unit 的 `finalizedAtMs = trigger`。
- 已经判过 Great/Good 的音保留原判定与已发出的 feedback；unit 仍为 Miss。
- 每个 unit 只结算一次；再次 `advanceTo` 不会重复反馈。
- 采用“截止时刻”而不是“本次 advanceTo 的 t”作为 feedback 时间，使反馈时间与轮询频率无关，也便于把 emoji 对齐到音符的判定线。
- 级联规则同样适用于：`press` 提前 ≥250ms 判 Miss、`press` wrong note 判 Miss——触发时刻都是按键时刻 `t`。

## 6. 和弦与 unit 计分

- 判定单元 = `SongUnit`（`noteIndices.length > 1` 为和弦）；每个音独立判定，各自产生 feedback。
- unit 全部音判完时（或任一音 Miss 触发级联时）定稿：`unit.judgment` 取最差音（miss > good > great）；任一音 Miss → unit Miss。
- 计分：`unitBaseScore = 100 / totalUnits`；Great = 1.0、Good = 0.7、Miss = 0。`score = 100 × (10×greatCount + 7×goodCount) / (10 × totalUnits)`（用整数十分位计算，全 Great 精确等于 100.0）。
- `greatCount / goodCount / missCount` **按 unit 计数**（不是按音）；`resolvedUnits = greatCount + goodCount + missCount`。未定稿的 unit 不加分。

## 7. PracticeFeedback 不变式

- 每个被判定的音恰有一条 feedback；`midi` 是该音的 midi（wrong note 时是被判 Miss 的 unit 内音符，不是按下的键）。
- `unitFinalized == true` 当且仅当 `unitJudgment != null`；每个 unit 恰好一条 `unitFinalized` 反馈。
- 同一次调用内：先到期反馈（unit 顺序），后按键反馈；一个 unit 级联的多条 feedback 按 noteIndex 升序，其中第一条带 `unitFinalized`。
- `timeMs`：按键来源（Great/Good、提前 Miss、wrong note）= 按键时刻；到期来源 = 截止时刻 `start + goodWindowMs`。永远 ≤ 产生它的调用传入的 t。

## 8. 结束条件

- `finishTimeMs = max(song.durationMs, 最后音 startMs + goodWindowMs) + 250`（无音符时取 `song.durationMs + 250`）。
- `isFinished = currentTimeMs >= finishTimeMs`（`currentTimeMs` 是传给 `advanceTo` / `press` 的最大时间，单调不回退）。
- 测试保证：`advanceTo(finishTimeMs)` 后所有 unit 都已 resolved（因为每个音的截止时刻都严格早于 `finishTimeMs`）。

## 9. 边界约定（规则文本有歧义处的取舍）

1. **提前恰好 250ms**：`invalid` 要求 `-delta < 250`（严格小于），所以恰好提前 250ms 归 **Miss**；提前 249ms 仍是 invalid。
2. **到期边界**：`t > start + good` 才算过期；`t == start + good` 仍可按出 Good。
3. **候选 tie**：|delta| 相同取更早的 startMs；仍相同取更小的 noteIndex（按 `song.notes` 顺序）。
4. **wrong note 的活跃 unit tie**：`|t − unit.startMs|` 相同取更早的 unit；活跃窗口上限用 `unit.startMs + goodWindowMs`，下限用 `unit.startMs - leadMsForUnit(i)`。
5. **wrong note 的 disposition**：定为 `judged`（确实产生了 Miss 判定与反馈）；`invalid` 只表示“太早但不足 250ms、无任何状态变化”，`ignored` 表示“无候选且无活跃 unit、什么都没发生”。
6. **重复按**：单音 unit 已定稿后再按同一键 → 无候选、无活跃 unit → `ignored`，不会重复计分/反馈。和弦 unit 未定稿时再次按已判过的键 → 该键已无 pending 候选 → 落入 wrong note 规则，把该 unit 其余 pending 音判 Miss（这是规则“同 midi 找不到候选 + 存在活跃 unit”的直接推论；见测试 `re-pressing a judged chord note ...`）。
7. **迟到按**：超过 good 窗口的按键先由到期检查判 Miss，按键本身不再重复计数。如果此时恰好有另一个 unit 处于活跃窗口（密集音符下可能发生），该按键会按 wrong note 作用于那个 unit——这是规则文本的直接结果，未额外加特例。
8. **非单调输入**：`currentTimeMs` 取历史最大值；但 `press(midi, t)` 的 delta 和到期检查使用传入的 `t`。调用方应使用单调时钟。
9. **空曲目**：`totalUnits = 0`、`unitBaseScore = 0`、`score = 0`，`press` 一律 `ignored`，`advanceTo(durationMs + 250)` 后 `isFinished`。
10. **索引**：`unitIndex` 一律指 `song.units` 中的位置（导入器生成的歌曲里等于 `SongUnit.index`）；`noteIndex` 是 `song.notes` 的下标。`song.notes` 中不属于任何 unit 的音会有状态但永远不会被判定。
11. `reset()` 后 `notes` / `units` 是新的视图对象，`config`、`song` 不变。

## 10. API 一览（含相对任务描述的补充）

任务要求的类名/字段全部保留；带 `*` 的是为 UI 集成补充的只读成员，不改变任务描述里的任何名字或语义。

```dart
enum PracticeJudgment { great, good, miss }

enum PracticeDifficulty { easy, standard, strict }
  // 增强枚举字段：greatWindowMs / goodWindowMs / leadMs

class PracticeConfig {
  const PracticeConfig({PracticeDifficulty difficulty = standard, int? leadMs, int? greatWindowMs, int? goodWindowMs});
  int get effectiveLeadMs; *
  int get effectiveGreatWindowMs; *
  int get effectiveGoodWindowMs; *
  PracticeConfig copyWith({...}); *
}

class PracticeNoteState {
  final int noteIndex; final int midi; * final int startMs; * final int unitIndex; *
  PracticeJudgment? judgment; int? judgedAtMs;
  bool get isJudged; * bool get isPending; *
}

class PracticeUnitState {
  final int unitIndex; final int startMs; * final List<int> noteIndices; *
  PracticeJudgment? judgment; int? finalizedAtMs;
  bool get resolved; bool get isChord; *
}

class PracticeFeedback {
  const PracticeFeedback({timeMs, midi, unitIndex, judgment, unitFinalized = false, unitJudgment});
}

enum PracticePressDisposition { judged, invalid, ignored }

class PracticePressResult {
  final PracticePressDisposition disposition;
  final List<PracticeFeedback> feedbacks; // 不可变
}

class PracticeEngine {
  PracticeEngine({required Song song, required PracticeConfig config});
  final Song song; *            // 只读字段，用法同 getter
  final PracticeConfig config; *
  int get currentTimeMs;
  bool get isFinished;
  int get finishTimeMs; *
  int get lastNoteStartMs; *
  double get score;
  int get greatCount; int get goodCount; int get missCount;
  int get resolvedUnits; int get totalUnits;
  List<PracticeNoteState> get notes;   // 只读视图，元素状态实时更新
  List<PracticeUnitState> get units;   // 只读视图
  List<PracticeFeedback> advanceTo(int timeMs);
  PracticePressResult press(int midi, int timeMs);
  int leadMsForUnit(int unitIndex);
  int get greatWindowMs; int get goodWindowMs;
  int get leadMs; *
  double get unitBaseScore;
  void reset();
}
```

## 11. 测试覆盖

`test/practice_engine_test.dart`（纯内存构造 `Song`/`SongUnit`，不依赖真实导入文件）：

- 难度预设与覆盖（含覆盖后的判定/到期边界）；
- auto lead：600ms gap 下 standard = 550、last unit 用 base、easy/strict 的 clamp、300 下限、lead 覆盖；
- Great/Good/Miss 时值与边界（两侧、恰好在窗口边、`t == start+good` 仍 Good、`t > start+good` 到期 Miss）；
- early invalid（good=120 提前 200ms；提前 249ms 仍 invalid；提前 250/251/300ms 判 Miss）；
- wrong note（活跃 unit 被判 Miss、无活跃 unit 时 ignored、到期反馈与按键同次返回、最近活跃 unit 与 tie、按键命中其它 unit 的待判音时不算错音）；
- 和弦：逐音判定、取最差音、任一音 Miss 级联、提前 Miss 级联、重复按、全 Great 的 unit 得分 100；
- 计数按 unit（3 音和弦 + 单音 = 2 个 unit）；满分 100.0（4 个 unit，含和弦）；1.0/0.7/0 的分数组合（17/30 与 90.0）；
- `advanceTo` 单调性、按截止时刻回传反馈、只反馈一次；
- finish：`max(duration, last start+good) + 250`、到期主导与 duration 主导、`advanceTo(finishTimeMs)` 后全部 resolved、结束后按键 ignored；
- 同 midi 多音的最近选择与 tie；重复按不重复计分；resolved 后不再判定；
- `reset()` 可重玩；状态映射（noteIndex/midi/startMs/unitIndex/noteIndices）；空曲目安全。
