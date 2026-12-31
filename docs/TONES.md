# 音色说明（TONES · 旧 37 音阶段）

> **v0.3 起 `assets/sounds/<tone>/` 已切换为完整 88 键（A0–C8）单声道 2.6s 素材**，并修正了 Kawai/Knight 旧素材高八度问题。当前权威说明见 [TONES_FULL88.md](TONES_FULL88.md)；本文保留为最初 37 音（C3–C6，立体声 3.2s）阶段的历史记录与听感备注。

> 面向 App「音色备注」文案与素材维护。Kawai 现有素材的下载/处理细节见 [ASSETS.md](ASSETS.md)；本文补充三套新音色，并汇总四套音色的对照信息。
>
> 全部音频素材来自 **Versilian Community Sample Library (VCSL)**，许可 **CC0 1.0 Universal**（公共领域：可商用、可修改、无需署名）。仓库：<https://github.com/sgossner/VCSL>

## 1. 音色总览

| # | id | 显示名 | 副标题 | VCSL 来源路径 | 力度层 | 源音（仓库可用） | C3–C6 最大移调 | 输出目录 | 文件数 | 总大小 | 峰值范围 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | `kawai` | Kawai 三角钢琴 | KAWAI GRAND · C3–C6 | `Chordophones/Zithers/Grand Piano, Kawai/Sustains` | v3 | 17 个：C3–C6、D3–D4、E3–E4、F#3–F#4、G#3–G#4、A#3–A#4、D#5、F#5、A5（脚本内固定清单） | ±1 半音 | `assets/sounds/kawai/` | 37 | 19.92 MB | 0.485–0.900 |
| 2 | `steinway` | Steinway B 三角钢琴 | STEINWAY B · C3–C6 | `Chordophones/Zithers/Grand Piano, Steinway B/Sus` | v3（Close 近场） | 42 个：C/D/E/F#/G# 各 1–7 八度，A# 0–6 八度 | ±1 半音 | `assets/sounds/steinway/` | 37 | 19.92 MB | 0.484–0.900 |
| 3 | `knight` | Knight 立式钢琴 | KNIGHT UPRIGHT · C3–C6 | `Chordophones/Zithers/Upright Piano, Knight/Sustains` | v2（Player） | 45 个：A/B −1–6 八度，C# 0–7，D#/F/G 0–6 | ±1 半音 | `assets/sounds/knight/` | 37 | 19.92 MB | 0.327–0.900 |
| 4 | `fm` | TX81Z FM 电钢琴 | TX81Z FM · C3–C6 | `Electrophones/TX81Z/FM Piano` | v3 | 22 个：C 0–7 八度，E/G# 0–6 八度 | ±2 半音 | `assets/sounds/fm/` | 37 | 19.92 MB | 0.712–0.900 |

每套均为 37 个文件（C3–C6 全部半音），文件名与 Kawai 完全一致（小写、升号写作 `s`）：
`c3.wav, cs3.wav, d3.wav, ds3.wav, e3.wav, f3.wav, fs3.wav, g3.wav, gs3.wav, a3.wav, as3.wav, b3.wav, c4.wav, … , c6.wav`。
单个文件固定 **564,524 字节**（44 字节 WAV 头 + 141,120 帧 × 2 声道 × 16-bit）。三套新音色合计 **59.76 MB**（62,662,164 字节）；连同 Kawai 四套共 111 个文件、79.68 MB。

## 2. App「音色备注」对照（与 `lib/piano_tone.dart` 当前定义逐字一致）

