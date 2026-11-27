#!/bin/zsh
# Builds TopCorners.app, installs it to /Applications, and relaunches it.
set -euo pipefail
cd "$(dirname "$0")"

# Build into a temp folder, then install to /Applications and relaunch.
BUILD=$(mktemp -d)
APP="$BUILD/TopCorners.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

swiftc -O -swift-version 5 main.swift -o "$APP/Contents/MacOS/TopCorners"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>TopCorners</string>
  <key>CFBundleIdentifier</key><string>local.topcorners</string>
  <key>CFBundleExecutable</key><string>TopCorners</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"

pkill -x TopCorners 2>/dev/null || true
rm -rf /Applications/TopCorners.app
ditto "$APP" /Applications/TopCorners.app
rm -rf "$BUILD"
open /Applications/TopCorners.app
echo "Installed and launched /Applications/TopCorners.app"
