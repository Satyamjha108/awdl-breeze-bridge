<div align="center">

<a href="https://satyamkumar.me/maclink-hotspot/">
  <img src="./assets/hero-maclink-hotspot.png" alt="MacLink Hotspot interactive 3D showcase and direct wireless bridge between macOS and Android" width="100%" />
</a>

# MacLink Hotspot

**Five-mode wireless &amp; USB internet bridge between Apple Silicon macOS (`awdl0` / `en0`) and rooted Android (`qcacld-3.0` / KernelSU).**

Routerless 5 GHz AWDL peer-to-peer link, dual-stack C LAN proxy, bidirectional USB tethering, and deterministic RAM-only rollback.

<p>
  <a href="https://satyamkumar.me/maclink-hotspot/"><img src="https://img.shields.io/badge/Website-satyamkumar.me%2Fmaclink--hotspot-c29547?style=for-the-badge&labelColor=11110e" alt="Website" /></a>
  <a href="https://github.com/Satyamjha108/maclink-hotspot/releases/latest"><img src="https://img.shields.io/github/v/release/Satyamjha108/maclink-hotspot?style=for-the-badge&color=7f8f7d&labelColor=11110e&label=Release" alt="Latest Release" /></a>
  <a href="https://github.com/Satyamjha108/maclink-hotspot/actions"><img src="https://img.shields.io/github/actions/workflow/status/Satyamjha108/maclink-hotspot/build-app.yml?style=for-the-badge&label=CI%20Build&color=7f8f7d&labelColor=11110e" alt="CI Status" /></a>
  <img src="https://img.shields.io/badge/Modes-5%20Switchable-c29547?style=for-the-badge&labelColor=11110e" alt="5 Modes" />
  <img src="https://img.shields.io/badge/Safety-RAM%20Only%20tmpfs-7f8f7d?style=for-the-badge&labelColor=11110e" alt="RAM Only Safety" />
</p>

<p>
  <img src="https://img.shields.io/badge/macOS-Apple%20Silicon%20awdl0-181713?style=flat-square&logo=apple&logoColor=eae6dc" alt="macOS" />
  <img src="https://img.shields.io/badge/Android-KernelSU%20breeze-181713?style=flat-square&logo=android&logoColor=7f8f7d" alt="Android" />
  <img src="https://img.shields.io/badge/Proxy-Dual--Stack%20C%20%5B::%5D:8888-181713?style=flat-square" alt="Dual-Stack C Proxy" />
  <img src="https://img.shields.io/badge/Vendor%20Diff-0%20Bytes-181713?style=flat-square" alt="0 Bytes Modified" />
</p>

