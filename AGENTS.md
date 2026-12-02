# Aerial Switcher 项目约定

- 保留两个 Swift Package 目标。航拍清单、日程计算和壁纸存储放在 AerialCore，菜单、设置、定位授权和系统事件由 AerialSwitcher 管理。界面展示和实际切换复用同一份日程结果。
- 固定时间、系统定位和手动经纬度共用同一个时间轴视图。只在固定时间模式挂载拖动、键盘和辅助功能的编辑操作。
- 修改壁纸写入、接管或恢复流程时，通过注入 Paths 和临时 plist 测试多显示器、空间及独立屏保。自动化测试不得修改当前用户的壁纸或重启系统 WallpaperAgent。
- 英文 README.md 与简体中文 README_ZH.md 同步维护；设置项、菜单和权限说明同步提供英文和简体中文。
- 系统应用菜单和通用设置共用 AppKit 标准“关于”面板入口。
- 打包时分别核对通用二进制各架构的最低系统版本和链接 SDK。最低版本取自 Package.swift，链接 SDK 取自实际构建环境。
- CI 生成 Apple 芯片版和通用版两份 DMG。仅当默认分支推送的最后一个提交标题为 `chore(release): <版本>` 且与根目录 `VERSION` 一致时发布 GitHub Release。补丁号为零时，提交标题可省略末尾的 `.0`。
