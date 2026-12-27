#!/system/bin/sh
# Brings up full Layer-3 kernel WireGuard tunnel (wg0) over awdl0 on Redmi 13 5G (breeze)
# with native Android netd/dnsresolver DNS (1.1.1.1 / 8.8.8.8) and ZERO VpnService IIF_MATCH drops.
# Usage: su -c "/data/local/tmp/wg_start_redmi.sh <mac_awdl_ipv6> <mac_wg_pubkey> [mtu]"
set -e

MAC_V6="${1:?Usage: wg_start_redmi.sh <mac_awdl_ipv6> <mac_wg_pubkey> [mtu]}"
MAC_PUB="${2:?Usage: wg_start_redmi.sh <mac_awdl_ipv6> <mac_wg_pubkey> [mtu]}"
WG_MTU="${3:-1240}"
WG="/data/local/tmp/wg"
KEY="/data/local/tmp/wg_phone.key"
NET_ID=200

if [ ! -x "$WG" ] || [ ! -f "$KEY" ]; then
  echo "[ERR] Missing $WG or $KEY"
  exit 1
fi

# Stop BridgeVpnService (tun0) if running so Android netd eBPF IIF_MATCH never drops wg0 replies
am startservice -n me.satyamkumar.maclink/.BridgeVpnService -a me.satyamkumar.maclink.VPN_STOP >/dev/null 2>&1 || true

# Clear ALL HTTP proxy keys so Android never sends traffic to a stale LAN proxy
settings put global http_proxy :0 2>/dev/null || true
settings delete global http_proxy 2>/dev/null || true
settings delete global global_http_proxy_host 2>/dev/null || true
settings delete global global_http_proxy_port 2>/dev/null || true
settings delete global global_http_proxy_exclusion_list 2>/dev/null || true
settings delete global global_proxy_pac_url 2>/dev/null || true
am broadcast -a android.intent.action.PROXY_CHANGE >/dev/null 2>&1 || true
settings put global captive_portal_mode 0

# Ensure awdl0 route rule to Mac link-local exists
ip -6 route replace fe80::/64 dev awdl0 table main 2>/dev/null || true
ip -6 rule del lookup main pref 50 2>/dev/null || true
ip -6 rule add to "${MAC_V6}/128" lookup main pref 50 2>/dev/null || true

# Recreate kernel wg0 interface
ndc network destroy "$NET_ID" >/dev/null 2>&1 || true
ip link del dev wg0 2>/dev/null || true
ip link add dev wg0 type wireguard
ip address add 10.66.66.2/24 dev wg0
ip link set mtu "$WG_MTU" up dev wg0

"$WG" set wg0 \
  private-key "$KEY" \
  peer "$MAC_PUB" \
  allowed-ips 0.0.0.0/0 \
  endpoint "[${MAC_V6}%awdl0]:51820" \
  persistent-keepalive 15

# Route all IPv4 traffic via wg0 (highest priority policy rule)
ip rule del pref 100 2>/dev/null || true
ip route replace default dev wg0 table 100
ip rule add lookup 100 pref 100

# Register native Android netd network + dnsresolver cache so ALL UIDs (0-99999) get DNS
ndc network create "$NET_ID" >/dev/null 2>&1 || true
ndc network interface add "$NET_ID" wg0 >/dev/null 2>&1 || true
ndc network route add "$NET_ID" wg0 0.0.0.0/0 >/dev/null 2>&1 || true
ndc network default set "$NET_ID" >/dev/null 2>&1 || true
ndc network users add "$NET_ID" 0-99999 >/dev/null 2>&1 || true

# Android IDnsResolver: tx 8 = createNetworkCache(netId), tx 3 = setResolverConfiguration(ResolverParamsParcel)
service call dnsresolver 8 i32 "$NET_ID" >/dev/null 2>&1 || true
service call dnsresolver 3 \
  i32 1 i32 140 \
  i32 "$NET_ID" i32 1800 i32 25 i32 8 i32 64 i32 5000 i32 2 \
  i32 2 s16 "1.1.1.1" s16 "8.8.8.8" \
  i32 0 \
  s16 "" \
  i32 0 \
  i32 0 \
  s16 "" \
  i32 0 \
  i32 0 \
  i32 0 \
  i32 0 \
  i32 0 \
  i32 1 s16 "wg0" >/dev/null 2>&1 || true

echo "[+] Kernel WireGuard wg0 UP over awdl0 -> [${MAC_V6}%awdl0]:51820 (MTU ${WG_MTU}, DNS 1.1.1.1/8.8.8.8)"
"$WG" show wg0
