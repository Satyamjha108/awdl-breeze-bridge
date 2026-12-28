#!/system/bin/sh
# Fast Layer-3 kernel WireGuard (wg0) over awdl0 on Redmi 13 5G (breeze).
# Auto-discovers Mac's rotated awdl0 IPv6 from owl.log via EUI-64 and silently roams on rotation!
# Usage: su -c "/data/local/tmp/wg_start_redmi.sh [mac_awdl_ipv6|auto] <mac_wg_pubkey> [mtu]"
set -e

ARG_V6="${1:-auto}"
MAC_PUB="${2:?Usage: wg_start_redmi.sh [mac_awdl_ipv6|auto] <mac_wg_pubkey> [mtu]}"
WG_MTU="${3:-1240}"
WG="/data/local/tmp/wg"
KEY="/data/local/tmp/wg_phone.key"
OWL_LOG="/data/local/tmp/owl.log"
WATCH_PID="/data/local/tmp/wg_roam.pid"
NET_ID=200

if [ ! -x "$WG" ] || [ ! -f "$KEY" ]; then
  echo "[ERR] Missing $WG or $KEY"
  exit 1
fi

derive_v6_from_owl() {
  [ -f "$OWL_LOG" ] || return 1
  mac="$(awk '/add peer/{m=$6} END{print m}' "$OWL_LOG" 2>/dev/null)"
  [ -n "$mac" ] || return 1
  IFS=: read -r b1 b2 b3 b4 b5 b6 <<EOF
$mac
EOF
  [ -n "$b6" ] || return 1
  f1="$(printf '%02x' $(( 0x$b1 ^ 2 )))"
  g1="$(printf '%x' $(( 0x${f1}${b2} )))"
  g2="$(printf '%x' $(( 0x${b3}ff )))"
  g3="$(printf '%x' $(( 0xfe${b4} )))"
  g4="$(printf '%x' $(( 0x${b5}${b6} )))"
  printf 'fe80::%s:%s:%s:%s\n' "$g1" "$g2" "$g3" "$g4"
}

# Prefer live EUI-64 peer from owl.log (survives macOS AWDL IPv6 rotation automatically!)
MAC_V6=""
if [ "$ARG_V6" = "auto" ] || [ -z "$ARG_V6" ]; then
  i=0
  while [ "$i" -lt 25 ]; do
    MAC_V6="$(derive_v6_from_owl || true)"
    [ -n "$MAC_V6" ] && break
    sleep 0.2
    i=$((i + 1))
  done
else
  LIVE_V6="$(derive_v6_from_owl || true)"
  if [ -n "$LIVE_V6" ]; then
    MAC_V6="$LIVE_V6"
  else
    MAC_V6="$ARG_V6"
  fi
fi

if [ -z "$MAC_V6" ]; then
  echo "[ERR] Could not detect Mac AWDL peer in $OWL_LOG (make sure AirDrop is Everyone for 10m)."
  exit 1
fi

# Stop BridgeVpnService (tun0) only if running so netd eBPF IIF_MATCH never drops wg0 replies
if ip link show tun0 >/dev/null 2>&1; then
  am startservice -n me.satyamkumar.maclink/.BridgeVpnService -a me.satyamkumar.maclink.VPN_STOP >/dev/null 2>&1 || true
fi

# Clear ALL proxy keys only if any proxy value is still set
CUR_HOST="$(settings get global global_http_proxy_host 2>/dev/null || true)"
CUR_PRX="$(settings get global http_proxy 2>/dev/null || true)"
if { [ -n "$CUR_HOST" ] && [ "$CUR_HOST" != "null" ]; } || { [ -n "$CUR_PRX" ] && [ "$CUR_PRX" != "null" ] && [ "$CUR_PRX" != ":0" ]; }; then
  settings put global http_proxy :0 >/dev/null 2>&1 || true
  settings delete global http_proxy >/dev/null 2>&1 || true
  settings delete global global_http_proxy_host >/dev/null 2>&1 || true
  settings delete global global_http_proxy_port >/dev/null 2>&1 || true
  settings delete global global_http_proxy_exclusion_list >/dev/null 2>&1 || true
  settings delete global global_proxy_pac_url >/dev/null 2>&1 || true
  am broadcast -a android.intent.action.PROXY_CHANGE >/dev/null 2>&1 || true
fi
settings put global captive_portal_mode 0 >/dev/null 2>&1 || true

# Ensure awdl0 link-local route rule exists
ip -6 route replace fe80::/64 dev awdl0 table main >/dev/null 2>&1 || true
ip -6 rule del lookup main pref 50 >/dev/null 2>&1 || true
ip -6 rule add to "${MAC_V6}/128" lookup main pref 50 >/dev/null 2>&1 || true