| id | name | shortName | tagline | note | source | license |
|---|---|---|---|---|---|---|
| `kawai` | Kawai 三角钢琴 | Kawai | 温暖均衡，适合日常练习与流行曲目 | Kawai 三角钢琴 v3 力度层；C3–C6 半音重采样，温暖均衡，低频不浑。 | VCSL · Grand Piano, Kawai | CC0 1.0 |
| `steinway` | Steinway B 三角钢琴 | Steinway B | 明亮开阔，音乐厅般的颗粒感 | Steinway B 近场采样 vl3 层；C/D/E/F#/G#/A# 源音重采样，明亮开阔、颗粒清晰。 | VCSL · Grand Piano, Steinway B | CC0 1.0 |
| `knight` | Knight 立式钢琴 | Knight | 朴素亲切，像琴房里的立式琴 | Knight 立式钢琴 vl2 层；A/B/C#/D#/F/G 源音重采样，质朴亲切、中频饱满。 | VCSL · Upright Piano, Knight | CC0 1.0 |
| `fm` | TX81Z FM 电钢琴 | FM 电钢 | 80 年代数字电钢，清亮带金属感 | Yamaha TX81Z FM 电钢琴 vl3 层；C/E/G# 源音重采样，清亮、带金属感的 80 年代数字音色。 | VCSL · TX81Z / FM Piano | CC0 1.0 |

若后续调整文案，请以 `lib/piano_tone.dart` 为准并同步更新本表。

## 3. 通用处理规格（三套新音色，与 Kawai 脚本一致）

| 步骤 | 做法 |
|---|---|
| 读取 | 源采样为 24-bit PCM（FM 为单声道）；归一化为 float；单声道复制为左右声道 |
| 起点 | 包络 `|x|` 首次超过 `max(0.006, 2% × 源峰值)` 的位置，再向前保留 4 ms |
| 移调 | FFT 重采样，`ratio = 2^(Δ/12)`（Δ = 目标音 − 源音，半音）；频域截断/补零后逆变换并乘以 `m/n` 保持幅度 |
| 长度 | 截取 3.2 s（141,120 帧）；源采样不足 3.2 s 时如实变短（本次 0 例） |
| 淡入/淡出 | 3 ms 线性淡入；300 ms 半余弦淡出 |
| 电平 | 每套音色统一增益，使全套最高峰值 = 0.900（保留源文件之间的相对电平，不做逐音归一化） |
| 输出 | 44.1 kHz / 16-bit / 立体声 PCM WAV（Python `wave` 写入，无额外 chunk） |

与既有 Kawai 脚本（`tool/prepare_samples.py`）相比只有两处实现差异：起点阈值由固定 0.006 放宽为 `max(0.006, 2% 峰值)`（适配电平差异更大的 24-bit 源），以及支持 24-bit/单声道读取；输出规格、淡入淡出、归一化策略完全一致。

## 4. Steinway B 三角钢琴（`steinway`）

**来源与采样**

- 仓库路径：`Chordophones/Zithers/Grand Piano, Steinway B/Sus/`
- 文件模板：`JHPiano_Sus_Close_{note}_vl3_rr1.wav`（vl3 力度层、rr1、Close 近场拾音）
- 原始格式：44.1 kHz / 24-bit / 立体声，原始峰值最高约 0.94
- 仓库可用源音（126 个文件 = 42 个音 × vl2/vl3/vl4 三层）：C/D/E/F#/G# 各 1–7 八度，A# 0–6 八度
- 本次下载 19 个（只取 C3–C6 用到的）：C3–C6、D3–D5、E3–E5、F#3–F#5、G#3–G#5、A#3–A#5；共 123.32 MB，存于 `tool/sources/steinway/`
- 源音缺失：无，未触发“最近可用源音”回退

**重采样映射（37 个目标音）**

| 目标 | 源音 | 移调 | 目标 | 源音 | 移调 | 目标 | 源音 | 移调 |
|---|---:|---:|---|---:|---:|---|---:|---:|
| `c3.wav` | C3 | +0 | `cs4.wav` | C4 | +1 | `d5.wav` | D5 | +0 |
| `cs3.wav` | C3 | +1 | `d4.wav` | D4 | +0 | `ds5.wav` | D5 | +1 |
| `d3.wav` | D3 | +0 | `ds4.wav` | D4 | +1 | `e5.wav` | E5 | +0 |
| `ds3.wav` | D3 | +1 | `e4.wav` | E4 | +0 | `f5.wav` | E5 | +1 |
| `e3.wav` | E3 | +0 | `f4.wav` | E4 | +1 | `fs5.wav` | F#5 | +0 |
| `f3.wav` | E3 | +1 | `fs4.wav` | F#4 | +0 | `g5.wav` | F#5 | +1 |
| `fs3.wav` | F#3 | +0 | `g4.wav` | F#4 | +1 | `gs5.wav` | G#5 | +0 |
| `g3.wav` | F#3 | +1 | `gs4.wav` | G#4 | +0 | `a5.wav` | G#5 | +1 |
| `gs3.wav` | G#3 | +0 | `a4.wav` | G#4 | +1 | `as5.wav` | A#5 | +0 |
| `a3.wav` | G#3 | +1 | `as4.wav` | A#4 | +0 | `b5.wav` | A#5 | +1 |
| `as3.wav` | A#3 | +0 | `b4.wav` | A#4 | +1 | `c6.wav` | C6 | +0 |
| `b3.wav` | A#3 | +1 | `c5.wav` | C5 | +0 |  |  |  |
| `c4.wav` | C4 | +0 | `cs5.wav` | C5 | +1 |  |  |  |

