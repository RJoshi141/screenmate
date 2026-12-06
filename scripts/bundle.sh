#!/bin/bash
# Builds Clawd.app (menu-bar style, no Dock icon) into ./build
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
APP=build/Clawd.app
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS"
cp .build/release/Clawd "$APP/Contents/MacOS/Clawd"
mkdir -p "$APP/Contents/Resources" && cp -R Resources/sounds "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Clawd</string>
  <key>CFBundleIdentifier</key><string>dev.screenmate.clawd</string>
  <key>CFBundleExecutable</key><string>Clawd</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSUIElement</key><true/>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
PLIST
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "Built $APP  →  open $APP"