**[Live Interactive Site](https://satyamkumar.me/maclink-hotspot/)** · **[Download v1.3.0 Release](https://github.com/Satyamjha108/maclink-hotspot/releases/latest)** · **[GitHub Actions](https://github.com/Satyamjha108/maclink-hotspot/actions)** · **[Portfolio](https://satyamkumar.me/)** · **[Privacy Policy](https://satyamkumar.me/maclink-hotspot/privacy.html)**

</div>

---

## Architecture Overview

<p align="center">
  <img src="./assets/architecture-maclink.svg" alt="MacLink Hotspot 5-mode routing architecture diagram" width="100%" />
</p>

---

## 5 Operating Modes

| # | Mode | Link Layer | Direction | Kernel Changes |
| :---: | --- | --- | --- | --- |
| **01** | **Direct AWDL Hotspot** | 5 GHz AWDL (Ch 149 / `awdl0` to `owl0`) | Android &harr; macOS (no router) | RAM-only `insmod` + `tmpfs` overlay |
| **02** | **Same-Wi-Fi Bridge** | Stock Wi-Fi LAN (`[::]:8888` C proxy) | Phone &rarr; Mac &rarr; Router | None |
| **03** | **USB Share &rarr; Mac** | USB gadget Ethernet (`rndis` / `ncm`) | Phone 5G/Wi-Fi &rarr; Mac | None |
| **04** | **USB Receive &larr; Mac** | `adb reverse tcp:8888 tcp:8888` | Mac &rarr; Phone over USB | None |
| **05** | **Normal Wi-Fi Restore** | Stock `qca_cld3_adrastea.ko` | Standard Wi-Fi restored | Unloads RAM module &amp; clears `tmpfs` |

---

## Measured Hardware Benchmarks

Captured on **Apple Silicon MacBook Air** (`en0` / `awdl0`) and **Redmi 13 5G (`breeze`, Android 17, KernelSU)**:

| Metric | Measured Result | Notes |
| --- | ---: | --- |
| **C Proxy Loopback Throughput** | **40.0 Mbps** | 10 MB transfer over `[::]:8888` (`mac_wifi_bridge.c`) |
| **Direct AWDL `ping6` Reachability** | **5 / 6** | 5 GHz Channel 149 (`5745 MHz`), routerless P2P |
| **Idle macOS CPU Usage** | **0.0%** | Lightweight zero-dependency C proxy + SwiftUI menu bar |
| **`/vendor` &amp; `/vendor_dlkm` Disk Diff** | **0 bytes** | Strictly RAM-only `tmpfs` overlay; reboot resets cleanly |

---

## Quick Setup

### 1. macOS Proxy &amp; One-Click Menu Bar Toggle

**Recommended (Homebrew):**
```bash
brew install satyamjha108/tap/maclink-hotspot
wifi-bridge status
wifi-bridge run 8888
```

**Or from source (includes LaunchAgent + Menu Bar app):**
```bash
git clone https://github.com/Satyamjha108/maclink-hotspot.git
cd maclink-hotspot
chmod +x setup_mac.sh macos-menubar/build.sh
./setup_mac.sh
./macos-menubar/build.sh
open ~/Applications/"MacLink Menu.app"
```

**MacLink Menu** sits in your macOS menu bar with:
- One-click **Start / Stop WireGuard Hotspot** (`Auto WARP/en0` or `Direct en0`)
- Live **AirDrop** warning with quick shortcut to AirDrop settings
- One-click **Copy** for your rotated `awdl0` IPv6, Mac Wi-Fi IP, and WireGuard Public Key
- Optional scoped passwordless toggle (`/etc/sudoers.d/maclink-wg`, validated via `visudo -cf`)

CLI alternative:
```bash
sudo wifi-bridge-wg start   # or: stop | status | start direct
wifi-bridge status
wifi-bridge usb             # adb reverse for USB Receive mode
```

### 2. Android Device (Rooted)

Download verified binaries with `SHA256SUMS.txt` from **[Release v1.3.0](https://github.com/Satyamjha108/maclink-hotspot/releases/latest)** (or latest nightly builds from [GitHub Actions](https://github.com/Satyamjha108/maclink-hotspot/actions)):

| Artifact | File | Purpose |
| --- | --- | --- |
| `MacLinkHotspot-apk` | `app-debug.apk` | 5-mode Android control app |
| `owl-android-arm64` | `owl` | User-space AWDL daemon (`seemoo-lab/owl`) |
| `breeze-qca_cld3_adrastea` | `qca_cld3_adrastea.ko` | Patched module for `breeze` / `5.10.209-gki` |
| `wg-android-arm64` | `wg` | Android ARM64 WireGuard CLI helper |

1. Push `owl` and `qca_cld3_adrastea.ko` to `/data/local/tmp/` and install `app-debug.apk`.
2. Grant **Superuser** access in KernelSU / Magisk / APatch.
3. Enter your Mac Wi-Fi IP and/or `awdl0` IPv6 address (printed by `wifi-bridge status`).
4. For **Direct AWDL Hotspot**, set macOS **AirDrop &rarr; Everyone for 10 Minutes**.

---

## Safety Guarantees

- **Zero persistent system writes:** Patched `.ko` loads strictly in RAM over a `tmpfs` firmware overlay. `/vendor` and `/vendor_dlkm` are untouched.
- **Deterministic rollback:** Rebooting or tapping **Normal Wi-Fi** always unloads the RAM module, unmounts `tmpfs`, and restores stock Wi-Fi.
- **Least-privilege macOS helper:** Optional sudoers entry is strictly scoped and validated via `visudo -cf`.

---

## Credits &amp; License

- AWDL daemon: [`seemoo-lab/owl`](https://github.com/seemoo-lab/owl)
- `qcacld-3.0` TX injection references: [`kimocoder/qualcomm_android_monitor_mode`](https://github.com/kimocoder/qualcomm_android_monitor_mode) &amp; [`tapas-wlan-inject`](https://github.com/KostyagithuJssjsj/tapas-wlan-inject)

<div align="center">
  <sub>Built by <a href="https://satyamkumar.me/">Satyam Kumar (@Satyamjha108)</a> &middot; <a href="https://satyamkumar.me/maclink-hotspot/">Documentation Site</a> &middot; <a href="https://github.com/Satyamjha108/phone-link-mac">Phone Link for Mac</a> &middot; <a href="https://github.com/Satyamjha108/tare-mac">Tare Suite</a></sub>
</div>
