#!/system/bin/sh
# Brings up full Layer-3 kernel WireGuard tunnel (wg0) over awdl0 on Redmi 13 5G (breeze).
# Usage: su -c "/data/local/tmp/wg_start_redmi.sh <mac_awdl_ipv6> <mac_wg_pubkey>"
set -e

MAC_V6="${1:?Usage: wg_start_redmi.sh <mac_awdl_ipv6> <mac_wg_pubkey>}"
MAC_PUB="${2:?Usage: wg_start_redmi.sh <mac_awdl_ipv6> <mac_wg_pubkey>}"
WG="/data/local/tmp/wg"
KEY="/data/local/tmp/wg_phone.key"

if [ ! -x "$WG" ] || [ ! -f "$KEY" ]; then
  echo "[ERR] Missing $WG or $KEY"
  exit 1
fi

# Clear HTTP proxy so ALL apps use the real Layer-3 wg0 tunnel
settings delete global http_proxy 2>/dev/null || true
settings put global captive_portal_mode 0

# Ensure awdl0 route rule to Mac link-local exists
ip -6 route replace fe80::/64 dev awdl0 table main 2>/dev/null || true
ip -6 rule del lookup main pref 50 2>/dev/null || true
ip -6 rule add to "${MAC_V6}/128" lookup main pref 50 2>/dev/null || true

# Recreate kernel wg0 interface
ip link del dev wg0 2>/dev/null || true
ip link add dev wg0 type wireguard
ip address add 10.66.66.2/24 dev wg0
ip link set mtu 1360 up dev wg0

"$WG" set wg0 \
  private-key "$KEY" \
  peer "$MAC_PUB" \
  allowed-ips 0.0.0.0/0 \
  endpoint "[${MAC_V6}%awdl0]:51820" \
  persistent-keepalive 15

# Route all IPv4 traffic via wg0 (highest priority Android policy rule)
ip rule del pref 100 2>/dev/null || true
ip route replace default dev wg0 table 100
ip rule add lookup 100 pref 100

echo "[+] Kernel WireGuard wg0 UP over awdl0 -> [${MAC_V6}%awdl0]:51820"
"$WG" show wg0
