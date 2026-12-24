#!/bin/bash
set -euo pipefail

APP_NAME="UsageMonitor"
BUILD_DIR="build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

if [ -f "Assets/AppIcon.icns" ]; then
  cp "Assets/AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"
fi
if [ -f "Assets/LogoMark.png" ]; then
  cp "Assets/LogoMark.png" "${RESOURCES_DIR}/LogoMark.png"
fi

swiftc \
  -O \
  -whole-module-optimization \
  -target arm64-apple-macosx13.0 \
  -framework SwiftUI \
  -framework AppKit \
  Sources/Models.swift \
  Sources/UsageParser.swift \
  Sources/UsageService.swift \
  Sources/MenuBarView.swift \
  Sources/UsageMonitorApp.swift \
  -o "${MACOS_DIR}/${APP_NAME}"

strip -x "${MACOS_DIR}/${APP_NAME}"

cat > "${CONTENTS_DIR}/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>UsageMonitor</string>
    <key>CFBundleIdentifier</key>
    <string>com.local.UsageMonitor</string>
    <key>CFBundleName</key>
    <string>UsageMonitor</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.2</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
EOF

echo "Built: ${APP_BUNDLE}"
