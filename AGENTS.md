# Aerial Switcher 项目约定

- 保留两个 Swift Package 目标。航拍清单、日程计算和壁纸存储放在 AerialCore，菜单、设置、定位授权和系统事件由 AerialSwitcher 管理。界面展示和实际切换复用同一份日程结果。
- 修改壁纸写入、接管或恢复流程时，通过注入 Paths 和临时 plist 测试多显示器、空间及独立屏保。自动化测试不得修改当前用户的壁纸或重启系统 WallpaperAgent。
- 英文 README.md 与简体中文 README_ZH.md 同步维护；设置项、菜单和权限说明同步提供英文和简体中文。