移调范围 0 或 +1 半音（最大 1），每个源音同时服务自身与上方半音，全部在 ±1 半音设计内。

**输出与自检**

- 目录 `assets/sounds/steinway/`：37 个文件，19.92 MB（20,887,388 字节）
- 统一增益 0.960（−0.3 dB；原始最大峰值 0.937 → 0.900）
- 峰值范围 0.484–0.900（最轻：e5/f5 0.484；最响：c5/cs5 0.900）；RMS 0.044–0.077
- 源音固有音准偏差 −3 ~ +3 音分（均值 −0.3）；输出实测音高偏差约 −5 ~ +4 音分（测量步进 1 音分）
- 无削波、无静音、无 0 字节

**听感与定位**：明亮开阔、颗粒清晰。Close 近场拾音保留了起音瞬态和丰富泛音，中高频比 Kawai 更亮、更有“厅感”，弦列共鸣开阔；适合古典、独奏和需要空间感、亮度的曲目。

## 5. Knight 立式钢琴（`knight`）

**来源与采样**

- 仓库路径：`Chordophones/Zithers/Upright Piano, Knight/Sustains/`
- 文件模板：`Player_vl2_rr1_{note}.wav`（vl2 力度层、rr1、Player 视角）
- 原始格式：44.1 kHz / 24-bit / 立体声，原始峰值最高约 0.47
- 仓库可用源音（90 个文件 = 45 个音 × vl1/vl2 两层）：A、B 为 −1–6 八度；C# 为 0–7 八度；D#、F、G 为 0–6 八度
- 本次下载 19 个：B2、C#3–C#5、D#3–D#5、F3–F5、G3–G5、A3–A5、B3–B5；共 67.83 MB，存于 `tool/sources/knight/`
- 源音缺失：无，未触发回退

**重采样映射（37 个目标音）**

| 目标 | 源音 | 移调 | 目标 | 源音 | 移调 | 目标 | 源音 | 移调 |
|---|---:|---:|---|---:|---:|---|---:|---:|
| `c3.wav` | B2 | +1 | `cs4.wav` | C#4 | +0 | `d5.wav` | C#5 | +1 |
| `cs3.wav` | C#3 | +0 | `d4.wav` | C#4 | +1 | `ds5.wav` | D#5 | +0 |
| `d3.wav` | C#3 | +1 | `ds4.wav` | D#4 | +0 | `e5.wav` | D#5 | +1 |
| `ds3.wav` | D#3 | +0 | `e4.wav` | D#4 | +1 | `f5.wav` | F5 | +0 |
| `e3.wav` | D#3 | +1 | `f4.wav` | F4 | +0 | `fs5.wav` | F5 | +1 |
| `f3.wav` | F3 | +0 | `fs4.wav` | F4 | +1 | `g5.wav` | G5 | +0 |
| `fs3.wav` | F3 | +1 | `g4.wav` | G4 | +0 | `gs5.wav` | G5 | +1 |
| `g3.wav` | G3 | +0 | `gs4.wav` | G4 | +1 | `a5.wav` | A5 | +0 |
| `gs3.wav` | G3 | +1 | `a4.wav` | A4 | +0 | `as5.wav` | A5 | +1 |
| `a3.wav` | A3 | +0 | `as4.wav` | A4 | +1 | `b5.wav` | B5 | +0 |
| `as3.wav` | A3 | +1 | `b4.wav` | B4 | +0 | `c6.wav` | B5 | +1 |
| `b3.wav` | B3 | +0 | `c5.wav` | B4 | +1 |  |  |  |
| `c4.wav` | B3 | +1 | `cs5.wav` | C#5 | +0 |  |  |  |

