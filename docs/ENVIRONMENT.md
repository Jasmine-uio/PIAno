# 开发环境说明

本文件记录 2026-12-29 为 `piano_app` 配置的本机环境，换机器时可照此重装。

## 已安装

| 组件 | 版本 | 路径 | 来源 |
| --- | --- | --- | --- |
| Flutter | 3.50.4 stable | `D:\dev\flutter` | storage.flutter-io.cn |
| Temurin JDK | 17.0.21.1+2 | `D:\dev\jdk-17.0.21.1+2` | 清华 Adoptium 镜像 |
| MinGit | 2.56.1.windows.2 | `D:\dev\git` | npmmirror |
| Android cmdline-tools | latest（17093898） | `<SDK>\cmdline-tools\latest` | dl.google.com |
| Android SDK | platform 35/36/37.0、build-tools 36/37、NDK 28.2.13676358、CMake 3.22.1、platform-tools 37.0.3 | `C:\Users\31499\AppData\Local\Android\Sdk` | 原有 + 自动补装 |
| 真机 | vivo iPA2693，Android 17（API 37） | USB 序列号 `403GBB010761000` | 已授权 |

> 这台机器原本没有 Flutter / JDK / Git / command-line tools；Android SDK 是已有的。NDK、CMake、Platform 36 由首次构建自动补装。

## 环境变量（用户级）

- `JAVA_HOME=D:\dev\jdk-17.0.21.1+2`
- `ANDROID_HOME=C:\Users\31499\AppData\Local\Android\Sdk`
- `ANDROID_SDK_ROOT` 同上
- `FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`
- `PATH` 前置：`D:\dev\flutter\bin`、`D:\dev\jdk-17.0.21.1+2\bin`、`D:\dev\git\cmd`、`<SDK>\cmdline-tools\latest\bin`、`<SDK>\platform-tools`

修改后需新开终端。`flutter doctor -v` 当前输出 “No issues found!”。

## 构建注意点

- 新项目模板使用 `material_ui` 包（`package:material_ui/material_ui.dart`）；`package:flutter/material.dart` 在 Flutter 3.50 已标记 deprecated。
- Android 构建曾遇到 Kotlin “Could not close incremental caches” 错误，在 `android/gradle.properties` 加入 `kotlin.incremental=false` 后稳定通过。
- 首次构建时 Flutter 自动安装 NDK 失败；改用新 Android CLI 手动安装：`android sdk install "ndk/28.2.13676358"`（注意是斜杠，旧 `sdkmanager "ndk;..."` 会报 package not found）。
- Flutter 会提示 “Building with plugins requires symlink support / 请开启开发者模式”。当前 Android 构建不受影响；如果要构建 Windows 桌面版或遇到热重载问题，在“设置 → 系统 → 开发者选项”里打开“开发人员模式”（需要管理员权限）。
- 未安装 Android Studio / VS Code；命令行 + Flutter SDK + Android SDK 足够构建、安装和真机运行。

## 快速命令

```powershell
$env:JAVA_HOME="D:\dev\jdk-17.0.21.1+2"
$sdk=Join-Path $env:LOCALAPPDATA "Android\Sdk"
$env:ANDROID_HOME=$sdk; $env:ANDROID_SDK_ROOT=$sdk
$env:Path="D:\dev\flutter\bin;D:\dev\jdk-17.0.21.1+2\bin;D:\dev\git\cmd;$sdk\cmdline-tools\latest\bin;$sdk\platform-tools;$env:Path"
cd D:\workplace\piano_app
flutter doctor -v
flutter test
flutter build apk --debug
```

## 镜像 / 网络

- Flutter 包与引擎：`https://storage.flutter-io.cn`（15 MB/s 左右）。
- Dart 包：`PUB_HOSTED_URL=https://pub.flutter-io.cn`（本次 `flutter pub add` 用镜像才稳定完成）。
- Gradle / Maven 仍走官方源；首次下载较慢（约 5–10 分钟），之后有缓存。
