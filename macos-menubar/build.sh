#!/usr/bin/env bash
# Compiles the native zero-dependency SwiftUI menu bar app into ~/Applications/MacLink Menu.app
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="${HOME}/Applications/MacLink Menu.app"
CONTENTS="${APP_DIR}/Contents"
MACOS_DIR="${CONTENTS}/MacOS"

mkdir -p "$MACOS_DIR"

echo "[*] Compiling MacLinkMenuBar.swift..."
swiftc -O \
  -parse-as-library \
  -framework SwiftUI \
  -framework AppKit \
  "${SCRIPT_DIR}/MacLinkMenuBar.swift" \
  -o "${MACOS_DIR}/MacLinkMenuBar"

cat <<'EOF' > "${CONTENTS}/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>MacLinkMenuBar</string>
  <key>CFBundleIdentifier</key>
  <string>me.satyamkumar.maclink.menubar</string>
  <key>CFBundleName</key>
  <string>MacLink Menu</string>
  <key>CFBundleDisplayName</key>
  <string>MacLink Menu</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>2.0</string>
  <key>CFBundleVersion</key>
  <string>2</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSUIElement</key>
  <true/>
</dict>
</plist>
EOF

codesign --force --sign - "$APP_DIR" 2>/dev/null || true
echo "[+] Built: ${APP_DIR}"
echo "[i] Launch with: open \"${APP_DIR}\""
