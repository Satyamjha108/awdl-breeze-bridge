#!/system/bin/sh
# Safe RAM-only loader for patched qca_cld3_adrastea.ko + owl (awdl0 <-> MacBook)
# Run as root in global mount namespace (su -M -c) on Redmi 13 5G (breeze).
# Leaves /vendor and /vendor_dlkm untouched.
set -e

CH="${1:-149}"
MAC_AWDL_LL="${2:-}"
MOD="/data/local/tmp/qca_cld3_adrastea.ko"
OWL="/data/local/tmp/owl"
OWL_LOG="/data/local/tmp/owl.log"

svc wifi disable
sleep 2

NEED_RELOAD=0
if ! grep -q "wma_mon_inject_raw_frame" /proc/kallsyms; then
  NEED_RELOAD=1
elif ! ip link show wlan0 >/dev/null 2>&1; then
  NEED_RELOAD=1
elif ! grep -q "/vendor/firmware/wlan/qca_cld " /proc/1/mounts 2>/dev/null; then
  NEED_RELOAD=1
fi

if [ "$NEED_RELOAD" = "1" ]; then
  # Provide WCNSS_qcom_cfg.ini at legacy path in RAM tmpfs (global mount ns via su -M!)
  if ! grep -q "/vendor/firmware/wlan/qca_cld " /proc/1/mounts 2>/dev/null; then
    mount -t tmpfs -o mode=755 tmpfs /vendor/firmware/wlan/qca_cld
    mkdir -p /vendor/firmware/wlan/qca_cld/adrastea
    cp /vendor/etc/wifi/adrastea/WCNSS_qcom_cfg.ini /vendor/firmware/wlan/qca_cld/WCNSS_qcom_cfg.ini
    cp /vendor/etc/wifi/adrastea/WCNSS_qcom_cfg.ini /vendor/firmware/wlan/qca_cld/adrastea/WCNSS_qcom_cfg.ini
    chcon -R u:object_r:vendor_firmware_file:s0 /vendor/firmware/wlan/qca_cld
    chmod -R a+rX /vendor/firmware/wlan/qca_cld
  fi
  rmmod adrastea 2>/dev/null || true
  sleep 1
  insmod "$MOD"
  sleep 3
fi

echo 4 > /sys/module/adrastea/parameters/con_mode
sleep 2
ip link set wlan0 up

killall owl 2>/dev/null || true
: > "$OWL_LOG"
"$OWL" -i wlan0 -c "$CH" -N > "$OWL_LOG" 2>&1 &
sleep 3

ip -6 route replace fe80::/64 dev awdl0 table main 2>/dev/null || true
if [ -n "$MAC_AWDL_LL" ]; then
  ip -6 rule del lookup main pref 50 2>/dev/null || true
  ip -6 rule add to "${MAC_AWDL_LL}/128" lookup main pref 50 2>/dev/null || true
fi

echo "READY: awdl0 up on channel $CH"
ip -6 addr show dev awdl0 | grep inet6