移调范围 0 或 +1 半音（最大 1）：白键 C 取下方 B 升半音，其余音直接使用最近的 A/B/C#/D#/F/G 源音，全部在 ±1 半音设计内。

**输出与自检**

- 目录 `assets/sounds/knight/`：37 个文件，19.92 MB（20,887,388 字节）
- 统一增益 1.93（+5.7 dB；原始最大峰值 0.466 → 0.900）
- 峰值范围 0.327–0.900（最轻：as5 0.327、a5 0.329、c6 0.333；最响：a3/as3 0.900）；RMS 0.014–0.093
- 源音固有音准偏差 **+1 ~ +14 音分**（均值 +6.5；F5 +14、A5 +13、C#5 +13，高音区偏高）；输出继承同样偏差（实测 +1 ~ +14 音分），未做自动校音
- 无削波、无静音、无 0 字节

**听感与定位**：朴素亲切，像琴房里的立式琴。中频饱满、箱体感明显，起音比三角琴“钝”一点；高音区衰减很快（A5/A#5 在 1 秒处 RMS 仅约 0.001），是立式钢琴短弦的自然特征。适合练习、民谣、流行伴奏和需要复古/居家氛围的曲目。

## 6. TX81Z FM 电钢琴（`fm`）

**来源与采样**

- 仓库路径：`Electrophones/TX81Z/FM Piano/`
- 文件模板：`FMPiano_{note}_vl3.wav`（vl3 力度层）
- 原始格式：44.1 kHz / 24-bit / **单声道**，原始峰值仅约 0.19
- 仓库可用源音（66 个文件 = 22 个音 × vl1/vl2/vl3 三层）：C 0–7 八度，E、G# 0–6 八度
- 本次下载 10 个：C3–C6、E3–E5、G#3–G#5；共 7.86 MB，存于 `tool/sources/fm/`
- 源音缺失：无，未触发回退

**重采样映射（37 个目标音）**

| 目标 | 源音 | 移调 | 目标 | 源音 | 移调 | 目标 | 源音 | 移调 |
|---|---:|---:|---|---:|---:|---|---:|---:|
| `c3.wav` | C3 | +0 | `cs4.wav` | C4 | +1 | `d5.wav` | C5 | +2 |
| `cs3.wav` | C3 | +1 | `d4.wav` | C4 | +2 | `ds5.wav` | E5 | -1 |
| `d3.wav` | C3 | +2 | `ds4.wav` | E4 | -1 | `e5.wav` | E5 | +0 |
| `ds3.wav` | E3 | -1 | `e4.wav` | E4 | +0 | `f5.wav` | E5 | +1 |
| `e3.wav` | E3 | +0 | `f4.wav` | E4 | +1 | `fs5.wav` | E5 | +2 |
| `f3.wav` | E3 | +1 | `fs4.wav` | E4 | +2 | `g5.wav` | G#5 | -1 |
| `fs3.wav` | E3 | +2 | `g4.wav` | G#4 | -1 | `gs5.wav` | G#5 | +0 |
| `g3.wav` | G#3 | -1 | `gs4.wav` | G#4 | +0 | `a5.wav` | G#5 | +1 |
| `gs3.wav` | G#3 | +0 | `a4.wav` | G#4 | +1 | `as5.wav` | G#5 | +2 |
| `a3.wav` | G#3 | +1 | `as4.wav` | G#4 | +2 | `b5.wav` | C6 | -1 |
| `as3.wav` | G#3 | +2 | `b4.wav` | C5 | -1 | `c6.wav` | C6 | +0 |
| `b3.wav` | C4 | -1 | `c5.wav` | C5 | +0 |  |  |  |
| `c4.wav` | C4 | +0 | `cs5.wav` | C5 | +1 |  |  |  |

移调范围 −1 ~ +2 半音（最大 2：如 d3←C3、fs3←E3、as3←G#3 升 2 个半音；ds3←E3、b3←C4 降 1 个半音），全部在 ±2 半音设计内。

