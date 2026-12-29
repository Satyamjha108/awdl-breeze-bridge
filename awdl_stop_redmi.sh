#!/system/bin/sh
# Restores normal stock Wi-Fi and clean mobile data on Redmi 13 5G (breeze).
# Optional flag: --mobile-data to recycle cellular data cleanly after clearing proxy/routes.
CYCLE_DATA=0
if [ "$1" = "--mobile-data" ]; then
  CYCLE_DATA=1
fi

if [ -x /data/local/tmp/wg_stop_redmi.sh ]; then
  /data/local/tmp/wg_stop_redmi.sh >/dev/null 2>&1 || true
fi
service call dnsresolver 9 i32 200 >/dev/null 2>&1 || true
ndc network destroy 200 >/dev/null 2>&1 || true
ip rule del pref 100 2>/dev/null || true
ip route flush table 100 2>/dev/null || true
ip link del dev wg0 2>/dev/null || true

killall owl 2>/dev/null || true
ip -6 rule del lookup main pref 50 2>/dev/null || true

# Clear EVERY global proxy key so ConnectivityService never blocks 5G/LTE after disconnect
settings put global http_proxy :0 2>/dev/null || true
settings delete global http_proxy 2>/dev/null || true
settings delete global global_http_proxy_host 2>/dev/null || true
settings delete global global_http_proxy_port 2>/dev/null || true
settings delete global global_http_proxy_exclusion_list 2>/dev/null || true
settings delete global global_proxy_pac_url 2>/dev/null || true
settings put global captive_portal_mode 1 2>/dev/null || true
am broadcast -a android.intent.action.PROXY_CHANGE >/dev/null 2>&1 || true

# Reset USB tethering function back to MTP if active
if getprop sys.usb.config 2>/dev/null | grep -qE "rndis|ncm"; then
  svc usb setFunctions mtp 2>/dev/null || true
fi

# Only reload stock Wi-Fi driver if patched monitor/injection driver or con_mode=4 is active
if [ "$(cat /sys/module/adrastea/parameters/con_mode 2>/dev/null || echo 0)" = "4" ] || grep -q wma_mon_inject_raw_frame /proc/kallsyms 2>/dev/null; then
  echo 0 > /sys/module/adrastea/parameters/con_mode 2>/dev/null || true
  sleep 1
  rmmod adrastea 2>/dev/null || true
  sleep 1
  umount /vendor/firmware/wlan/qca_cld 2>/dev/null || true
  insmod /vendor_dlkm/lib/modules/qca_cld3_adrastea.ko 2>/dev/null || true
  sleep 2
fi

if [ "$CYCLE_DATA" = "1" ]; then
  svc data disable 2>/dev/null || true
  sleep 1
  svc data enable 2>/dev/null || true
  echo "RESTORED: proxy/routes cleared and mobile data recycled"
else
  DATA_ON="$(settings get global mobile_data 2>/dev/null || echo 0)"
  svc wifi enable 2>/dev/null || true
  if [ "$DATA_ON" = "1" ]; then
    svc data disable 2>/dev/null || true
    sleep 1
    svc data enable 2>/dev/null || true
  fi
  echo "RESTORED: stock Wi-Fi enabled and proxy/routes cleared"
fi
