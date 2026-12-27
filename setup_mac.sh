#!/usr/bin/env bash
# One-command macOS installer for MacLink Hotspot dual-stack proxy (LaunchAgent)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="$HOME/.local/bin"
SHARE_DIR="$HOME/.local/share/wifi-bridge"
PLIST="$HOME/Library/LaunchAgents/com.maclink.wifi-bridge.plist"
PORT="${1:-8888}"
UID_NUM="$(id -u)"

mkdir -p "$BIN_DIR" "$SHARE_DIR" "$HOME/Library/LaunchAgents"
cp "$SCRIPT_DIR/mac_wifi_bridge.c" "$SHARE_DIR/mac_wifi_bridge.c"
clang -O3 -pthread -Wall -Wextra -o "$BIN_DIR/mac_wifi_bridge" "$SHARE_DIR/mac_wifi_bridge.c"

cat <<EOF > "$BIN_DIR/wifi-bridge"
#!/usr/bin/env bash
set -euo pipefail
LABEL="com.maclink.wifi-bridge"
PLIST="\$HOME/Library/LaunchAgents/\${LABEL}.plist"
PORT="${PORT}"
UID_NUM="\$(id -u)"

case "\${1:-status}" in
  status)
    launchctl print "gui/\${UID_NUM}/\${LABEL}" 2>/dev/null | grep -E "state =|pid =" || echo "Not running"
    echo "LAN IP:   \$(ipconfig getifaddr en0 2>/dev/null || echo 'disconnected'):\${PORT}"
    echo "AWDL v6:  \$(ifconfig awdl0 2>/dev/null | awk '/inet6 fe80/{print \$2; exit}')"
    ;;
  start)
    launchctl bootstrap "gui/\${UID_NUM}" "\$PLIST" 2>/dev/null || launchctl kickstart -k "gui/\${UID_NUM}/\${LABEL}"
    "\$0" status
    ;;
  stop)
    launchctl bootout "gui/\${UID_NUM}" "\$PLIST" 2>/dev/null || true
    echo "Stopped \${LABEL}"
    ;;
  restart)
    launchctl kickstart -k "gui/\${UID_NUM}/\${LABEL}" 2>/dev/null || "\$0" start
    "\$0" status
    ;;
  ip)
    echo "\$(ipconfig getifaddr en0 2>/dev/null || echo 'disconnected'):\${PORT}"
    ;;
  usb)
    launchctl print "gui/\${UID_NUM}/\${LABEL}" >/dev/null 2>&1 || "\$0" start >/dev/null
    adb reverse "tcp:\${PORT}" "tcp:\${PORT}"
    echo "USB reverse tunnel ready: Phone 127.0.0.1:\${PORT} -> Mac :\${PORT}"
    ;;
  *)
    echo "Usage: wifi-bridge {status|start|stop|restart|ip|usb}"
    exit 1
    ;;
esac
EOF
chmod +x "$BIN_DIR/wifi-bridge"

cat <<EOF > "$PLIST"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.maclink.wifi-bridge</string>
    <key>ProgramArguments</key>
    <array>
        <string>${BIN_DIR}/mac_wifi_bridge</string>
        <string>${PORT}</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>/tmp/mac_wifi_bridge.log</string>
    <key>StandardErrorPath</key>
    <string>/tmp/mac_wifi_bridge.err.log</string>
</dict>
</plist>
EOF

launchctl bootout "gui/${UID_NUM}" "$PLIST" 2>/dev/null || true
launchctl bootstrap "gui/${UID_NUM}" "$PLIST"
echo "Installed MacLink Hotspot proxy on [::]:${PORT}"
"$BIN_DIR/wifi-bridge" status