**输出与自检**

- 目录 `assets/sounds/fm/`：37 个文件，19.92 MB（20,887,388 字节）
- 统一增益 4.82（+13.7 dB；原始最大峰值 0.187 → 0.900）
- 峰值范围 0.712–0.900（最轻：d5 0.712；最响：c3/cs3 0.900）；RMS 0.085–0.145
- 源音音准 0 ~ +2 音分（基本等于 A440）；输出实测 −1 ~ +3 音分
- 源为单声道，输出左右声道完全相同（L = R）；无削波、无静音、无 0 字节

**听感与定位**：Yamaha TX81Z 的 FM 合成电钢，80 年代数字音色。起音带清脆的金属/铃音泛音，延音平稳、衰减慢，全套响度最均匀；与三套原声钢琴区分度大，适合流行、复古、电子和合成器流行曲目。注意它是 FM 电钢琴音色，不是原声钢琴采样。

低音延音较长：3.2 s 结束时 c3 尾部 RMS 仍约 0.044（约 −26 dBFS），由 300 ms 淡出平滑收尾；如需更长延音可调大 `DURATION` 并重新生成。

## 7. Kawai 三角钢琴（现有，`kawai`）

- 目录 `assets/sounds/kawai/`：37 个文件，19.92 MB；来源 `Chordophones/Zithers/Grand Piano, Kawai/Sustains`，v3 层，17 个源音（C3、D3、E3、F#3、G#3、A#3、C4、D4、E4、F#4、G#4、A#4、C5、D#5、F#5、A5、C6），C3–C6 最大移调 ±1 半音，统一增益 +10.7 dB，输出峰值 0.485–0.900。
- 生成脚本 `tool/download_kawai.py` + `tool/prepare_samples.py`；详见 [ASSETS.md](ASSETS.md)。
- 本次未改动 Kawai 任何素材；`assets/sounds/kawai/` 子目录由主任务从原 `assets/sounds/*.wav` 迁移而来。

## 8. 验收自检结果

| 检查项 | Steinway | Knight | FM |
|---|---|---|---|
| 文件数（应为 37） | 37 | 37 | 37 |
| 文件名覆盖 C3–C6 全部半音 | ✓ | ✓ | ✓ |
| 采样率 / 声道 / 位深 | 44100 / 2 / 16 | 44100 / 2 / 16 | 44100 / 2 / 16 |
| 时长 | 3.200 s（37/37） | 3.200 s（37/37） | 3.200 s（37/37） |
| 每文件字节数 | 564,524 | 564,524 | 564,524 |
| 总大小 | 19.92 MB | 19.92 MB | 19.92 MB |
| 峰值范围 | 0.484–0.900 | 0.327–0.900 | 0.712–0.900 |
| RMS 范围（双声道） | 0.044–0.077 | 0.014–0.093 | 0.085–0.145 |
| 静音 / 0 字节文件 | 无 | 无 | 无 |
| 削波样本（`|x| ≥ 0.999`） | 0 | 0 | 0 |
| 最大 `|DC|` | ≤ 0.0001 | ≤ 0.0001 | ≤ 0.0002 |
| 淡出结束（末 64 采样最大幅度） | < 0.0001 | < 0.0001 | < 0.0001 |
| 输出音高偏差（实测 vs A440） | −5 ~ +4 音分 | +1 ~ +14 音分 | −1 ~ +3 音分 |
| 生成可重复（重跑后 SHA-256 对比） | 111 个文件哈希一致 | 同左 | 同左 |

自检命令：`python tool/prepare_tones.py verify`（通过时输出 `verify: OK`）。

## 9. 复现与文件布局

```text
piano_app/
├─ tool/
│  ├─ prepare_tones.py                    # 新音色：下载 + 生成 + 自检（本次新增）
│  ├─ prepare_samples.py / download_kawai.py   # Kawai（现有，未改动）
│  └─ sources/
│     ├─ kawai/                           # 现有 34 个源文件
│     ├─ steinway/                        # 19 个源文件，123.32 MB
│     ├─ knight/                          # 19 个源文件，67.83 MB
│     └─ fm/                              # 10 个源文件，7.86 MB
├─ assets/sounds/
│  ├─ kawai/    c3.wav … c6.wav           # 37 个（现有）
│  ├─ steinway/                           # 37 个
│  ├─ knight/                             # 37 个
│  └─ fm/                                 # 37 个
└─ docs/TONES.md                          # 本文档
```

