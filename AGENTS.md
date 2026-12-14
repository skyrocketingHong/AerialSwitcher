Swift Package: AerialCore owns catalog/schedule/wallpaper storage. AerialSwitcher owns menus/settings/location authorization/system events. UI and switching share schedule. AppKit About panel shared by app menu & general settings.
One timeline for fixed time, system location and manual coordinates. Drag/keyboard/accessibility edits only in fixed mode. Location on demand. Background off by default, refresh every 30 min only in enabled system mode. Mock location & clock.
Wallpaper write/takeover/restore: inject Paths + temp plists, test multiple displays, Spaces and separate screen savers. Never change real wallpaper or restart WallpaperAgent in tests.
Sync README.md/README_ZH.md and EN/zh-CN settings, menus & permission copy. For every universal slice verify minimum OS from Package.swift and actual linked SDK. CI: Apple Silicon and universal DMGs. GitHub Release only on default branch push ending in `chore(release): <版本>` matching root VERSION (trailing .0 optional).

Public-safe rules only: relative paths, sanitized examples. Keep personal settings, credentials, device IDs, internal endpoints and ops notes out. Check diff and references before commit. Preserve safety checks.
