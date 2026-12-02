<p align="center">
  English | <a href="README_ZH.md">简体中文</a>
</p>

<p align="center">
  <img src="Assets/icon.png" width="112" alt="Aerial Switcher app icon">
</p>

<h1 align="center">Aerial Switcher</h1>

<p align="center">
  Schedule macOS aerial wallpapers by sunrise and sunset or by the clock.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-000000?logo=macos" alt="macOS 26 or later">
  <img src="https://img.shields.io/badge/Swift-6.2-FA7343?logo=swift&amp;logoColor=white" alt="Swift 6.2">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
</p>

Follow a place such as Lake Tahoe from morning to night, or choose a different aerial for each part of the day. Aerial Switcher downloads missing videos from Apple and picks up the schedule again when your Mac wakes.

## Quick start

On macOS 26 or later, choose the `arm64` DMG for Apple silicon or the `universal` DMG for Apple silicon and Intel. Open the disk image and drag **Aerial Switcher** to **Applications**. [GitHub Releases](https://github.com/skyrocketingHong/aerial-switcher/releases)

Building from source requires Xcode or the Command Line Tools with Swift 6.2 or later and the macOS 26 SDK or later.

```bash
git clone https://github.com/skyrocketingHong/aerial-switcher.git
cd aerial-switcher
./scripts/bundle.sh
```

1. Open Aerial Switcher from Applications. For a source build, first move `dist/Aerial Switcher.app` there. The script also creates a ZIP of the universal app. Both the local app and the DMG builds use ad hoc signing. If Gatekeeper blocks an app you trust, use **System Settings › Privacy & Security › Open Anyway**.
2. In **Settings › Aerials**, choose a wallpaper set. The app downloads the missing videos for that set. Available locations and shots depend on your Mac’s aerial catalog.
3. Open the menu bar item to see the active phase and the next switch. Reopen the app from Applications to reach Settings if the menu bar item is hidden.

## Choosing aerials

Built-in sets group shots of the same place. For other locations or single aerials, choose **Custom Set** in **Settings › Aerials**. For example, assign a city view to Day and an ocean view to Night, leave the other phases unassigned, then choose **Use Set**. The editor lists downloaded videos separately from videos available to download. Reopen it with **Edit Set…**.

## Wallpaper schedule

| Mode | Setup |
| --- | --- |
| Fixed Times | Set a daily timetable for the selected wallpaper set. This is the default for existing configurations. |
| System Location | Allow macOS Location Services to find your Mac. The app uses those coordinates to calculate sunrise and sunset. |
| Manual Coordinates | Enter latitude and longitude in decimal degrees, then choose **Save Coordinates**. For example, Shanghai is approximately `31.23`, `121.47`. Use negative values for south and west. |

All three modes share a timeline from midnight to midnight. In **Fixed Times**, drag a phase boundary or focus its handle and use the arrow keys. Each set keeps its own edits. In the two location modes, the timeline is read-only. When you switch modes, the boundaries move smoothly to their new times.

With a set containing just Day and Night, sunrise starts Day and sunset starts Night. Sets with additional shots also use the hours around solar noon and after sunset. During polar day or polar night, the app keeps a corresponding available shot.

The two location modes calculate solar events on the Mac. The times are displayed in the Mac’s time zone, even if the coordinates are for another region. If a location fix is temporarily unavailable, the app can use its last known location. With no usable coordinates for the selected mode, it follows the saved fixed schedule.

In **Settings › Aerials**, the **Location** section shows today’s sunrise and sunset with the time zone underneath. The app requests your location once when you select **System Location** or start the app in that mode. You can copy the coordinates here or choose **Refresh Location** to request a new fix. Background updates are off by default. Turn on **Update in Background Every 30 Minutes** to refresh periodically while the app is running in System Location mode. Turning it off stops the periodic requests.

In **Fixed Times**, the first available shot starts at 06:00 by default. Later shots start at 08:00 for Morning, 12:00 for Day, 17:00 for Sunset, 18:00 for Evening and 21:00 for Night, depending on which shots the set includes. The last shot stays on until the first phase of the next day.

<details>
<summary>View the original fixed-time editor</summary>

<p align="center">
  <a href="Assets/settings.png"><img src="Assets/settings.png" width="430" alt="Original fixed-time editor with a 24-hour timeline"></a>
</p>

</details>

Use **Retry Download** in Settings or the menu bar if a video is missing. The app also retries after a network reconnection or wake.

**Pause** keeps the current shot on screen. Turn off **Switch Wallpaper** to restore the wallpaper saved before the app took over. If you have since picked a different wallpaper, the app keeps your choice. Restoring the desktop also preserves separate screen saver changes. In **Settings › General** you can enable **Launch at Login** and select English, Simplified Chinese, or the system language. Open **About Aerial Switcher** from General or the application menu for the version, source code and license.

## How it works

Aerial Switcher reads the current user’s downloaded aerial catalog when available. When the catalog is missing, it reads the copy bundled in macOS’s `WallpaperAerialsExtension.appex`. Locations with day-cycle footage appear as ready-made sets. It writes the selected asset to the wallpaper configuration for displays and Spaces, then restarts `WallpaperAgent` to apply the change. This uses an undocumented macOS store whose format can change with system updates.

| Location | Contents |
| --- | --- |
| `~/Library/Application Support/AerialSwitcher/` | Saved settings in `config.json` and the original wallpaper backup in `Index.original.plist`. |
| `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist` | The active macOS wallpaper configuration. |
| `~/Library/Application Support/com.apple.wallpaper/aerials/videos/` | Downloaded aerial videos used by macOS. |

## Project structure and tests

The Swift package has no external dependencies. In the app target, `App` coordinates `MenuBar`, `Settings`, `System` and `Localization`. In the core target, `Catalog` models Apple’s aerials and user assignments, and `Scheduling` resolves daylight phases for the chosen date and coordinates.

| Path | Responsibility |
| --- | --- |
| `Sources/AerialSwitcher/` | SwiftUI menu and settings, native AppKit toolbar and About panel, system location and lifecycle events. |
| `Sources/AerialCore/` | Catalog discovery, schedule calculation, video downloads, wallpaper changes and restoration. |
| `Tests/AerialCoreTests/` | Schedule, catalog, wallpaper store and app state tests using fixtures and temporary directories. |
| `scripts/bundle.sh` | Builds and signs the app. Pass `arm64` or `universal` to create the corresponding DMG in `dist/`. |

Run `swift test` from the repository root. If the standalone Command Line Tools cannot locate the Swift Testing plugin, use their selected developer directory:

```bash
swift test -Xswiftc -plugin-path -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
```

GitHub Actions runs the tests and uploads both DMGs as the `macos-dmgs` artifact on branch pushes and pull requests. To publish, set the three-part version in `VERSION` and push to the default branch with `chore(release): <version>` as the head commit’s subject. The subject may omit a trailing `.0` patch number. After a successful build, CI tags that commit as `v<full-version>` and attaches both DMGs to the GitHub Release.

## Credits and license

This fork is based on [Aerial Switcher by YnNJU](https://github.com/YnNJU/aerial-switcher). Screen saver preservation, catalog fallback and download retry handling incorporate [upstream PR #2 by ysyecust](https://github.com/YnNJU/aerial-switcher/pull/2). The source is available under the [MIT license](LICENSE). The aerial footage comes from Apple’s wallpaper catalog.

---

This project was developed with assistance from generative AI.

<a href="https://github.com/fenxer/llm-things/blob/main/stickers/vibe-pr.svg">
  <img src="https://raw.githubusercontent.com/fenxer/llm-things/main/stickers/vibe-pr.svg" alt="Vibe PR" width="220">
</a>
