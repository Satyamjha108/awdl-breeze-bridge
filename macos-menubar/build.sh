#!/usr/bin/env bash
# Compiles the native zero-dependency SwiftUI desktop + menu bar app into ~/Applications/MacLink.app
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="${HOME}/Applications/MacLink.app"
CONTENTS="${APP_DIR}/Contents"
MACOS_DIR="${CONTENTS}/MacOS"
RES_DIR="${CONTENTS}/Resources"
PORTRAIT_SRC="${SCRIPT_DIR}/../../satyamjha108.github.io/assets/satyam-portrait.jpg"

mkdir -p "$MACOS_DIR" "$RES_DIR"

echo "[*] Compiling MacLink v3.1 (Vermilion/Graphite instrument UI)..."
swiftc -O \
  -parse-as-library \
  -framework SwiftUI \
  -framework AppKit \
  "${SCRIPT_DIR}/MacLinkTheme.swift" \
  "${SCRIPT_DIR}/MacLinkMenuBar.swift" \
  -o "${MACOS_DIR}/MacLink"

if [ -f "$PORTRAIT_SRC" ]; then
  cp "$PORTRAIT_SRC" "${RES_DIR}/satyam-portrait.jpg"
elif [ -f "${SCRIPT_DIR}/../android-app/app/src/main/res/drawable/satyam_portrait.jpg" ]; then
  cp "${SCRIPT_DIR}/../android-app/app/src/main/res/drawable/satyam_portrait.jpg" "${RES_DIR}/satyam-portrait.jpg"
fi

# Generate a clean native Dock icon (warm obsidian rounded square with copper antenna mark)
TMP_ICON_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_ICON_DIR"' EXIT
ICON_SRC="${TMP_ICON_DIR}/icon_1024.png"
swift - "$ICON_SRC" <<'SWIFT_ICON'
import AppKit
let outPath = CommandLine.arguments[1]
let size = NSSize(width: 1024, height: 1024)
let img = NSImage(size: size)
img.lockFocus()
let rect = NSRect(origin: .zero, size: size)
let bgPath = NSBezierPath(roundedRect: rect.insetBy(dx: 100, dy: 100), xRadius: 190, yRadius: 190)
NSColor(calibratedRed: 0.095, green: 0.098, blue: 0.106, alpha: 1.0).setFill()
bgPath.fill()
NSColor(calibratedRed: 0.910, green: 0.325, blue: 0.204, alpha: 0.65).setStroke()
bgPath.lineWidth = 12
bgPath.stroke()

let symConfig = NSImage.SymbolConfiguration(pointSize: 420, weight: .semibold)
if let sym = NSImage(systemSymbolName: "dot.radiowaves.left.and.right", accessibilityDescription: nil)?
    .withSymbolConfiguration(symConfig) {
    let tinted = NSImage(size: sym.size)
    tinted.lockFocus()
    NSColor(calibratedRed: 0.910, green: 0.325, blue: 0.204, alpha: 1.0).set()
    NSRect(origin: .zero, size: sym.size).fill()
    sym.draw(in: NSRect(origin: .zero, size: sym.size), from: .zero, operation: .destinationIn, fraction: 1.0)
    tinted.unlockFocus()
    let drawRect = NSRect(
        x: (1024 - sym.size.width) / 2,
        y: (1024 - sym.size.height) / 2,
        width: sym.size.width,
        height: sym.size.height
    )
    tinted.draw(in: drawRect)
}
img.unlockFocus()
if let tiff = img.tiffRepresentation,
   let rep = NSBitmapImageRep(data: tiff),
   let png = rep.representation(using: .png, properties: [:]) {
    try png.write(to: URL(fileURLWithPath: outPath))
}
SWIFT_ICON

ICONSET="${TMP_ICON_DIR}/AppIcon.iconset"
mkdir -p "$ICONSET"
for sz in 16 32 128 256 512; do
  sips -z "$sz" "$sz" "$ICON_SRC" --out "${ICONSET}/icon_${sz}x${sz}.png" >/dev/null 2>&1
  sz2=$((sz * 2))
  sips -z "$sz2" "$sz2" "$ICON_SRC" --out "${ICONSET}/icon_${sz}x${sz}@2x.png" >/dev/null 2>&1
done
iconutil -c icns "$ICONSET" -o "${RES_DIR}/AppIcon.icns"

cat <<'EOF' > "${CONTENTS}/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>MacLink</string>
  <key>CFBundleIdentifier</key>
  <string>me.satyamkumar.maclink.app</string>
  <key>CFBundleName</key>
  <string>MacLink</string>
  <key>CFBundleDisplayName</key>
  <string>MacLink Hotspot</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>3.1</string>
  <key>CFBundleVersion</key>
  <string>4</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <false/>
</dict>
</plist>
EOF

codesign --force --sign - "$APP_DIR" 2>/dev/null || true
echo "[+] Built: ${APP_DIR}"
echo "[i] Launch with: open \"${APP_DIR}\""
