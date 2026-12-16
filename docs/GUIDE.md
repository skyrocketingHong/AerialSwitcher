<p align="center">English · <a href="GUIDE_ZH.md">简体中文</a></p>

# User Guide and Internals

Back to [README](../README.md).

## Choosing Aerials

Built-in sets group shots of the same location across different parts of the day. Available locations and shots depend on your Mac's aerial catalog.

To mix locations or pick individual aerials, select **Custom Set** in **Settings › Aerials** (for example, assign a city view to Day and an ocean view to Night, leave other phases unassigned, then click **Use Set**). The editor separates already-downloaded videos from videos available to download. Click **Edit Set…** at any time to adjust your assignments.

## Wallpaper Schedule

| Mode | How it works |
| --- | --- |
| **Fixed Times** | Daily timetable saved per wallpaper set. Existing configurations default to this mode. |
| **System Location** | Uses macOS Location Services to fetch your Mac's coordinates and calculate sunrise and sunset. |
| **Manual Coordinates** | Enter latitude and longitude in decimal degrees and click **Save Coordinates** (for example, Shanghai is roughly `31.23`, `121.47`; use negative values for south and west). |

All three modes share a 24-hour timeline from midnight to midnight. When you switch modes, phase boundaries transition smoothly to the new times.

### Fixed Times

- Drag a phase boundary on the timeline, or focus a handle and adjust it with the arrow keys. Each wallpaper set keeps its own timetable.
- Default start times: the first available shot starts at `06:00`; subsequent phases use `08:00` (Morning), `12:00` (Day), `17:00` (Sunset), `18:00` (Evening), and `21:00` (Night) depending on which shots the set contains. The last shot stays active until the first phase of the next day.

<details>
<summary>Original fixed-time editor</summary>

<p align="center">
  <a href="../Assets/settings.png"><img src="../Assets/settings.png" width="430" alt="Original fixed-time editor with a 24-hour timeline"></a>
</p>

</details>

### Location Modes and Solar Calculation

- In **System Location** and **Manual Coordinates**, the timeline is read-only.
- For a two-shot set (Day and Night), sunrise starts Day and sunset starts Night. Larger sets also schedule intermediate phases around solar noon and after sunset. During polar day or polar night, the app stays on a corresponding available shot.
- Solar events are calculated locally on your Mac and displayed in your Mac's system time zone, even when manual coordinates point to another region.
- If a fresh location fix is temporarily unavailable, the app falls back to the last known coordinates. If no usable coordinates exist for the selected mode, it falls back to the saved fixed schedule.
- In **Settings › Aerials › Location**, you can see today's sunrise and sunset (with time zone underneath), copy coordinates, or click **Refresh Location**. The app requests location once when you pick **System Location** or launch in that mode. Background refreshes are off by default; turn on **Update in Background Every 30 Minutes** to refresh periodically while running in System Location mode.

## Downloads, Pause, Restore, and General Settings

- **Downloads**: Click **Retry Download** in Settings or the menu bar if a video is missing. The app also retries automatically after network reconnection or wake.
- **Pause and Restore**: **Pause** holds the current wallpaper on screen. Turning off **Switch Wallpaper** restores the wallpaper saved before the app took over. If you manually changed your wallpaper in the meantime, Aerial Switcher keeps your choice; restoring the desktop also preserves separate screen saver settings.
- **General**: In **Settings › General**, enable **Launch at Login**, choose English, Simplified Chinese, or System Language, and open **About Aerial Switcher** (also in the app menu) to view version, source, and license information.

## How Wallpaper Switching Works

Aerial Switcher reads the current user's downloaded aerial catalog when present, falling back to the catalog bundled inside macOS's `WallpaperAerialsExtension.appex`. Locations with multi-phase footage appear as built-in sets. On each switch, the app updates the wallpaper configuration for displays and Spaces and restarts `WallpaperAgent` to apply it. Because macOS's wallpaper store format is undocumented, future OS updates may alter its structure.

| Path | Purpose |
| --- | --- |
| `~/Library/Application Support/AerialSwitcher/` | App settings (`config.json`) and pre-takeover wallpaper backup (`Index.original.plist`) |
| `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist` | Active macOS wallpaper configuration |
| `~/Library/Application Support/com.apple.wallpaper/aerials/videos/` | Downloaded aerial videos used by macOS |

## CI and Releases

GitHub Actions (`.github/workflows/ci.yml`) runs `swift test` and uploads both `arm64` and `universal` DMGs as the `macos-dmgs` artifact on branch pushes and pull requests.

To publish a release:

1. Write the three-part semantic version into `VERSION`.
2. Push to the default branch with the head commit subject `chore(release): <version>` (a trailing `.0` patch digit may be omitted in the commit subject).
3. After tests and DMG builds pass, CI creates tag `v<full-version>` on that commit and attaches both DMGs to the GitHub Release.
