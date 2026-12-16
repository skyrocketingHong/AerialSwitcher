<p align="center"><a href="README.md">English</a> · 简体中文</p>

<p align="center">
  <img src="Assets/icon.png" width="112" alt="Aerial Switcher 应用图标">
</p>

<h1 align="center">Aerial Switcher</h1>

<p align="center">
  按日出日落或固定时间自动切换 macOS 航拍壁纸。
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-000000?logo=macos" alt="macOS 26 或更高版本">
  <img src="https://img.shields.io/badge/Swift-6.2-FA7343?logo=swift&amp;logoColor=white" alt="Swift 6.2">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT 许可证"></a>
</p>

Aerial Switcher 会按时间段自动切换 macOS 航拍壁纸。你可以跟着太浩湖等同一地点从早看到晚，也可以给每个时段单独挑选不同航拍。缺少的视频会自动从 Apple 下载，Mac 唤醒后也会重新对齐当前时段。

## 特性

- **内置与自定义壁纸组**：自动识别本机航拍清单中的多时段地点作为内置壁纸组，也支持从已下载或可下载的视频里自由拼出自定义组合。
- **三种切换模式共用 24 小时时间轴**：支持**固定时间**（按壁纸组单独保存，可拖动或用方向键微调）、**系统定位**（按需调用 macOS 定位服务）和**手动经纬度**（在本机计算日出日落）。
- **自动下载与异常回退**：自动下载缺失视频并在唤醒或网络恢复后重试；暂时没有可用坐标时自动回退到上次坐标或固定时间表。
- **无损恢复与双语界面**：支持随时暂停，关闭切换后会恢复接管前的原壁纸，且保留期间手动更换的壁纸和单独修改的屏幕保护程序；支持登录时打开与英/简中界面切换。

## 环境要求

- **运行环境**：macOS 26 或更高版本。Apple 芯片 Mac 下载 `arm64` 版 DMG，同时覆盖 Apple 芯片与 Intel Mac 可下载 `universal` 版 DMG。
- **源码构建**：Xcode 或命令行工具，包含 Swift 6.2+ 与 macOS 26+ SDK。

## 快速开始

1. 前往 [GitHub Releases](https://github.com/skyrocketingHong/AerialSwitcher/releases) 下载最新 DMG，打开后将 **Aerial Switcher** 拖到“应用程序”。
2. 从“应用程序”打开 **Aerial Switcher**。DMG 和本地构建都使用临时签名，若 Gatekeeper 拦截启动，前往“系统设置 › 隐私与安全性”点击“仍要打开”。
3. 在“设置 › 航拍”中选择一组壁纸，缺失的视频会自动开始下载。
4. 点开菜单栏图标查看当前时段和下次切换时间。如果隐藏了菜单栏图标，从“应用程序”再次打开 Aerial Switcher 即可回到设置。

关于自定义组合、日出日落调度、位置刷新、恢复机制、macOS 壁纸存储原理及 CI 发布流程，请参阅[使用说明与实现原理](docs/GUIDE_ZH.md)。

## 构建与测试

本 Swift 包没有第三方依赖。从源码克隆并打包：

```bash
git clone https://github.com/skyrocketingHong/AerialSwitcher.git
cd AerialSwitcher
./scripts/bundle.sh
```

不带参数运行 `./scripts/bundle.sh` 会生成通用版 `dist/Aerial Switcher.app` 及对应 ZIP 压缩包；传入 `arm64` 或 `universal` 则会在 `dist/` 生成对应的 DMG。运行前请将 `dist/Aerial Switcher.app` 移到“应用程序”。

在仓库根目录运行单元测试：

```bash
swift test
```

若单独安装的命令行工具找不到 Swift Testing 插件，可显式指定插件路径：

```bash
swift test -Xswiftc -plugin-path -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
```

## 仓库结构

| 路径 | 说明 |
| --- | --- |
| `Sources/AerialSwitcher/` | SwiftUI 菜单栏与设置、AppKit 原生工具栏与关于面板、系统定位及生命周期事件 |
| `Sources/AerialCore/` | 航拍清单解析、日照/固定时间计算、视频下载、壁纸切换与恢复 |
| `Tests/AerialCoreTests/` | 使用临时目录与测试样本验证调度、清单、壁纸存储和应用状态 |
| `Assets/` | 应用图标、简体中文本地化资源（`zh-Hans.lproj`）与参考截图 |
| `scripts/bundle.sh` | 编译、校验架构与 SDK、临时签名，并将应用、ZIP 或 DMG 打包至 `dist/` |
| `.github/workflows/ci.yml` | 运行测试、上传 `arm64` 与 `universal` DMG，并自动发布 GitHub Release |

## 来源与许可

本分支基于 YnNJU 的 [Aerial Switcher](https://github.com/YnNJU/aerial-switcher)。保留屏幕保护程序修改、系统内置清单回退和下载重试逻辑整合自 [ysyecust 的上游 PR #2](https://github.com/YnNJU/aerial-switcher/pull/2)。航拍视频素材来自 Apple 壁纸图库。

本项目遵循 [MIT 许可证](LICENSE)。

## AI 辅助开发

本项目在开发过程中使用生成式 AI 协助编码。

[![Vibe PR](https://raw.githubusercontent.com/fenxer/llm-things/main/stickers/vibe-pr.svg)](https://github.com/fenxer/llm-things/blob/main/stickers/vibe-pr.svg)
