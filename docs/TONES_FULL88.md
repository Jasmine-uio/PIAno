# 完整 88 键（A0–C8）音色素材说明（TONES_FULL88）

> 为 88 键模式准备的 **staging** 素材：4 套音色各 88 个音（A0–C8 全半音）。当前只写入 `assets/sounds_full88/<tone>/`，**未改动** `assets/sounds/`、`lib/`、`pubspec.yaml`；切换步骤见第 8 节。
>
> 全部音频来自 **Versilian Community Sample Library (VCSL)**，许可 **CC0 1.0 Universal**（公共领域：可商用、可修改、无需署名）。仓库：<https://github.com/sgossner/VCSL>

## 1. 结果总览

| id | 显示名 | 力度层 | 源音数（v3/vl3/vl2） | 目标 | 文件数 | 总字节 | 大小 | 时长 | 峰值范围 | RMS 范围 |
|---|---|---|---:|---|---:|---:|---:|---|---|---|
| `kawai` | Kawai 三角钢琴 | v3 | 37 | A0–C8 | 88 | 20,184,032 | 20.18 MB | 2.600 s（88/88） | 0.314–0.900 | 0.018–0.134 |
| `steinway` | Steinway B 三角钢琴 | vl3 Close | 42 | A0–C8 | 88 | 20,184,032 | 20.18 MB | 2.600 s（88/88） | 0.329–0.900 | 0.019–0.123 |
| `knight` | Knight 立式钢琴 | vl2 | 45 | A0–C8 | 88 | 19,841,236 | 19.84 MB | 1.680–2.600 s（9 个短） | 0.103–0.900 | 0.004–0.113 |
| `fm` | TX81Z FM 电钢琴 | vl3 | 20 | A0–C8 | 88 | 19,388,664 | 19.39 MB | 1.341–2.600 s（14 个短） | 0.619–0.900 | 0.067–0.167 |
| **合计** | | | 144 | A0–C8 | **352** | **79,597,964** | **79.60 MB** | 329 个 2.600 s + 23 个短 | | |

- 文件名：`a0.wav, as0.wav, b0.wav, c1.wav, cs1.wav, d1.wav, … , c8.wav`（小写，升号写 `s`；A0 = MIDI 21 … C8 = MIDI 108，全半音）。
- 格式：**44.1 kHz / 16-bit / 单声道 PCM**，每文件 44 字节 WAV 头；满长文件 114,660 帧 = **229,364 字节**（2.600 s），短文件按帧数等比减小。
- 淡入 3 ms（线性）、淡出 300 ms（半余弦）；**每套统一增益**使全套最大峰值 = 0.900（保留源音之间的相对电平，不做逐音归一化）。
- 大小口径：1 MB = 10^6 字节（与任务给出的「每套约 20.2 MB、总约 80.7 MB」一致：20.18 × 4 = 80.74 MB；实际 79.60 MB 是因为 23 个文件短于 2.6 s，见第 7 节）。
- staging 路径：`assets/sounds_full88/{kawai,steinway,knight,fm}/`，每套 88 个 WAV，共 352 个。

## 2. 源音与命名（按实测音高）

VCSL 的文件名并不总是等于实际音高，本次对 144 个源音逐一做了音高核对（`tool/sources_full88/audit_sources.py`，结果 `source_pitch_audit.json`）：

| id | VCSL 目录 | 文件模板 | 源音清单 | 文件名 → 实际音高 | 实测依据（举例） |
|---|---|---|---|---|---|
| `kawai` | `Chordophones/Zithers/Grand Piano, Kawai/Sustains` | `GPiano_sus_{note}_v3_rr1_Player.wav` | 37 个：A#-1、A#2–A#4、A0、A1、A5、A6、B4、C0–C7、D#0/D#1/D#5/D#6、D2–D4、E2–E4、F#0–F#6、G#2–G#4 | **+12 半音**（文件名低一个八度）；唯一例外 **A#-1 实为 A0** | C3=261.6 Hz（C4）、C6=2093 Hz（C7）、C7=4193 Hz（C8）、A5=1761 Hz（A6）；A#-1 谐波列 82.0/109.3/137.3/164.7/192.7 Hz（间隔 27.5 Hz，即 A0） |
| `steinway` | `Chordophones/Zithers/Grand Piano, Steinway B/Sus` | `JHPiano_Sus_Close_{note}_vl3_rr1.wav` | 42 个：A#0–A#6、C1–C7、D1–D7、E1–E7、F#1–F#7、G#1–G#7 | 与文件名一致（+0） | A#0=29.1 Hz、C3=131 Hz、A#3=233 Hz、E6=1319 Hz、G#7=3322 Hz |
| `knight` | `Chordophones/Zithers/Upright Piano, Knight/Sustains` | `Player_vl2_rr1_{note}.wav` | 45 个：A-1–A6、B-1–B6、C#0–C#6、C7、D#0–D#6、F0–F6、G0–G6 | **+12 半音**（文件名低一个八度） | A-1=27.5 Hz（A0）、B-1=30.9 Hz（B0）、C#3=277.4 Hz（C#4）、B2=247.8 Hz（B3）、C7=4349 Hz（C8）；仓库 `PitchValueConversionChart.txt` 也写明 45 个采样对应键 21,23,…,107,108 |
| `fm` | `Electrophones/TX81Z/FM Piano` | `FMPiano_{note}_vl3.wav` | 22 个：C0–C7、E0–E6、G#0–G#6（**C0、E0 未被 A0–C8 用到，不下载**） | 与文件名一致（+0） | C0=16.4 Hz、C6=1046 Hz、C7=2093 Hz |

