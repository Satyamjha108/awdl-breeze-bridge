#!/system/bin/sh
# Tears down kernel WireGuard wg0 tunnel and netd/dnsresolver network cleanly.
NET_ID=200
service call dnsresolver 9 i32 "$NET_ID" >/dev/null 2>&1 || true
ndc network destroy "$NET_ID" >/dev/null 2>&1 || true
ip rule del pref 100 2>/dev/null || true
ip route flush table 100 2>/dev/null || true
ip link del dev wg0 2>/dev/null || true
echo "[+] WireGuard wg0 stopped and netId $NET_ID cleaned up."
