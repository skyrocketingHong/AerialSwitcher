<p align="center">
  <a href="README.md">English</a> | 简体中文
</p>

<p align="center">
  <img src="Assets/icon.png" width="112" alt="Aerial Switcher 应用图标">
</p>

<h1 align="center">Aerial Switcher</h1>

<p align="center">
  按日出日落或固定时间切换 macOS 航拍壁纸。
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-000000?logo=macos" alt="macOS 26 或更高版本">
  <img src="https://img.shields.io/badge/Swift-6.2-FA7343?logo=swift&amp;logoColor=white" alt="Swift 6.2">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT 许可证"></a>
</p>

可以选择太浩湖等地点，随时间观看同一地点从早到晚的不同镜头，也可以为每个时段单独挑选航拍。Aerial Switcher 会从 Apple 下载缺少的视频，并在 Mac 唤醒后重新匹配当前时段。

## 快速开始

在 macOS 26 或更高版本上，Apple 芯片 Mac 可选用 `arm64` 版 DMG，`universal` 版同时支持 Apple 芯片和 Intel Mac。打开磁盘映像，将 **Aerial Switcher** 拖到“应用程序”。[GitHub Releases 下载页](https://github.com/skyrocketingHong/aerial-switcher/releases)

如需从源码构建，请安装 Xcode 或命令行工具，并使用 Swift 6.2 或更高版本及 macOS 26 或更高版本的 SDK。

```bash
git clone https://github.com/skyrocketingHong/aerial-switcher.git
cd aerial-switcher
./scripts/bundle.sh
```

1. 从“应用程序”打开 Aerial Switcher。如果从源码构建，请先将 `dist/Aerial Switcher.app` 移到该目录。脚本也会生成通用应用的 ZIP 压缩包。本地应用和 DMG 中的应用均采用临时签名。如果 macOS 阻止打开你信任的应用，可在“系统设置 › 隐私与安全性”中选择“仍要打开”。
2. 在“设置 › 航拍”中选择壁纸组，应用会下载该组缺少的视频。可选地点和镜头取决于本机的航拍清单。
3. 点开菜单栏图标可查看当前时段和下次切换时间。图标被隐藏时，可从“应用程序”重新打开 Aerial Switcher 进入设置。

## 选择航拍视频

内置壁纸组收录同一地点不同时段的镜头。要使用其他地点或单个视频，可在“设置 › 航拍”中选择“自定义组合”。例如，给白天选一段城市航拍，给夜晚选一段海景，其余时段留空，再点“使用组合”。编辑器分开列出已下载和可下载的视频。之后可以点“编辑组合…”调整。

## 壁纸时间表

| 模式 | 设置方式 |
| --- | --- |
| 固定时间 | 为选中的壁纸组设置每日时间表。已有配置默认沿用此模式。 |
| 系统定位 | 允许 macOS 定位服务获取 Mac 的位置，应用根据该坐标计算日出和日落。 |
| 手动经纬度 | 以十进制度数输入纬度和经度，再点“保存经纬度”。例如，上海的坐标约为纬度 `31.23`、经度 `121.47`。南纬和西经使用负数。 |

三种模式共用一条从零点到次日零点的时间轴。“固定时间”支持拖动时段边界，也可选中把手后用方向键微调，每组壁纸分别保存。“系统定位”和“手动经纬度”的时间轴只读。切换模式时，时段边界会平滑移至新的开始时间。

例如，一组壁纸只包含白天和夜晚两个镜头时，日出切换到白天，日落切换到夜晚。镜头较多的组合还会根据太阳正午及日落后的时间安排其他时段。遇到极昼或极夜，应用会保持该组中对应的可用镜头。

两种定位模式均在本机计算日出日落，显示时间使用 Mac 的系统时区，输入其他地区的坐标时也沿用此时区。暂时无法定位时，应用可以使用上一次定位的坐标。当前模式没有可用坐标时，应用沿用已保存的固定时间表。

在“设置 › 航拍”的“位置”分组中可查看今天的日出、日落时间，时区显示在下方。切换到“系统定位”或以该模式启动应用时，应用会获取一次位置。你可以在这里复制经纬度，也可以点“刷新位置”再次定位。后台更新默认关闭。打开“每 30 分钟在后台更新位置”后，应用在系统定位模式下运行期间会定时获取位置。关闭开关即停止定时定位。

“固定时间”默认从 06:00 播放首个可用镜头。其余时段按该组收录的镜头启用，清晨为 08:00，白天为 12:00，日落为 17:00，傍晚为 18:00，夜晚为 21:00。最后一个镜头会持续到次日首个时段开始。

<details>
<summary>查看原版固定时间编辑器</summary>

<p align="center">
  <a href="Assets/settings.png"><img src="Assets/settings.png" width="430" alt="原版固定时间编辑器与 24 小时时间轴"></a>
</p>

</details>

缺少视频时，可在设置或菜单栏中选择“重新下载”。网络恢复或 Mac 唤醒后，应用也会重试。

“暂停”会保留屏幕上的当前镜头。关闭“切换壁纸”可恢复应用接管前保存的壁纸。如果你在此期间手动换过壁纸，应用会保留你的选择，恢复桌面时也会保留你单独修改的屏幕保护程序。在“设置 › 通用”中，可启用“登录时打开”，并选择英文、简体中文或跟随系统语言。从通用设置或应用菜单打开“关于 Aerial Switcher”，可查看版本、源码和许可证。

## 工作原理

Aerial Switcher 优先读取当前用户已下载的航拍清单。用户目录缺少清单时，会读取 macOS 在 `WallpaperAerialsExtension.appex` 中附带的清单。含多个时段镜头的地点会显示为现成的壁纸组。切换时，应用将选中素材写入显示器和桌面空间的壁纸配置，随后重启 `WallpaperAgent` 使改动生效。macOS 的壁纸存储格式尚未公开，系统更新可能改变其结构。

| 位置 | 用途 |
| --- | --- |
| `~/Library/Application Support/AerialSwitcher/` | 保存设置文件 `config.json` 和原壁纸备份 `Index.original.plist`。 |
| `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist` | macOS 当前的壁纸配置。 |
| `~/Library/Application Support/com.apple.wallpaper/aerials/videos/` | macOS 使用的已下载航拍视频。 |

## 项目结构与测试

该 Swift 包没有第三方依赖。应用层由 `App` 协调菜单栏（`MenuBar`）、设置（`Settings`）、系统服务（`System`）和本地化（`Localization`）。核心层的 `Catalog` 负责航拍清单和时段素材分配，`Scheduling` 根据日期和坐标计算日照时段。

| 路径 | 职责 |
| --- | --- |
| `Sources/AerialSwitcher/` | SwiftUI 菜单和设置、AppKit 原生工具栏与关于面板、系统定位和应用生命周期事件。 |
| `Sources/AerialCore/` | 航拍清单解析、日程计算、视频下载、壁纸切换和恢复。 |
| `Tests/AerialCoreTests/` | 使用测试样本和临时目录验证日程、清单、壁纸存储和应用状态。 |
| `scripts/bundle.sh` | 构建应用并签名。传入 `arm64` 或 `universal`，即可在 `dist/` 生成对应的 DMG。 |

在仓库根目录运行 `swift test`。如果单独安装的命令行工具无法找到 Swift Testing 插件，可通过已选中的开发工具目录指定插件路径。

```bash
swift test -Xswiftc -plugin-path -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
```

分支推送和拉取请求都会触发 GitHub Actions。测试通过后，两份 DMG 可在该次运行的 `macos-dmgs` 构建产物中下载。发布时，将三段式版本写入 `VERSION`，并以 `chore(release): <版本>` 作为推送到默认分支的最后一个提交标题。补丁号为零时，标题可省略末尾的 `.0`。构建成功后，CI 会给该提交打上 `v<完整版本>` 标签，并将两份 DMG 附到 GitHub Release。

## 来源与许可证

本分支基于 YnNJU 的 [Aerial Switcher](https://github.com/YnNJU/aerial-switcher)。保留屏幕保护程序更改、读取系统清单和下载重试等功能整合自 [ysyecust 提交的上游 PR #2](https://github.com/YnNJU/aerial-switcher/pull/2)。源码采用 [MIT 许可证](LICENSE)。航拍视频来自 Apple 壁纸图库。

---

本项目在开发过程中使用生成式 AI 协助编码。

<a href="https://github.com/fenxer/llm-things/blob/main/stickers/vibe-pr.svg">
  <img src="https://raw.githubusercontent.com/fenxer/llm-things/main/stickers/vibe-pr.svg" alt="Vibe PR" width="220">
</a>
