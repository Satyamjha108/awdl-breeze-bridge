#!/usr/bin/env bash
# Builds MacLink.app (via build.sh) and packages it into dist/MacLink-3.2.dmg
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
VERSION="3.2"
APP_SRC="${HOME}/Applications/MacLink.app"
DIST_DIR="${REPO_ROOT}/dist"
DMG_OUT="${DIST_DIR}/MacLink-${VERSION}.dmg"

bash "${SCRIPT_DIR}/build.sh"

mkdir -p "$DIST_DIR"
STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT

cp -R "$APP_SRC" "${STAGE_DIR}/MacLink.app"
ln -s /Applications "${STAGE_DIR}/Applications"

rm -f "$DMG_OUT"
echo "[*] Packaging ${DMG_OUT}..."
hdiutil create \
  -volname "MacLink Hotspot ${VERSION}" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  "$DMG_OUT" >/dev/null

echo "[*] Verifying ${DMG_OUT}..."
hdiutil verify "$DMG_OUT" >/dev/null

SIZE="$(ls -lh "$DMG_OUT" | awk '{print $5}')"
SHA="$(shasum -a 256 "$DMG_OUT" | awk '{print $1}')"
echo "[+] Built & verified: ${DMG_OUT}"
echo "    Size:   ${SIZE}"
echo "    SHA256: ${SHA}"
