#!/bin/zsh
# With no arguments, build the universal app and ZIP. Pass arm64 or universal to build a DMG.
set -euo pipefail
cd "$(dirname "$0")/.."

case "$#:${1-}" in
    0:|1:universal) architectures=(arm64 x86_64) ;;
    1:arm64) architectures=(arm64) ;;
    *) echo "Usage: $0 [arm64|universal]" >&2; exit 2 ;;
esac

VERSION="${VERSION:-$(<VERSION)}"
number='(0|[1-9][0-9]*)'
version_pattern="^${number}[.]${number}[.]${number}$"
if ! [[ "$VERSION" =~ $version_pattern ]]; then
    echo "Invalid three-part version: $VERSION" >&2
    exit 1
fi

MIN_MACOS="$(swift package dump-package | plutil -extract platforms.0.version raw -)"
SDK_VERSION="$(xcrun --sdk macosx --show-sdk-version)"
build_args=(-c release --scratch-path ".build/bundle-${1:-universal}")
for cpu in "${architectures[@]}"; do
    build_args+=(--arch "$cpu")
done
# Record the build SDK separately from the deployment target so AppKit selects its current appearance.
swift build "${build_args[@]}" \
    -Xlinker -platform_version -Xlinker macos -Xlinker "$MIN_MACOS" -Xlinker "$SDK_VERSION"
BIN="$(swift build "${build_args[@]}" --show-bin-path)/AerialSwitcher"

slices=( $(xcrun lipo -archs "$BIN") )
if (( ${#slices} != ${#architectures} )); then
    echo "Expected architectures: ${architectures[*]}; built: ${slices[*]}" >&2
    exit 1
fi
for cpu in "${architectures[@]}"; do
    build_info="$(xcrun vtool -arch "$cpu" -show-build "$BIN")"
    if ! awk -v min="$MIN_MACOS" -v sdk="$SDK_VERSION" '
        $1 == "platform" && $2 == "MACOS" { macos = 1 }
        $1 == "minos" && "v" $2 == "v" min { matched_min = 1 }
        $1 == "sdk" && "v" $2 == "v" sdk { matched_sdk = 1 }
        END { exit !(macos && matched_min && matched_sdk) }
    ' <<< "$build_info"; then
        echo "$cpu: expected macOS $MIN_MACOS, SDK $SDK_VERSION; got:" >&2
        echo "$build_info" >&2
        exit 1
    fi
done

mkdir -p dist
staging="$(mktemp -d dist/.bundle.XXXXXX)"
trap 'rm -rf "$staging"' EXIT
image_root="$staging/image"
APP="$image_root/Aerial Switcher.app"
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
codesign --verify --strict --all-architectures "$APP"

if (( $# == 0 )); then
    zip="AerialSwitcher-$VERSION.zip"
    ditto -c -k --keepParent "$APP" "$staging/$zip"
    rm -rf "dist/Aerial Switcher.app"
    mv "$APP" "dist/Aerial Switcher.app"
    mv "$staging/$zip" "dist/$zip"
    echo "Built dist/Aerial Switcher.app and dist/$zip"
else
    dmg="AerialSwitcher-$VERSION-$1.dmg"
    ln -s /Applications "$image_root/Applications"
    hdiutil create -quiet -fs HFS+ -format UDZO -volname "Aerial Switcher" -srcfolder "$image_root" "$staging/$dmg"
    hdiutil verify -quiet "$staging/$dmg"
    mv "$staging/$dmg" "dist/$dmg"
    echo "Built dist/$dmg"
fi
