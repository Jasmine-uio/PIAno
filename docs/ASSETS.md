# 音频素材说明（历史 37 音阶段）

> **v0.3 起素材已换成 88 键 A0–C8 单声道 2.6s（4 套）**，并修正 Kawai/Knight 高八度问题；请以 [TONES_FULL88.md](TONES_FULL88.md) 为准。本文保留最初 Kawai 37 音处理记录。

> 现共 4 套音色（Kawai / Steinway B / Knight / TX81Z FM）。本文记录初版 Kawai 素材；三套新音色、映射与对照表见 [TONES.md](TONES.md)。

## 当前使用

- 来源：Versilian Community Sample Library (VCSL) — Grand Piano, Kawai / Sustains
- 许可：CC0 1.0 Universal（公共领域，可商用，无需署名）
- 仓库：https://github.com/sgossner/VCSL
- 原始文件：44.1 kHz / 16-bit / 立体声 WAV，力度层 v3（文件名 `GPiano_sus_*_v3_rr1_Player.wav`）

## 处理

- 覆盖范围：C3–C6（37 个半音）
- 对每个目标音，从最近的原始采样做高保真重采样（最大 ±2 个半音）
- 保留 3.2 秒，加 3 ms 淡入与 300 ms 淡出，整体增益 +10.7 dB（峰值约 0.9）
- 输出：44.1 kHz / 16-bit / 立体声 PCM WAV，共 37 个，约 19.9 MB
- 生成脚本：`tool/prepare_samples.py`

## 重新生成

```powershell
# 1. 下载原始采样（34 个文件，约 66 MB）
python tool/download_kawai.py
# 2. 生成 assets/sounds/*.wav
python tool/prepare_samples.py
```

## 后续可选

- 若要更真实的强弱变化，可增加 v2 / v4 力度层（当前仅 v3；App 可用音量模拟力度）
- 若要 88 键全覆盖，可扩展目标范围到 A0–C8，并补采 A0–B2 / C#6–C8 的原始音
- 若要更换音色，只需替换 `tool/sources` 与生成脚本，保持 `assets/sounds/` 的文件命名约定
