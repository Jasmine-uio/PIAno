# 应用图标说明

## 来源

- 原图：用户提供的插画（蓝发女仆角色弹钢琴），1280×1280 正方形 JPEG。
- 备份：`tool/icon/app_icon_source.jpg`（与原图逐字节一致，SHA-256 相同）。
- 主题色：`#747EB4`，取自角色头发的主色，用于自适应图标的背景色。

## 处理方式

- 生成脚本：`tool/icon/generate_icons.py`（Python + Pillow）。
- 原图为正方形，所有图标都由原图直接做 Lanczos 高质量等比缩放，**不拉伸、不裁切**。
- 传统（legacy）图标与 Web 普通图标：整张插画铺满画布（full-bleed）。
- Android 8+ 自适应图标：108dp 画布，插画放在中央 76dp 区域（透明留边），
  这样 72dp 的可见遮罩（圆形 / 圆角方形 / 超椭圆）都能看到完整插画，
  `66dp` 安全区内完整包含脸部；背景为纯色 `#747EB4`。
- Web maskable 图标：插画占画布 80%，四周用 `#747EB4` 填充，
  保证 80% 直径的安全圆内包含完整插画，符合 PWA maskable 规范。

## 生成尺寸

### Android（`android/app/src/main/res/`）

| 目录 | `ic_launcher.png`（传统图标） | `ic_launcher_foreground.png`（自适应前景） |
| --- | --- | --- |
| `mipmap-mdpi` | 48×48 | 108×108 |
| `mipmap-hdpi` | 72×72 | 162×162 |
| `mipmap-xhdpi` | 96×96 | 216×216 |
| `mipmap-xxhdpi` | 144×144 | 324×324 |
| `mipmap-xxxhdpi` | 192×192 | 432×432 |

另新增：

- `mipmap-anydpi-v26/ic_launcher.xml`：Android 8+ 自适应图标描述（背景 `@color/ic_launcher_background` + 前景 `@mipmap/ic_launcher_foreground`）。
- `values/ic_launcher_background.xml`：背景色 `#747EB4`。
- 各密度目录下的 `ic_launcher.png` 全部保留，作为 API 26 以下的传统图标回退。
- `AndroidManifest.xml` 未改动，仍是 `android:icon="@mipmap/ic_launcher"`：
  API 26+ 自动解析为 `mipmap-anydpi-v26/ic_launcher.xml`，旧系统解析为对应密度的 PNG。

### Web（`web/`）

| 文件 | 尺寸 | 用途 |
| --- | --- | --- |
| `web/favicon.png` | 32×32 | 浏览器标签页图标（原为 16×16，提升到 32×32 更易辨认） |
| `web/icons/Icon-192.png` | 192×192 | PWA 普通图标 / `apple-touch-icon` |
| `web/icons/Icon-512.png` | 512×512 | PWA 普通图标 |
| `web/icons/Icon-maskable-192.png` | 192×192 | PWA maskable 图标（插画 154px，居中） |
| `web/icons/Icon-maskable-512.png` | 512×512 | PWA maskable 图标（插画 410px，居中） |

`web/manifest.json` 与 `web/index.html` 的图标路径未变，无需修改。

## 预览

生成脚本会输出模拟效果图（不随 App 打包，仅供检查）：

- `tool/icon/preview/legacy_sizes.png`：传统图标 192 / 96 / 48 实际像素并排。
- `tool/icon/preview/adaptive_mockup.png`：自适应图标在圆形、超椭圆（squircle）、圆角方形遮罩下的效果。
- `tool/icon/preview/maskable_mockup.png`：Web maskable 图标在 80% 安全圆内的效果。

已用视觉检查确认：192px 脸部清晰、角色居中；48px 仍能辨认出蓝发角色与琴键；
自适应图标三种遮罩下均未裁到脸，头顶女仆发饰与底部琴键保留完整。

## 如何重新生成 / 替换图标

1. 用新图覆盖 `tool/icon/app_icon_source.jpg`（建议 1280×1280 或更大的正方形 PNG/JPEG；
   非正方形时脚本会先居中裁成正方形）。
2. 运行生成脚本（需要已安装 Pillow 的 Python）：

   ```powershell
   & 'C:\Users\31499\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe' tool/icon/generate_icons.py
   ```

   或任意带 Pillow 的 Python：`python tool/icon/generate_icons.py`。
3. 脚本会重写本文档“生成尺寸”中列出的全部 Android / Web 图标、自适应 XML 与预览图；
   背景色来自脚本常量 `BG_HEX`，换图后可按新图主色修改。
4. 真机/模拟器上若仍显示旧图标，先卸载 App 再安装，或清除桌面启动器缓存；
   浏览器强制刷新（Ctrl+F5）后再看 favicon。

图标替换不涉及 `lib/`、`pubspec.yaml`、`AndroidManifest.xml`、`build.gradle` 等文件。

## 验证记录（2026-12-29）

- 原图副本与附件 SHA-256 一致。
- Pillow 校验：5 个 `ic_launcher.png` 均为 48/72/96/144/192 的 RGB PNG；
  5 个 `ic_launcher_foreground.png` 均为 108/162/216/324/432 的 RGBA PNG，透明边距居中（如 432 画布中图像区域为 64..368，即 304px）。
- 两个 XML 通过 `xml.etree.ElementTree` 解析，格式正确。
- `web/` 下 5 个 PNG 尺寸符合上表，颜色模式为 RGB（无透明边，避免 iOS/Android 加黑底）。
- 未改动 `lib/`、`pubspec.yaml`、`AndroidManifest.xml`、`build.gradle`，未运行 Flutter 构建。
