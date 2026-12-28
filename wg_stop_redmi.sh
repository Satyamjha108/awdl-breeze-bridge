#!/system/bin/sh
# Tears down kernel WireGuard wg0 tunnel, auto-roaming watchdog, and netd/dnsresolver network cleanly.
NET_ID=200
WATCH_PID="/data/local/tmp/wg_roam.pid"
if [ -f "$WATCH_PID" ]; then
  old_pid="$(cat "$WATCH_PID" 2>/dev/null || true)"
  [ -n "$old_pid" ] && kill "$old_pid" >/dev/null 2>&1 || true
  rm -f "$WATCH_PID"
fi
service call dnsresolver 9 i32 "$NET_ID" >/dev/null 2>&1 || true
ndc network destroy "$NET_ID" >/dev/null 2>&1 || true
ip rule del pref 100 >/dev/null 2>&1 || true
ip route flush table 100 >/dev/null 2>&1 || true
ip link del dev wg0 >/dev/null 2>&1 || true
echo "[+] WireGuard wg0 stopped and netId $NET_ID cleaned up."
