# MacLink Hotspot

All-in-one wireless and USB internet bridge between **Apple Silicon macOS (`awdl0` / `en0`)** and **rooted Android (`qcacld-3.0` / `adrastea`, tested on Redmi 13 5G `breeze`, Android 17, KernelSU)** — built by **Satyam Kumar (`@Satyamjha108`)**.

## 5 Modes Included
1. **Direct AWDL Hotspot** — 5 GHz peer-to-peer link (`awdl0` ↔ `owl0` via patched `qca_cld3_adrastea.ko` + `seemoo-lab/owl`). Works with **no router** even when the phone is out of range of Wi-Fi.
2. **Same-Wi-Fi Bridge** — Keeps stock Wi-Fi enabled and routes HTTP/HTTPS traffic through your Mac's dual-stack C proxy (`mac_wifi_bridge`).
3. **USB Share → Mac** — Shares your phone's 5G or Wi-Fi to your Mac over USB (`rndis` / `ncm`).
4. **USB Receive ← Mac** — Routes your Mac's internet to your phone over USB (`adb reverse tcp:8888 tcp:8888`).
5. **Normal Wi-Fi** — Stops `owl`, clears proxy, restores USB to `mtp`, unloads the patched module from RAM, and restores untouched stock Wi-Fi.

## Quick Setup

### 1. macOS Proxy & One-Click Menu Bar Toggle
```bash
chmod +x setup_mac.sh macos-menubar/build.sh
./setup_mac.sh
./macos-menubar/build.sh
open ~/Applications/"MacLink Menu.app"
```
**MacLink Menu** puts a tiny icon in your macOS menu bar with:
- One-click **Start / Stop WireGuard Hotspot** (`Auto WARP/en0` or `Direct en0`)
- Live **AirDrop** warning (with shortcut to open AirDrop settings)
- One-click **Copy** for your rotated `awdl0` IPv6, Mac Wi-Fi IP, and WireGuard Public Key
- Optional one-time **Enable Passwordless Toggle** (scoped `/etc/sudoers.d/maclink-wg` validated via `visudo -cf`)

CLI alternative anytime:
```bash
sudo wifi-bridge-wg start   # or stop | status | start direct
wifi-bridge status
wifi-bridge usb             # sets up adb reverse for USB Receive mode
```

### 2. Android Device (Rooted)
1. Download the build artifacts from **GitHub Actions**:
   - `MacLinkHotspot-apk` (`app-debug.apk`)
   - `owl-android-arm64` (`owl`)
   - `breeze-qca_cld3_adrastea` (`qca_cld3_adrastea.ko` — built for `breeze` / `5.10.209-gki` modversions)
2. Push `owl` and `qca_cld3_adrastea.ko` to `/data/local/tmp/` and install `app-debug.apk`.
3. Grant **Superuser** access to **MacLink Hotspot** in your root manager (KernelSU / Magisk / APatch).
4. Enter your Mac's Wi-Fi IP and/or `awdl0` IPv6 address (shown by `wifi-bridge status`).
5. For **Direct AWDL Hotspot**, set macOS **AirDrop → Everyone for 10 Minutes**.

## Safety
The patched `.ko` module is loaded **in RAM only** with a `tmpfs` firmware overlay — `/vendor` and `/vendor_dlkm` are never modified. Rebooting or tapping **Normal Wi-Fi** always restores the original stock driver.

## License & Credits
- AWDL user-space daemon: [`seemoo-lab/owl`](https://github.com/seemoo-lab/owl)
- `qcacld-3.0` TX injection patch reference: [`kimocoder/qualcomm_android_monitor_mode`](https://github.com/kimocoder/qualcomm_android_monitor_mode) & [`tapas-wlan-inject`](https://github.com/KostyagithuJssjsj/tapas-wlan-inject)
