#!/system/bin/sh
# Restores normal stock Wi-Fi on Redmi 13 5G (breeze).
killall owl 2>/dev/null || true
ip -6 rule del lookup main pref 50 2>/dev/null || true
echo 0 > /sys/module/adrastea/parameters/con_mode 2>/dev/null || true
sleep 1
rmmod adrastea 2>/dev/null || true
sleep 1
umount /vendor/firmware/wlan/qca_cld 2>/dev/null || true
insmod /vendor_dlkm/lib/modules/qca_cld3_adrastea.ko 2>/dev/null || true
sleep 2
svc wifi enable
echo "RESTORED: stock Wi-Fi enabled"