- **Kawai/Knight 旧 37 文件为什么高一个八度**：旧脚本 `prepare_tones.py` / `prepare_samples.py` 直接把文件名当音高，于是 Kawai/Knight 的 C3–C6 实际发出 C4–C7（实测旧 `assets/sounds/kawai/c3.wav` ≈ 261 Hz = C4，旧 `knight/c3.wav` ≈ C4，旧 `knight/a4.wav` ≈ A5；Steinway/FM 正常）。旧素材本次**未改动**；full88 按实测音高生成，等于顺带修正这一偏差（见第 7 节）。
- **Kawai 的 A#-1 文件**是唯一不符合「文件名 + 12」的源音：它是本套最低音 A0（约 27.5 Hz，略偏高），不是 A#0。脚本用 `midi_overrides = {'A#-1': 21}` 固定为 A0。
- 源音八度核对：144 个源音中 143 个与假定八度一致（130 个严格匹配；13 个中音区音的谐波列与「低八度」候选并列——纯频谱无法区分，已用 cepstrum 复核为假定八度），另 1 个即上述 Kawai A#-1（按 A0 处理）。
- **立体声源不能简单相加**：Kawai/Steinway/Knight 的 L/R 声道相关系数在 **−0.87 … +0.93** 之间（不少高音为负相关，是间距拾音的相位差），直接取 (L+R)/2 会梳状滤波甚至抵消。因此单声道取 **RMS 能量更大的那一路**（逐音比较；FM 源本身是单声道）。

## 3. 映射规则

1. 每个目标音（A0 = 21 … C8 = 108，全部 88 个半音）取**实际音高最近的源音**（`min |target − source|`）。
2. 距离并列时取**更低的源音**（与旧脚本 `prepare_tones.py` 的规则一致）。
3. 移调 `shift = target − source`，用 FFT 重采样 `ratio = 2^(shift/12)` 完成（正数升调、负数降调）。
4. 每套只用仓库中实际存在的 v3 / vl3 / vl2 层源音（不借用其他力度层）。

