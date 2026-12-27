#!/system/bin/sh
# Tears down kernel WireGuard wg0 tunnel cleanly.
ip rule del pref 100 2>/dev/null || true
ip route flush table 100 2>/dev/null || true
ip link del dev wg0 2>/dev/null || true
echo "[+] WireGuard wg0 stopped."