# Fast path: if wg0 already exists, just update peer endpoint in <50ms without tearing down!
if ip link show wg0 >/dev/null 2>&1; then
  ip link set mtu "$WG_MTU" up dev wg0 >/dev/null 2>&1 || true
  "$WG" set wg0 private-key "$KEY" peer "$MAC_PUB" allowed-ips 0.0.0.0/0 endpoint "[${MAC_V6}%awdl0]:51820" persistent-keepalive 15
else
  ip link add dev wg0 type wireguard
  ip address add 10.66.66.2/24 dev wg0
  ip link set mtu "$WG_MTU" up dev wg0
  "$WG" set wg0 private-key "$KEY" peer "$MAC_PUB" allowed-ips 0.0.0.0/0 endpoint "[${MAC_V6}%awdl0]:51820" persistent-keepalive 15
fi

# Ensure policy route pref 100 -> wg0
ip route replace default dev wg0 table 100
if ! ip rule show | grep -q "^100:.*lookup 100"; then
  ip rule del pref 100 >/dev/null 2>&1 || true
  ip rule add lookup 100 pref 100
fi

# Ensure native Android netd network + dnsresolver DNS (only recreate if missing)
if ! dumpsys dnsresolver 2>/dev/null | grep -q "^NetId: ${NET_ID}$"; then
  ndc network destroy "$NET_ID" >/dev/null 2>&1 || true
  ndc network create "$NET_ID" >/dev/null 2>&1 || true
  ndc network interface add "$NET_ID" wg0 >/dev/null 2>&1 || true
  ndc network route add "$NET_ID" wg0 0.0.0.0/0 >/dev/null 2>&1 || true
  ndc network default set "$NET_ID" >/dev/null 2>&1 || true
  ndc network users add "$NET_ID" 0-99999 >/dev/null 2>&1 || true
  service call dnsresolver 8 i32 "$NET_ID" >/dev/null 2>&1 || true
  service call dnsresolver 3 \
    i32 1 i32 140 \
    i32 "$NET_ID" i32 1800 i32 25 i32 8 i32 64 i32 5000 i32 2 \
    i32 2 s16 "1.1.1.1" s16 "8.8.8.8" \
    i32 0 s16 "" i32 0 i32 0 s16 "" i32 0 i32 0 i32 0 i32 0 i32 0 \
    i32 1 s16 "wg0" >/dev/null 2>&1 || true
fi

# Start lightweight auto-roaming watchdog detached from stdin/stdout/stderr so callers return instantly
if [ -f "$WATCH_PID" ]; then
  old_pid="$(cat "$WATCH_PID" 2>/dev/null || true)"
  [ -n "$old_pid" ] && kill "$old_pid" >/dev/null 2>&1 || true
fi
WATCH_SH="/data/local/tmp/wg_roam.sh"
cat <<EOF > "$WATCH_SH"
#!/system/bin/sh
OWL_LOG="$OWL_LOG"
WG="$WG"
MAC_PUB="$MAC_PUB"
WATCH_PID="$WATCH_PID"
cur_v6="$MAC_V6"
derive_v6() {
  [ -f "\$OWL_LOG" ] || return 1
  mac="\$(awk '/add peer/{m=\$6} END{print m}' "\$OWL_LOG" 2>/dev/null)"
  [ -n "\$mac" ] || return 1
  IFS=: read -r b1 b2 b3 b4 b5 b6 <<INNER
\$mac
INNER
  [ -n "\$b6" ] || return 1
  f1="\$(printf '%02x' \$(( 0x\$b1 ^ 2 )))"
  g1="\$(printf '%x' \$(( 0x\${f1}\${b2} )))"
  g2="\$(printf '%x' \$(( 0x\${b3}ff )))"
  g3="\$(printf '%x' \$(( 0xfe\${b4} )))"
  g4="\$(printf '%x' \$(( 0x\${b5}\${b6} )))"
  printf 'fe80::%s:%s:%s:%s\n' "\$g1" "\$g2" "\$g3" "\$g4"
}
while ip link show wg0 >/dev/null 2>&1; do
  new_v6="\$(derive_v6 || true)"
  if [ -n "\$new_v6" ] && [ "\$new_v6" != "\$cur_v6" ]; then
    ip -6 rule del lookup main pref 50 >/dev/null 2>&1 || true
    ip -6 rule add to "\${new_v6}/128" lookup main pref 50 >/dev/null 2>&1 || true
    "\$WG" set wg0 peer "\$MAC_PUB" endpoint "[\${new_v6}%awdl0]:51820" >/dev/null 2>&1 || true
    cur_v6="\$new_v6"
  fi
  sleep 2
done
rm -f "\$WATCH_PID"
EOF
chmod +x "$WATCH_SH"
nohup "$WATCH_SH" </dev/null >/dev/null 2>&1 &
echo "$!" > "$WATCH_PID"

echo "[+] Kernel WireGuard wg0 UP -> [${MAC_V6}%awdl0]:51820 (MTU ${WG_MTU}, auto-roam ON, DNS 1.1.1.1/8.8.8.8)"
"$WG" show wg0 | grep -E "endpoint|handshake|transfer"