```powershell
# 需要 Python 3 + numpy
python tool/prepare_tones.py all        # 下载缺失源采样 + 生成三套音色 + 自检
python tool/prepare_tones.py download   # 仅下载到 tool/sources/{steinway,knight,fm}/
python tool/prepare_tones.py build      # 仅生成 assets/sounds/{steinway,knight,fm}/
python tool/prepare_tones.py verify     # 仅自检（格式/时长/静音/峰值）

# 只重做一套：
python tool/prepare_tones.py all --banks knight
```

**下载说明（网络）**

- 本机网络无法直连 `raw.githubusercontent.com`（连接被重置），因此脚本默认先走 `https://ghproxy.net/` 前缀镜像（与 raw 文件逐字节一致），失败后再尝试直连；可用环境变量 `VCSL_MIRROR` 换成其他镜像（设为空字符串则只直连）。
- 路径统一用 `urllib.parse.quote` 编码（空格 → `%20`、`#` → `%23`）。
- 脚本只下载 C3–C6 实际用到的 48 个源文件（三套合计 199.01 MB），其余源音留在仓库按需取用；若某个源音文件缺失，`build` 会自动改用最近可用音并在输出里以 `OUT-OF-RANGE:` 标出（本次未发生）。

## 10. 偏差、限制与备注

1. **源音清单与任务摘要的差异**：Steinway 仓库实际为 C/D/E/F#/G# 各 1–7 八度、A# 仅 0–6 八度（任务摘要写作“每八度 C1–C7”）；Knight 实际为 A/B −1–6、C# 0–7、D#/F/G 0–6；FM 实际为 C 0–7、E/G# 0–6。已按仓库实际清单核对，均不影响 C3–C6 覆盖。
2. **无源音缺失**：三套均未触发“最近可用源音”回退；实测最大移调 Steinway 1、Knight 1、FM 2 半音，均在要求内。
3. **格式差异**：VCSL 原始文件为 24-bit PCM（Kawai 来源文件为 16-bit），FM 为单声道；脚本已处理并统一输出 16-bit 立体声（FM 左右声道相同）。
4. **未做自动校音**：Knight 立式琴源采样整体偏高（+1 ~ +14 音分），输出如实继承——这是 VCSL 原始调律，不是处理误差。如后续希望严格 A440，可在 `render_note` 的 `ratio` 上乘 `2^(-cents/1200)` 后重跑；但这会偏离与 Kawai 一致的处理链路，故本次未做。
5. **单层采样**：每套只用一层力度（与 Kawai 一致），没有强弱奏采样；力度由 App 的音量/包络模拟。若需力度层，可加采 vl2/vl4 并扩展脚本。
6. **逐音峰值不均**：统一增益以每套最高样本为准，高音区（Steinway e5/f5 0.484、Knight a5/as5 0.327–0.329 等）峰值明显低于 0.9，这是源采样自身电平决定的，与 Kawai 的归一化策略一致。
7. **FM 截断**：FM 低音延音长，3.2 s 处仍在衰减，由 300 ms 淡出收尾；这是固定 3.2 s 规格的结果，与 Kawai/Steinway/Knight 一致。
8. **未运行 Flutter 构建**：由主任务负责；本任务仅新增/生成音频素材、脚本与文档，未改动 `lib/`、`pubspec.yaml`、`android/` 以及已有 Kawai 素材。

## 11. 许可与致谢

- **VCSL（Versilian Community Sample Library）**，作者 Versilian Studios / Sam Gossner 及贡献者，许可 **CC0 1.0 Universal**。
- 使用的库内乐器：`Grand Piano, Steinway B`；`Upright Piano, Knight`；`TX81Z / FM Piano`（以及现有 `Grand Piano, Kawai`）。
- CC0 不要求署名；App 内仍保留 `source` 字段以便溯源。
