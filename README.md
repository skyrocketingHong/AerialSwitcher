<p align="center">English · <a href="README_ZH.md">简体中文</a></p>

<p align="center">
  <img src="Assets/icon.png" width="112" alt="Aerial Switcher app icon">
</p>

<h1 align="center">Aerial Switcher</h1>

<p align="center">
  Schedule macOS aerial wallpapers by sunrise and sunset or by fixed times.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-000000?logo=macos" alt="macOS 26 or later">
  <img src="https://img.shields.io/badge/Swift-6.2-FA7343?logo=swift&amp;logoColor=white" alt="Swift 6.2">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
</p>

Aerial Switcher changes macOS aerial wallpapers automatically throughout the day. Follow one place such as Lake Tahoe from morning to night, or mix different aerial shots for each phase. The app downloads missing videos from Apple and catches up when your Mac wakes.

## Features

- **Built-in and custom wallpaper sets**: Pick ready-made day-cycle sets detected from your Mac's aerial catalog, or assemble a custom set from any downloaded or downloadable aerial videos.
- **Three schedule modes on one 24-hour timeline**: Switch by **Fixed Times** (editable per set via drag or arrow keys), **System Location** (on-demand macOS Location Services), or **Manual Coordinates** (solar times calculated locally).
- **Automatic downloads and recovery**: Downloads missing videos automatically, retries on wake or network reconnection, and falls back cleanly when coordinates are unavailable.
- **Non-destructive takeover and localization**: Pause switching at any time, or disable switching to restore your previous desktop wallpaper while preserving manual wallpaper and separate screen saver changes. Supports Launch at Login and English / Simplified Chinese UI.

## Prerequisites

- **Running the app**: macOS 26 or later. Download the `arm64` DMG for Apple silicon or the `universal` DMG for Apple silicon and Intel Macs.
- **Building from source**: Xcode or Command Line Tools with Swift 6.2+ and the macOS 26+ SDK.

## Quick Start

1. Download the latest DMG from [GitHub Releases](https://github.com/skyrocketingHong/AerialSwitcher/releases), open it, and drag **Aerial Switcher** to **Applications**.
2. Open **Aerial Switcher** from **Applications**. Both DMG and local builds use ad hoc signing—if Gatekeeper blocks launch, go to **System Settings › Privacy & Security › Open Anyway**.
3. Open **Settings › Aerials** and pick a wallpaper set. Missing videos download automatically.
4. Click the menu bar item to check the active phase and next switch time. If the menu bar item is hidden, reopen the app from **Applications** to open Settings.

For detailed instructions on custom sets, solar scheduling, location refresh, wallpaper restoration, macOS storage internals, and CI releases, see the [User Guide and Internals](docs/GUIDE.md).

## Build and Test

The Swift package has no external dependencies. Clone and build locally:

```bash
git clone https://github.com/skyrocketingHong/AerialSwitcher.git
cd AerialSwitcher
./scripts/bundle.sh
```

Running `./scripts/bundle.sh` with no arguments builds the universal `dist/Aerial Switcher.app` and a matching ZIP archive. Pass `arm64` or `universal` to create the corresponding DMG in `dist/`. Move `dist/Aerial Switcher.app` into **Applications** before running.

Run unit tests from the repository root:

```bash
swift test
```

If standalone Command Line Tools cannot locate the Swift Testing plugin, pass the plugin path explicitly:

```bash
swift test -Xswiftc -plugin-path -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
```

## Project Structure

| Path | Description |
| --- | --- |
| `Sources/AerialSwitcher/` | SwiftUI menu bar and settings, native AppKit toolbar and About panel, location and system lifecycle events |
| `Sources/AerialCore/` | Aerial catalog discovery, solar/fixed schedule calculation, video downloads, and wallpaper switching/restoration |
| `Tests/AerialCoreTests/` | Unit tests for scheduling, catalog, wallpaper store, and app state using temporary directories and fixtures |
| `Assets/` | App icon, localized strings (`zh-Hans.lproj`), and reference screenshot |
| `scripts/bundle.sh` | Builds, verifies slices/SDKs, ad hoc signs, and packages the app, ZIP, or DMGs into `dist/` |
| `.github/workflows/ci.yml` | Runs tests, uploads `arm64` and `universal` DMGs, and publishes GitHub Releases |

## Sources and License

This fork is based on [Aerial Switcher by YnNJU](https://github.com/YnNJU/aerial-switcher). Screen saver preservation, bundled catalog fallback, and download retry handling incorporate [upstream PR #2 by ysyecust](https://github.com/YnNJU/aerial-switcher/pull/2). Aerial footage comes from Apple's wallpaper catalog.

Licensed under the [MIT License](LICENSE).

## AI-Assisted Development

This project was developed with assistance from generative AI.

[![Vibe PR](https://raw.githubusercontent.com/fenxer/llm-things/main/stickers/vibe-pr.svg)](https://github.com/fenxer/llm-things/blob/main/stickers/vibe-pr.svg)
