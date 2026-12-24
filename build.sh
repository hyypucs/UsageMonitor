#!/bin/bash
set -euo pipefail

APP_NAME="UsageMonitor"
BUILD_DIR="build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
DMG_PATH="${BUILD_DIR}/${APP_NAME}.dmg"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

BUILD_MODE="release"
MAKE_DMG=false

for arg in "$@"; do
  case "$arg" in
    release|--release) BUILD_MODE="release" ;;
    debug|--debug) BUILD_MODE="debug" ;;
    dmg|--dmg) MAKE_DMG=true ;;
    -h|--help)
      echo "Usage: $0 [release|debug] [--dmg]"
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: $0 [release|debug] [--dmg]" >&2
      exit 1
      ;;
  esac
done

if [ "${BUILD_MODE}" = "debug" ]; then
  SWIFT_FLAGS=(-Onone -g -D DEBUG)
else
  SWIFT_FLAGS=(-O -whole-module-optimization)
fi

rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

if [ -f "Assets/AppIcon.icns" ]; then
  cp "Assets/AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"
fi
if [ -f "Assets/LogoMark.png" ]; then
  cp "Assets/LogoMark.png" "${RESOURCES_DIR}/LogoMark.png"
fi

swiftc \
  "${SWIFT_FLAGS[@]}" \
  -target arm64-apple-macosx13.0 \
  -framework SwiftUI \
  -framework AppKit \
  Sources/Models.swift \
  Sources/UsageParser.swift \
  Sources/UsageService.swift \
  Sources/MenuBarView.swift \
  Sources/UsageMonitorApp.swift \
  -o "${MACOS_DIR}/${APP_NAME}"

if [ "${BUILD_MODE}" = "release" ]; then
  strip -x "${MACOS_DIR}/${APP_NAME}"
fi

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
    <string>1.0.3</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
EOF

echo "Built (${BUILD_MODE}): ${APP_BUNDLE}"

if [ "${MAKE_DMG}" = true ]; then
  hdiutil create -volname "${APP_NAME}" -srcfolder "${APP_BUNDLE}" -ov -format UDZO "${DMG_PATH}"
  echo "Packaged: ${DMG_PATH}"
fi