| id | 源音实际覆盖 | 移调分布 | 最大 \|移调\| | 需要升/降 >1 半音的键 |
|---|---|---|---:|---|
| `kawai` | 21–108（37 个：低音区密集、中音区每 2 半音、高音区有 F#6/A6/C7） | −1×17、0×37、+1×34 | **1** | 无 |
| `steinway` | 22–104 的每个偶数半音（42 个） | −1×1、0×42、+1×42、+2×1、+3×1、+4×1 | **4** | `as7`(G#7+2)、`b7`(G#7+3)、`c8`(G#7+4) |
| `knight` | 21,23,25,…,107,108（45 个） | 0×45、+1×43 | **1** | 无 |
| `fm` | 20,24,28,…,96（20 个，每 4 半音一个） | −1×19、0×19、+1×20、+2×20、+3…+12 各 1 | **12** | `d1`…`as6` 的 20 个 +2；`cs7`…`c8` 的 +1…+12 |

### 边界与最高音（C8）

| 目标 | kawai | steinway | knight | fm |
|---|---|---|---|---|
| `a0.wav`（A0） | `A#-1` 0 | `A#0` −1 | `A-1` 0 | `G#0` +1 |
| `as0.wav` | `A#-1` +1 | `A#0` 0 | `A-1` +1 | `G#0` +2 |
| `b0.wav` | `C0` −1 | `A#0` +1 | `B-1` 0 | `C1` −1 |
| `c8.wav`（C8） | `C7` 0 | `G#7` +4 | `C7` 0 | `C7` **+12** |
| `b7.wav`（B7） | `C7` −1 | `G#7` +3 | `B6` 0 | `C7` +11 |
| `as7.wav`（A#7） | `A6` +1 | `G#7` +2 | `A6` +1 | `C7` +10 |

**C8 说明（与任务说明的差异之一）**：任务说明写「C8 四套都没有源音，用 C7 升 12 近似」。实测仓库并非如此：

- **Kawai** 的 `C7` 文件实际就是 C8（4193 Hz），C8 直接用真实 C8 源，移调 **0**（不是 C7+12；若对 `C7` 文件再升 12 会得到 C9）。
- **Knight** 的 `C7` 文件实际也是 C8（4349 Hz，偏 +66 音分），C8 移调 **0**。
- **Steinway** 仓库有 `F#7`、`G#7` 源音，C8 取最近的 `G#7` 升 **4** 半音（比 C7 升 12 更接近原音区；若坚持 C7+12 也可以，但音色与衰减会更差）。
- **FM** 最高只有 `C7`，C8 是四套里**唯一**真正用「C7 升 12」的；并且 FM 源音每 4 个半音一个，C7 以上的 cs7…b7 也依次由 C7 升 +1…+11。

## 4. 完整映射表（目标 ← 源音，移调半音数）

表内「源音」是 VCSL 文件名里的音名（Kawai / Knight 请按第 2 节换算：源音实际音高 = 文件名 + 12 半音，Kawai 的 `A#-1` 例外 = A0）。逐文件机器可读版本见 `tool/sources_full88/mapping_full88.json`（含 target / source / shift / frames）。

### 4.1 Kawai（`kawai`）

| 目标 | 源音 | 移调 | 目标 | 源音 | 移调 | 目标 | 源音 | 移调 | 目标 | 源音 | 移调 |
|---|---|---:|---|---|---:|---|---|---:|---|---|---:|
| `a0.wav` | A#-1 | 0 | `g2.wav` | F#1 | +1 | `f4.wav` | E3 | +1 | `ds6.wav` | D#5 | 0 |
| `as0.wav` | A#-1 | +1 | `gs2.wav` | A1 | -1 | `fs4.wav` | F#3 | 0 | `e6.wav` | D#5 | +1 |
| `b0.wav` | C0 | -1 | `a2.wav` | A1 | 0 | `g4.wav` | F#3 | +1 | `f6.wav` | F#5 | -1 |
| `c1.wav` | C0 | 0 | `as2.wav` | A1 | +1 | `gs4.wav` | G#3 | 0 | `fs6.wav` | F#5 | 0 |
| `cs1.wav` | C0 | +1 | `b2.wav` | C2 | -1 | `a4.wav` | G#3 | +1 | `g6.wav` | F#5 | +1 |
| `d1.wav` | D#0 | -1 | `c3.wav` | C2 | 0 | `as4.wav` | A#3 | 0 | `gs6.wav` | A5 | -1 |
| `ds1.wav` | D#0 | 0 | `cs3.wav` | C2 | +1 | `b4.wav` | A#3 | +1 | `a6.wav` | A5 | 0 |
| `e1.wav` | D#0 | +1 | `d3.wav` | D2 | 0 | `c5.wav` | C4 | 0 | `as6.wav` | A5 | +1 |
| `f1.wav` | F#0 | -1 | `ds3.wav` | D2 | +1 | `cs5.wav` | C4 | +1 | `b6.wav` | C6 | -1 |
| `fs1.wav` | F#0 | 0 | `e3.wav` | E2 | 0 | `d5.wav` | D4 | 0 | `c7.wav` | C6 | 0 |
| `g1.wav` | F#0 | +1 | `f3.wav` | E2 | +1 | `ds5.wav` | D4 | +1 | `cs7.wav` | C6 | +1 |
| `gs1.wav` | A0 | -1 | `fs3.wav` | F#2 | 0 | `e5.wav` | E4 | 0 | `d7.wav` | D#6 | -1 |
| `a1.wav` | A0 | 0 | `g3.wav` | F#2 | +1 | `f5.wav` | E4 | +1 | `ds7.wav` | D#6 | 0 |
| `as1.wav` | A0 | +1 | `gs3.wav` | G#2 | 0 | `fs5.wav` | F#4 | 0 | `e7.wav` | D#6 | +1 |
| `b1.wav` | C1 | -1 | `a3.wav` | G#2 | +1 | `g5.wav` | F#4 | +1 | `f7.wav` | F#6 | -1 |
| `c2.wav` | C1 | 0 | `as3.wav` | A#2 | 0 | `gs5.wav` | G#4 | 0 | `fs7.wav` | F#6 | 0 |
| `cs2.wav` | C1 | +1 | `b3.wav` | A#2 | +1 | `a5.wav` | G#4 | +1 | `g7.wav` | F#6 | +1 |
| `d2.wav` | D#1 | -1 | `c4.wav` | C3 | 0 | `as5.wav` | A#4 | 0 | `gs7.wav` | A6 | -1 |
| `ds2.wav` | D#1 | 0 | `cs4.wav` | C3 | +1 | `b5.wav` | B4 | 0 | `a7.wav` | A6 | 0 |
| `e2.wav` | D#1 | +1 | `d4.wav` | D3 | 0 | `c6.wav` | C5 | 0 | `as7.wav` | A6 | +1 |
| `f2.wav` | F#1 | -1 | `ds4.wav` | D3 | +1 | `cs6.wav` | C5 | +1 | `b7.wav` | C7 | -1 |
| `fs2.wav` | F#1 | 0 | `e4.wav` | E3 | 0 | `d6.wav` | D#5 | -1 | `c8.wav` | C7 | 0 |

### 4.2 Steinway B（`steinway`）

| 目标 | 源音 | 移调 | 目标 | 源音 | 移调 | 目标 | 源音 | 移调 | 目标 | 源音 | 移调 |
|---|---|---:|---|---|---:|---|---|---:|---|---|---:|
| `a0.wav` | A#0 | -1 | `g2.wav` | F#2 | +1 | `f4.wav` | E4 | +1 | `ds6.wav` | D6 | +1 |
| `as0.wav` | A#0 | 0 | `gs2.wav` | G#2 | 0 | `fs4.wav` | F#4 | 0 | `e6.wav` | E6 | 0 |
| `b0.wav` | A#0 | +1 | `a2.wav` | G#2 | +1 | `g4.wav` | F#4 | +1 | `f6.wav` | E6 | +1 |
| `c1.wav` | C1 | 0 | `as2.wav` | A#2 | 0 | `gs4.wav` | G#4 | 0 | `fs6.wav` | F#6 | 0 |
| `cs1.wav` | C1 | +1 | `b2.wav` | A#2 | +1 | `a4.wav` | G#4 | +1 | `g6.wav` | F#6 | +1 |
| `d1.wav` | D1 | 0 | `c3.wav` | C3 | 0 | `as4.wav` | A#4 | 0 | `gs6.wav` | G#6 | 0 |
| `ds1.wav` | D1 | +1 | `cs3.wav` | C3 | +1 | `b4.wav` | A#4 | +1 | `a6.wav` | G#6 | +1 |
| `e1.wav` | E1 | 0 | `d3.wav` | D3 | 0 | `c5.wav` | C5 | 0 | `as6.wav` | A#6 | 0 |
| `f1.wav` | E1 | +1 | `ds3.wav` | D3 | +1 | `cs5.wav` | C5 | +1 | `b6.wav` | A#6 | +1 |
| `fs1.wav` | F#1 | 0 | `e3.wav` | E3 | 0 | `d5.wav` | D5 | 0 | `c7.wav` | C7 | 0 |
| `g1.wav` | F#1 | +1 | `f3.wav` | E3 | +1 | `ds5.wav` | D5 | +1 | `cs7.wav` | C7 | +1 |
| `gs1.wav` | G#1 | 0 | `fs3.wav` | F#3 | 0 | `e5.wav` | E5 | 0 | `d7.wav` | D7 | 0 |
| `a1.wav` | G#1 | +1 | `g3.wav` | F#3 | +1 | `f5.wav` | E5 | +1 | `ds7.wav` | D7 | +1 |
| `as1.wav` | A#1 | 0 | `gs3.wav` | G#3 | 0 | `fs5.wav` | F#5 | 0 | `e7.wav` | E7 | 0 |
| `b1.wav` | A#1 | +1 | `a3.wav` | G#3 | +1 | `g5.wav` | F#5 | +1 | `f7.wav` | E7 | +1 |
| `c2.wav` | C2 | 0 | `as3.wav` | A#3 | 0 | `gs5.wav` | G#5 | 0 | `fs7.wav` | F#7 | 0 |
| `cs2.wav` | C2 | +1 | `b3.wav` | A#3 | +1 | `a5.wav` | G#5 | +1 | `g7.wav` | F#7 | +1 |
| `d2.wav` | D2 | 0 | `c4.wav` | C4 | 0 | `as5.wav` | A#5 | 0 | `gs7.wav` | G#7 | 0 |
| `ds2.wav` | D2 | +1 | `cs4.wav` | C4 | +1 | `b5.wav` | A#5 | +1 | `a7.wav` | G#7 | +1 |
| `e2.wav` | E2 | 0 | `d4.wav` | D4 | 0 | `c6.wav` | C6 | 0 | `as7.wav` | G#7 | +2 |
| `f2.wav` | E2 | +1 | `ds4.wav` | D4 | +1 | `cs6.wav` | C6 | +1 | `b7.wav` | G#7 | +3 |
| `fs2.wav` | F#2 | 0 | `e4.wav` | E4 | 0 | `d6.wav` | D6 | 0 | `c8.wav` | G#7 | +4 |

### 4.3 Knight（`knight`）

| 目标 | 源音 | 移调 | 目标 | 源音 | 移调 | 目标 | 源音 | 移调 | 目标 | 源音 | 移调 |
|---|---|---:|---|---|---:|---|---|---:|---|---|---:|
| `a0.wav` | A-1 | 0 | `g2.wav` | G1 | 0 | `f4.wav` | F3 | 0 | `ds6.wav` | D#5 | 0 |
| `as0.wav` | A-1 | +1 | `gs2.wav` | G1 | +1 | `fs4.wav` | F3 | +1 | `e6.wav` | D#5 | +1 |
| `b0.wav` | B-1 | 0 | `a2.wav` | A1 | 0 | `g4.wav` | G3 | 0 | `f6.wav` | F5 | 0 |
| `c1.wav` | B-1 | +1 | `as2.wav` | A1 | +1 | `gs4.wav` | G3 | +1 | `fs6.wav` | F5 | +1 |
| `cs1.wav` | C#0 | 0 | `b2.wav` | B1 | 0 | `a4.wav` | A3 | 0 | `g6.wav` | G5 | 0 |
| `d1.wav` | C#0 | +1 | `c3.wav` | B1 | +1 | `as4.wav` | A3 | +1 | `gs6.wav` | G5 | +1 |
| `ds1.wav` | D#0 | 0 | `cs3.wav` | C#2 | 0 | `b4.wav` | B3 | 0 | `a6.wav` | A5 | 0 |
| `e1.wav` | D#0 | +1 | `d3.wav` | C#2 | +1 | `c5.wav` | B3 | +1 | `as6.wav` | A5 | +1 |
| `f1.wav` | F0 | 0 | `ds3.wav` | D#2 | 0 | `cs5.wav` | C#4 | 0 | `b6.wav` | B5 | 0 |
| `fs1.wav` | F0 | +1 | `e3.wav` | D#2 | +1 | `d5.wav` | C#4 | +1 | `c7.wav` | B5 | +1 |
| `g1.wav` | G0 | 0 | `f3.wav` | F2 | 0 | `ds5.wav` | D#4 | 0 | `cs7.wav` | C#6 | 0 |
| `gs1.wav` | G0 | +1 | `fs3.wav` | F2 | +1 | `e5.wav` | D#4 | +1 | `d7.wav` | C#6 | +1 |
| `a1.wav` | A0 | 0 | `g3.wav` | G2 | 0 | `f5.wav` | F4 | 0 | `ds7.wav` | D#6 | 0 |
| `as1.wav` | A0 | +1 | `gs3.wav` | G2 | +1 | `fs5.wav` | F4 | +1 | `e7.wav` | D#6 | +1 |
| `b1.wav` | B0 | 0 | `a3.wav` | A2 | 0 | `g5.wav` | G4 | 0 | `f7.wav` | F6 | 0 |
| `c2.wav` | B0 | +1 | `as3.wav` | A2 | +1 | `gs5.wav` | G4 | +1 | `fs7.wav` | F6 | +1 |
| `cs2.wav` | C#1 | 0 | `b3.wav` | B2 | 0 | `a5.wav` | A4 | 0 | `g7.wav` | G6 | 0 |
| `d2.wav` | C#1 | +1 | `c4.wav` | B2 | +1 | `as5.wav` | A4 | +1 | `gs7.wav` | G6 | +1 |
| `ds2.wav` | D#1 | 0 | `cs4.wav` | C#3 | 0 | `b5.wav` | B4 | 0 | `a7.wav` | A6 | 0 |
| `e2.wav` | D#1 | +1 | `d4.wav` | C#3 | +1 | `c6.wav` | B4 | +1 | `as7.wav` | A6 | +1 |
| `f2.wav` | F1 | 0 | `ds4.wav` | D#3 | 0 | `cs6.wav` | C#5 | 0 | `b7.wav` | B6 | 0 |
| `fs2.wav` | F1 | +1 | `e4.wav` | D#3 | +1 | `d6.wav` | C#5 | +1 | `c8.wav` | C7 | 0 |

### 4.4 TX81Z FM（`fm`）

| 目标 | 源音 | 移调 | 目标 | 源音 | 移调 | 目标 | 源音 | 移调 | 目标 | 源音 | 移调 |
|---|---|---:|---|---|---:|---|---|---:|---|---|---:|
| `a0.wav` | G#0 | +1 | `g2.wav` | G#2 | -1 | `f4.wav` | E4 | +1 | `ds6.wav` | E6 | -1 |
| `as0.wav` | G#0 | +2 | `gs2.wav` | G#2 | 0 | `fs4.wav` | E4 | +2 | `e6.wav` | E6 | 0 |
| `b0.wav` | C1 | -1 | `a2.wav` | G#2 | +1 | `g4.wav` | G#4 | -1 | `f6.wav` | E6 | +1 |
| `c1.wav` | C1 | 0 | `as2.wav` | G#2 | +2 | `gs4.wav` | G#4 | 0 | `fs6.wav` | E6 | +2 |
| `cs1.wav` | C1 | +1 | `b2.wav` | C3 | -1 | `a4.wav` | G#4 | +1 | `g6.wav` | G#6 | -1 |
| `d1.wav` | C1 | +2 | `c3.wav` | C3 | 0 | `as4.wav` | G#4 | +2 | `gs6.wav` | G#6 | 0 |
| `ds1.wav` | E1 | -1 | `cs3.wav` | C3 | +1 | `b4.wav` | C5 | -1 | `a6.wav` | G#6 | +1 |
| `e1.wav` | E1 | 0 | `d3.wav` | C3 | +2 | `c5.wav` | C5 | 0 | `as6.wav` | G#6 | +2 |
| `f1.wav` | E1 | +1 | `ds3.wav` | E3 | -1 | `cs5.wav` | C5 | +1 | `b6.wav` | C7 | -1 |
| `fs1.wav` | E1 | +2 | `e3.wav` | E3 | 0 | `d5.wav` | C5 | +2 | `c7.wav` | C7 | 0 |
| `g1.wav` | G#1 | -1 | `f3.wav` | E3 | +1 | `ds5.wav` | E5 | -1 | `cs7.wav` | C7 | +1 |
| `gs1.wav` | G#1 | 0 | `fs3.wav` | E3 | +2 | `e5.wav` | E5 | 0 | `d7.wav` | C7 | +2 |
| `a1.wav` | G#1 | +1 | `g3.wav` | G#3 | -1 | `f5.wav` | E5 | +1 | `ds7.wav` | C7 | +3 |
| `as1.wav` | G#1 | +2 | `gs3.wav` | G#3 | 0 | `fs5.wav` | E5 | +2 | `e7.wav` | C7 | +4 |
| `b1.wav` | C2 | -1 | `a3.wav` | G#3 | +1 | `g5.wav` | G#5 | -1 | `f7.wav` | C7 | +5 |
| `c2.wav` | C2 | 0 | `as3.wav` | G#3 | +2 | `gs5.wav` | G#5 | 0 | `fs7.wav` | C7 | +6 |
| `cs2.wav` | C2 | +1 | `b3.wav` | C4 | -1 | `a5.wav` | G#5 | +1 | `g7.wav` | C7 | +7 |
| `d2.wav` | C2 | +2 | `c4.wav` | C4 | 0 | `as5.wav` | G#5 | +2 | `gs7.wav` | C7 | +8 |
| `ds2.wav` | E2 | -1 | `cs4.wav` | C4 | +1 | `b5.wav` | C6 | -1 | `a7.wav` | C7 | +9 |
| `e2.wav` | E2 | 0 | `d4.wav` | C4 | +2 | `c6.wav` | C6 | 0 | `as7.wav` | C7 | +10 |
| `f2.wav` | E2 | +1 | `ds4.wav` | E4 | -1 | `cs6.wav` | C6 | +1 | `b7.wav` | C7 | +11 |
| `fs2.wav` | E2 | +2 | `e4.wav` | E4 | 0 | `d6.wav` | C6 | +2 | `c8.wav` | C7 | +12 |

## 5. 处理流程（`tool/prepare_full88.py`）

| 步骤 | 做法 |
|---|---|
| 读取 | PCM WAV（8/16/24/32-bit，单声道/立体声），归一化为 float；Kawai 源为 16-bit，其余 24-bit |
| 单声道 | 立体声源取 RMS 能量更大的那一路（因 L/R 相位差，不做相加）；FM 保持单声道 |
| 起点 | 包络 `|x|` 首次超过 `max(0.006, 2% × 源峰值)` 的位置，再向前保留 4 ms |
| 移调 | FFT 重采样，`ratio = 2^(shift/12)`（频域截断/补零后逆变换并乘 `m/n` 保持幅度） |
| 长度 | 截取 2.6 s（114,660 帧）；**源音（按 ratio 换算后）不足 2.6 s 时如实变短**，不循环、不补零 |
| 淡入/淡出 | 3 ms 线性淡入；300 ms 半余弦淡出 |
| 电平 | 每套统一增益，使全套最高峰值 = 0.900（增益：Kawai 3.430 / +10.7 dB；Steinway 0.921 / −0.7 dB；Knight 1.624 / +4.2 dB；FM 4.236 / +12.5 dB） |
| 输出 | 44.1 kHz / 16-bit / **单声道** PCM WAV（Python `wave`，44 字节头，无额外 chunk） |

与旧 37 文件流程（`prepare_tones.py` / `prepare_samples.py`）的差异只有：单声道（取单路而非 L/R 双声道）、时长 2.6 s（旧 3.2 s）、按实测音高挂源音（旧按文件名）。起点检测、FFT 重采样、淡入淡出、每套统一增益与旧流程一致。

## 6. 验收结果

自检命令：`python tool/prepare_full88.py verify`（通过时最后一行输出 `verify: ... -> OK`）。本机结果（2026-12-29）：

| 检查项 | kawai | steinway | knight | fm |
|---|---|---|---|---|
| 文件数（应为 88） | 88 | 88 | 88 | 88 |
| 文件名覆盖 A0–C8 全部半音、无多余 wav | ✓ | ✓ | ✓ | ✓ |
| 采样率 / 声道 / 位深 | 44100 / 1 / 16 | 44100 / 1 / 16 | 44100 / 1 / 16 | 44100 / 1 / 16 |
| 每文件字节数 | 229,364（88/88） | 229,364（88/88） | 229,364 ×79；短文件 148,260–222,380 | 229,364 ×74；短文件 118,336–218,332 |
| 总大小 | 20,184,032 B（20.18 MB） | 20,184,032 B（20.18 MB） | 19,841,236 B（19.84 MB） | 19,388,664 B（19.39 MB） |
| 时长 | 2.600 s（88/88） | 2.600 s（88/88） | 1.680–2.600 s（9 个短） | 1.341–2.600 s（14 个短） |
| 峰值范围 | 0.314–0.900 | 0.329–0.900 | 0.103–0.900 | 0.619–0.900 |
| RMS 范围 | 0.018–0.134 | 0.019–0.123 | 0.004–0.113 | 0.067–0.167 |
| 峰值 ≤ 0.900 / 无削波（\|x\| ≥ 0.999 计数 0） | ✓ | ✓ | ✓ | ✓ |
| 静音 / 0 字节文件 | 无 | 无 | 无 | 无 |
| 前 0.500 s RMS ≥ 0.005（起音可闻） | 最小 0.0415 | 最小 0.0438 | 最小 0.0096 | 最小 0.1095 |
| 最大 \|DC\| ≤ 0.003 / 淡出末 64 采样 < 0.002 | ✓ | ✓ | ✓ | ✓ |
| 帧数与映射一致、`size = 44 + 2 × 帧数` | ✓ | ✓ | ✓ | ✓ |
| 重跑可复现（两次 build 的 352 个 SHA-256 全一致） | ✓ | ✓ | ✓ | ✓ |

**短文件清单（23 个，均因源音本身短，按「若源短则如实」不补长）**

- Knight（9 个）：`ds7` 2.44 s、`e7` 2.31 s、`fs7` 2.59 s、`g7` 2.08 s、`gs7` 1.97 s、`a7` 1.78 s、`as7` 1.68 s、`b7` 2.35 s、`c8` 2.32 s。原因：VCSL Knight 最高几个源音本身只有 1.78–3.50 s（如 `F6` 文件 2.74 s、`A6` 文件 1.78 s、`C7` 文件 2.32 s），升调后可用长度不足 2.6 s。
- FM（14 个）：`a6` 2.48 s、`as6` 2.34 s、`cs7` 2.53 s、`d7` 2.39 s、`ds7` 2.26 s、`e7` 2.13 s、`f7` 2.01 s、`fs7` 1.90 s、`g7` 1.79 s、`gs7` 1.69 s、`a7` 1.59 s、`as7` 1.51 s、`b7` 1.42 s、`c8` 1.34 s。原因：FM 最高源音 `C7` 文件只有 2.68 s，C7 以上按 2^(Δ/12) 升调后依次变短（C8 = C7 升 12 → 约 1.34 s）。

**音高审计**（成品，`tool/sources_full88/audit_full88.py` → `output_pitch_audit.json`）

| id | 八度检查（88/88） | odd_frac 最小（越高越不像高八度） | half_frac 最大（越大越不像低八度） | 调律偏差（相对 A440，h1–h4 估计） |
|---|---|---:|---:|---|
| `kawai` | ✓ | 0.21（gs1/a1/as1，源音 A1 基频弱、奇次谐波少，属正常） | 0.08 | −23 … +12 音分（均值 −5.4） |
| `steinway` | ✓ | 0.34 | 0.12 | −29 … +17 音分（均值 −1.7） |
| `knight` | ✓ | 0.33 | 0.33（`c8`，源音含大量低频噪声所致；基频 4349 Hz = C8） | −16 … +64 音分（均值 +5.2） |
| `fm` | ✓ | 0.80 | 0.00 | −3 … +8 音分（均值 −1.0） |

源音调律（`audit_sources.py`）：Kawai −25…+12 音分；Steinway −27…+17 音分；Knight 低中音 −18…+17 音分，**最高几个音明显偏高**（C#7 +12、D#7 +27、F7 +30、G7 +28、A7 +41、B7 +64、C8 +66 音分）；FM −3…+7 音分。与旧 37 文件一样**未做自动校音**，偏差来自 VCSL 原始调律。

### 注意：Knight 低音区「FFT 最大峰」在 2×f0，不是高八度

Knight 的低音/中音源音（如 `Player_vl2_rr1_B1.wav`、`B2.wav`）本身**基频弱、二次谐波最强**，所以成品里 `c3.wav`、`cs3.wav`、`d3.wav`、`cs4.wav`、`d4.wav` 等的 FFT 最大峰落在 2×f0。判断八度要看基频与奇次谐波，不能只看最大峰：

| 文件 | 期望 | 实测（相对该文件最大峰） | 结论 |
|---|---|---|---|
| 新 `knight/c3.wav` | C3 = 130.81 Hz | 130.0 Hz (0.64)、261.3 Hz (1.00)、392.0 Hz (0.29)、522.7 Hz (0.09)、654.0 Hz (0.33) | **C3**（h1/h3/h5 齐全，仅 h2 最大） |
| 新 `knight/c4.wav` | C4 = 261.63 Hz | 262.0 Hz (1.00)、523.3 Hz (0.85)、786.0 Hz (0.15)、1049.3 Hz (0.32) | **C4**（正确） |
| 旧 `assets/sounds/knight/c3.wav` | C3 | 130.8 Hz (**0.00**)、261.9 Hz (1.00)、523.3 Hz (1.00)、786 Hz (0.18) | 实为 **C4**（只有偶次谐波，真高八度） |
| 旧 `assets/sounds/knight/c4.wav` | C4 | 261.6 Hz (0.01)、525.3 Hz (1.00)、1051 Hz (0.91) | 实为 **C5**（真高八度） |

全 88 个 Knight 文件用「期望基频的奇次谐波能量占比（odd_share）」复核：最小 0.38（没有接近 0 的高八度文件）；f0/2 处能量 > 0.15 的文件 0 个（没有低八度）；只有 9 个低音（`a0`、`as0`、`d1`、`cs1`、`f1`、`fs1`、`b1`、`c2`、`b7`）基频自身 < 0.05，但 h3/h5 很强（如 `a0`：h1 0.02、h3 0.08、h5 1.00）；`b7` 是因为 Knight 最高几个源音偏 +64 音分，f0 窗口没抓到（基频在 4101 Hz）。同法核对其余三套：`kawai`/`steinway`/`fm` 的 c3 最大峰都在 130 Hz；全 352 个文件的 odd-share 最小值 kawai 0.21、steinway 0.34、knight 0.33、fm 0.80，均无高/低八度文件。

## 7. 与任务说明的差异、偏差与限制

1. **Kawai / Knight 文件名比实际音高低一个八度**（实测，见第 2 节）：映射按实际音高；Kawai 的 `A#-1` 文件实为 A0（不是 A#0），所以 `a0.wav` ← `A#-1` 移调 **0**（任务写的「A#-1 降 1」基于 A#0，会低 1 个半音、不是 A0）；`as0.wav` ← `A#-1` +1，`b0.wav` ← `C0` −1。
2. **旧 37 文件里 Kawai/Knight 高一个八度**（旧脚本按文件名当音高）：已知 bug；旧 `assets/sounds/` 未动；full88 按标准音高生成。切换后 Kawai/Knight 的 C3–C6 会比旧文件低一个八度（与 Steinway/FM 对齐）。Steinway/FM 的 c3–c6 与旧文件同源同移调（音高一致）。
3. **Steinway 有 A#0 源**：A0/B0 用 `A#0`（−1/+1），不用任务写的 `C1`（−3/+1）。
4. **Steinway 有 F#7 / G#7 源**：C8 用 `G#7` 升 4（`as7` +2、`b7` +3），只有 FM 用 `C7` 升 12。Kawai/Knight 的 `C7` 文件实际是 C8 → C8 移调 0。
5. **FM 有 G#0 / E0 / C0 源**：A0 用 `G#0` +1、A#0 用 `G#0` +2、B0 用 `C1` −1（不是 `C0`）；`C0`、`E0` 两个源音对 A0–C8 无用，未下载、未使用。
6. **Knight 源音清单与旧脚本注释不同**：仓库是 A/B −1–6、C# 0–6、**C7**（没有 C#7）、D#/F/G 0–6；`PitchValueConversionChart.txt` 证实 45 个采样对应键 21,23,…,107,108。
7. **Kawai v3 没有 G6**（只有 v1/v2）：Kawai 源音 37 个（不是 38）；G7（`g7.wav`）取 `F#6` 升 1。
8. **23 个文件短于 2.6 s**（Knight 9 + FM 14，见第 6 节清单）：源音本身短，按「若源短则如实」处理，未循环/补长；因此每套大小 20.18 / 20.18 / 19.84 / 19.39 MB，总 **79.60 MB**（若 352 个都满 2.6 s 才是 80.74 MB）。最短短到 1.34 s（FM `c8`）、1.68 s（Knight `as7`）。
9. **FM 高音区全部由 C7 升调**（cs7…b7 +1…+11、c8 +12）：FM 源音每 4 半音一个、最高到 C7，这是该音色在高音区的固有代价；低音 A0/A#0 为 G#0 升 1/2 半音。
10. **Knight 最高几个音源电平极低**：源音峰值 `F6` 0.041、`D#6` 0.067、`C#6` 0.083、`G6` 0.090、`A6` 0.095、`B6` 0.113、`C7` 0.135（整套源音峰值范围 0.041–0.510）。统一增益 1.624 后，`f7`/`fs7` 输出峰值仅 0.103/0.104（起音 0.5 s RMS 0.0096–0.0098，可闻但明显偏轻），`a6`–`b7` 约 0.22–0.29。这是 VCSL 原始录音电平，沿用「每套统一增益」未做逐音归一化。
11. **单声道取单路**：因 L/R 相关系数最低 −0.87，未用 (L+R)/2；因此与旧立体声版在音色/电平上有细微差别（旧版是 L/R 双声道原样）。
12. **未做自动校音**：Knight 高音区偏高最多 +66 音分（C8）、B7 +64 音分；输出如实继承。若后续希望严格 A440，可在 `render_note` 的 ratio 上乘 `2^(−cents/1200)` 后重跑（会偏离旧流程）。
13. **Knight 低音区 FFT 最大峰在 2×f0（不是高八度）**：`knight/c3.wav` 基频 130.0 Hz（C3，0.64）、最大峰 261.3 Hz 是二次谐波（1.00）；旧 `knight/c3.wav` 在 130.8 Hz 处为 0.00。详见第 6 节「注意」小节。
14. **源目录自包含**：`tool/sources_full88/<bank>/` 放齐了全部 144 个用到的源文件（79 个下载 + 65 个从 `tool/sources/` 原样复制，未改动 `tool/sources/`）；脚本查找顺序是 `tool/sources_full88` → `tool/sources`，`build` 会用满 37/42/45/20 个源音（日志 `sources 45/45`），`mapping_full88.json` 可逐文件核对。
15. **未运行 Flutter 构建 / 未改 lib、pubspec、旧 assets**：本任务只新增 staging 素材、脚本与文档。

## 8. 切换步骤（把 staging 替换到 `assets/sounds`，切换前先备份旧 37 个）

> 以下由主任务/集成时执行；本任务只生成 staging。假设在项目根 `piano_app/` 下用 PowerShell。

```powershell
# 0) 先确认 staging 自检通过
python tool/prepare_full88.py verify

# 1) 备份旧素材（整个 sounds 目录：四套各 37 个 + metronome + songs，约 80 MB）
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
Copy-Item assets/sounds "assets/sounds_c3c6_backup_$stamp" -Recurse

# 2) 复制 staging 覆盖同名文件（新 88 个是旧 37 个的超集：C3–C6 同名覆盖，其余 51 个为新增）
foreach ($b in 'kawai','steinway','knight','fm') {
  Copy-Item "assets/sounds_full88/$b/*.wav" "assets/sounds/$b/" -Force
}

# 3) 切换后校验（应为 88/88、大小与 staging 完全一致）
python tool/prepare_full88.py verify --out assets/sounds
```

> **实际状态（2026-12-29 17:32，主任务执行）**：`assets/sounds/<tone>/` 已切换为 88 个/套，与 staging 逐文件 SHA-256 一致；旧 37 个/套的备份在 `tool/sounds37_backup/{kawai,steinway,knight,fm}/`（共 148 个）。切换后校验 `python tool/prepare_full88.py verify --out assets/sounds` 通过（352 个、79.60 MB、329 满长 + 23 短）。`pubspec.yaml` 未变（仍按 `assets/sounds/<tone>/` 目录引用，未加入 `assets/sounds_full88/`）；`lib/` 的范围仍是 C3–C6（48–84），88 键范围由 88 键 UI/引擎任务改。

**其余需要同步的点（不在本任务范围）**

- `pubspec.yaml` 的 assets 段目前是目录形式 `assets/sounds/kawai/ … assets/sounds/fm/`，新文件在同目录下**无需逐文件登记、也无需改 pubspec**。**不要**把 `assets/sounds_full88/` 加进 pubspec（否则 staging 会让包体翻倍）；切换确认后可把 staging 目录移出仓库或删除。
- 88 键范围需要 `lib/` 侧把 `kLowestMidi/kHighestMidi` 从 48/84 改为 21/108（`lib/piano_layout.dart`，当前仍是 C3–C6；`lib/practice/piano88_layout.dart` 是 88 键布局任务的部分）。`noteFileName(midi)` 已经能生成 `a0.wav … c8.wav`，无需改命名逻辑。
- 若只复制素材、暂不切 88 键 UI：现有 C3–C6 仍可工作（c3–c6 全部覆盖为新的标准音高版本；Kawai/Knight 会比旧文件低一个八度）。
- 回滚：

```powershell
Remove-Item assets/sounds -Recurse -Force
Copy-Item "assets/sounds_c3c6_backup_$stamp" assets/sounds -Recurse
# 并把 lib 的 kLowestMidi/kHighestMidi 改回 48/84
```

- 建议切换后在真机/桌面上对比：A0（Kawai 用 `A#-1` 源 0 移调、Steinway 用 `A#0` 降 1、Knight 用 `A-1` 源、FM 用 `G#0` 升 1）、C4 与旧版同时切换试听（Steinway/FM 应与旧版一致，Kawai/Knight 应低一个八度且与其余两套同高）、C8（Kawai/Knight 为真实 C8 源、Steinway 为 G#7 升 4、FM 为 C7 升 12）。

## 9. 文件布局与复现

```text
piano_app/
├─ assets/
│  ├─ sounds/                          # 旧素材，未改动（四套各 37 个）
│  └─ sounds_full88/                   # 本次新增 staging
│     ├─ kawai/      a0.wav … c8.wav   # 88 个，20.18 MB
│     ├─ steinway/   a0.wav … c8.wav   # 88 个，20.18 MB
│     ├─ knight/     a0.wav … c8.wav   # 88 个，19.84 MB
│     └─ fm/         a0.wav … c8.wav   # 88 个，19.39 MB
├─ tool/
│  ├─ prepare_full88.py                # 新增：download / build / verify / all（--banks、--out）
│  ├─ sources/                         # 旧源音缓存（未改动）；full88 源目录已自包含，脚本仍会回退读取这里
│  └─ sources_full88/                  # 新增
│     ├─ kawai/ steinway/ knight/ fm/  # 全部 144 个用到的源文件：kawai 37 / steinway 42 / knight 45 / fm 20
│     │                                #   = 本次新下载 79 个（约 338 MB）+ 从 tool/sources 原样复制的 65 个（约 269 MB），共约 607 MB
│     ├─ mapping_full88.json           # 逐文件映射（target/source/shift/frames）+ 每套统计
│     ├─ source_pitch_audit.json       # 144 个源音的音高/调律核对
│     ├─ output_pitch_audit.json       # 352 个成品的八度/调律核对
│     ├─ audit_sources.py / audit_full88.py  # 上述两个核对的脚本
│     ├─ vcsl_tree.json                # VCSL master 文件树（源音清单来源，2026-12-29）
│     └─ download.log                  # 本次下载日志（144 个请求，0 失败）
└─ docs/TONES_FULL88.md                # 本文档
```

```powershell
# 需要 Python 3 + numpy（本机 Python 3.12.4 / numpy 2.5.5）
python tool/prepare_full88.py all              # 下载缺失源 + 生成 + 校验（源已缓存时约 21 s）
python tool/prepare_full88.py download         # 仅下载到 tool/sources_full88/<bank>/（已有的跳过）
python tool/prepare_full88.py build            # 仅生成 assets/sounds_full88/<bank>/*.wav（先清掉该目录旧 wav）
python tool/prepare_full88.py verify           # 仅校验 staging
python tool/prepare_full88.py verify --out assets/sounds   # 切换后校验正式目录
python tool/prepare_full88.py all --banks kawai            # 只重做一套
python tool/sources_full88/audit_sources.py    # 源音八度/调律核对
python tool/sources_full88/audit_full88.py     # 成品八度/调律核对
```

**下载说明（网络）**：默认直连 `raw.githubusercontent.com`，失败自动回退 `https://ghproxy.net/` 前缀镜像；`VCSL_MIRROR=https://ghproxy.net/` 可强制只走镜像（设为空字符串则只直连）。路径用 `urllib.parse.quote` 编码（空格 → `%20`、`#` → `%23`）。只使用 A0–C8 实际用到的 144 个源文件（Kawai 37、Steinway 42、Knight 45、FM 20）；其中 65 个旧 `tool/sources/` 已有，本次已原样复制到 `tool/sources_full88/<bank>/` 使 staging 自包含（脚本下载时也会复用/跳过已有文件，`tool/sources/` 未改动）。

## 10. 许可与致谢

- **VCSL（Versilian Community Sample Library）**，作者 Versilian Studios / Sam Gossner 及贡献者，许可 **CC0 1.0 Universal**。
- 使用的子库：`Grand Piano, Kawai`（v3）；`Grand Piano, Steinway B`（vl3 Close）；`Upright Piano, Knight`（vl2，Simon Dalzell / Ivy Audio，VSCO 2 Pro）；`TX81Z / FM Piano`（vl3）。
- CC0 不要求署名；App 内仍保留 `source` 字段以便溯源。
