# MacLink Hotspot (`awdl-breeze-bridge`)

Wireless internet bridge between **Apple Silicon macOS (`awdl0` / `en0`)** and **rooted Redmi 13 5G (`breeze`, Android 17, KernelSU, `qca_cld3_adrastea.ko`)** with two wireless modes and one-tap stock Wi-Fi restore.

## Components
- **`android-app/`** — **MacLink Hotspot** (Kotlin + Jetpack Compose Material 3 app) with 3 modes:
  1. **Direct AWDL Hotspot** (`awdl0` ↔ `owl0`, 5 GHz P2P, no router required)
  2. **Same-Wi-Fi Bridge** (dual-stack high-speed LAN proxy via `mac_wifi_bridge`)
  3. **Normal Wi-Fi** (restores untouched stock `/vendor_dlkm/lib/modules/qca_cld3_adrastea.ko`)
- **`mac_wifi_bridge.c`** — Dual-stack (IPv4 + IPv6 `[::]:8888`) multi-threaded C HTTP/HTTPS `CONNECT` proxy (`TCP_NODELAY`, 1 MB socket buffers, 256 KB relay buffers).
- **`awdl_start_redmi.sh` / `awdl_stop_redmi.sh`** — Safe RAM-only `insmod` loader and stock Wi-Fi restorer (leaves `/vendor` and `/vendor_dlkm` completely untouched).
- **`.github/workflows/`**
  - `build-app.yml` — Builds `MacLinkHotspot-apk`
  - `build-owl.yml` — Cross-compiles `seemoo-lab/owl` for Android ARM64 (`/dev/tun` patch + static `libpcap`/`libev`/`libnl-3`)
  - `build-adrastea.yml` — Builds patched `qca_cld3_adrastea.ko` (`android12-5.10`, `clang-r416183b`, `MON_INJ` raw 802.11 TX injection)

## Safety
Nothing on `/vendor` or `/vendor_dlkm` is ever modified. A reboot or tapping **Stock Wi-Fi** always restores the original stock driver.
