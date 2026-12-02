#!/bin/zsh
# Builds Aerial Switcher.app (and a zip of it) into dist/.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${VERSION:-1.1.2}"
APP="dist/Aerial Switcher.app"

MIN_MACOS="$(swift package dump-package | plutil -extract platforms.0.version raw -)"
SDK_VERSION="$(xcrun --sdk macosx --show-sdk-version)"
# Record the build SDK separately from the deployment target so AppKit selects its current appearance.
swift build -c release --arch arm64 --arch x86_64 \
    -Xlinker -platform_version -Xlinker macos -Xlinker "$MIN_MACOS" -Xlinker "$SDK_VERSION"
BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/AerialSwitcher"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/AerialSwitcher"
cp Assets/AppIcon.icns LICENSE "$APP/Contents/Resources/"
cp -R Assets/zh-Hans.lproj "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hans</string></array>
  <key>CFBundleExecutable</key><string>AerialSwitcher</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIdentifier</key><string>io.github.ynnju.aerial-switcher</string>
  <key>CFBundleName</key><string>Aerial Switcher</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>NSLocationUsageDescription</key><string>Use your location to schedule wallpapers at sunrise and sunset.</string>
  <key>NSLocationWhenInUseUsageDescription</key><string>Use your location to schedule wallpapers at sunrise and sunset.</string>
  <key>NSPrincipalClass</key><string>AerialSwitcherApplication</string>
  <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
EOF

# Ad-hoc signature: required to run on Apple silicon; not a Developer ID.
codesign --force --sign - "$APP"

(cd dist && ditto -c -k --keepParent "Aerial Switcher.app" "AerialSwitcher-$VERSION.zip")
echo "Built $APP"
