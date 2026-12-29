# MacLink Hotspot: User Manual & Feature Requirements

Complete requirements matrix, pre-flight checklist, and troubleshooting guide for all 5 operating modes of **MacLink Hotspot** (`v1.3.0`, Apple Silicon macOS + rooted Android / KernelSU).

---

## Quick Requirements Matrix (All 5 Modes)

| Mode | Mac Wi-Fi | Mac Bluetooth | Mac AirDrop | Mac Helper | Phone Wi-Fi | Phone Bluetooth | Phone Root | USB Cable |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **1. Direct AWDL Hotspot** *(5 GHz P2P / WireGuard)* | **ON** (no router needed) | **ON** | **Everyone (10 Min)** | `sudo wifi-bridge-wg start` (or Menu Bar toggle) | Auto-disabled by `owl` | **ON** (recommended) | **Required** (KernelSU / Magisk / APatch) | Not needed |
| **2. Same-Wi-Fi Bridge** *(Dual-Stack C LAN Proxy)* | **ON** (same LAN) | Optional | Off OK | `wifi-bridge start` (port `8888`) | **ON** (same LAN) | Optional | **Required** (sets global proxy) | Not needed |
| **3. USB Share (Phone to Mac)** | Optional | Off OK | Off OK | None | Optional (or 5G Mobile Data) | Off OK | **Required** (`rndis` / `ncm`) | **Required** |
| **4. USB Receive (Mac to Phone)** | **ON** (internet source) | Off OK | Off OK | `wifi-bridge usb` (`adb reverse`) | Off OK | Off OK | **Required** (sets `127.0.0.1:8888`) | **Required** |
| **5. Normal Wi-Fi Restore** | Any | Any | Any | Optional | Re-enabled automatically | Any | **Required** | Not needed |

---

## Mode 1 Pre-Flight Checklist (Why AirDrop / Direct AWDL Fails Most Often)

If Modes 2 to 5 work but **Mode 1 (Direct AWDL Hotspot)** does not connect, check these 4 items in order:

1. **Turn ON AirDrop = "Everyone for 10 Minutes" on Mac**
   - macOS turns AirDrop off automatically after 10 minutes.
   - Verify from Terminal:
     ```bash
     defaults read com.apple.sharingd DiscoverableMode
     ```
     Must return `Everyone` (not `Off` or `Contacts Only`).
   - Mac **Wi-Fi** and **Bluetooth** must both be **ON** for Apple's AWDL handshake.
2. **Start the Mac WireGuard server & UDP relay**
   - Run from the MacLink menu bar app or Terminal:
     ```bash
     sudo wifi-bridge-wg start
     # or, if Cloudflare WARP / another VPN is active and stalling packets:
     sudo wifi-bridge-wg start direct
     ```
   - Verify with `wifi-bridge-wg status`:
     - `Relay` must be running (`awdl_udp_relay`)
     - `ip.forwarding` must be `1`
     - `WireGuard` (`10.66.66.1/24`) must be active
3. **Update rotated Mac `awdl0` IPv6 inside the Android app**
   - macOS periodically rotates `awdl0`'s link-local IPv6 address (for example, `fe80::8886:...` can change to `fe80::8074:...`).
   - Run `wifi-bridge status` on Mac, copy the current **AWDL IPv6 for phone** value, and paste it into **Bridge Settings -> Mac awdl0 IPv6** before tapping **Direct AWDL Hotspot**.
   - *(Tip: the shell script `/data/local/tmp/wg_start_redmi.sh` auto-derives the rotated IPv6 from `owl.log` via EUI-64; the app UI currently uses the IPv6 entered in Bridge Settings.)*
4. **Confirm Android root binaries & mode state**
   - Required files in `/data/local/tmp/`:
     - `qca_cld3_adrastea.ko`
     - `owl` (executable)
     - `wg` (executable)
     - `wg_phone.key`
   - Phone **Wi-Fi** is automatically disabled by `owl` when switching to monitor/injection mode (`con_mode=4`).
   - **Location / GPS:** not required by the root `owl` daemon.
   - **Active VPN on Mac (e.g., Cloudflare WARP / `utun5`):** if pings fail in `auto` mode, disconnect WARP or run `sudo wifi-bridge-wg start direct`.

---

## Mode-by-Mode Usage Steps

### Mode 1: Direct AWDL Hotspot (Full-Tunnel WireGuard `wg0`)
1. Mac: keep **Wi-Fi ON**, **Bluetooth ON**, and set **AirDrop -> Everyone for 10 Minutes**.
2. Mac: run `sudo wifi-bridge-wg start` (or toggle **Start WireGuard Hotspot** in the menu bar app).
3. Mac: run `wifi-bridge status` and copy the current **AWDL IPv6**.
4. Phone: open **MacLink Hotspot**, paste the **Mac awdl0 IPv6** and **Mac WG Public Key** (default MTU `1240`, AWDL Channel `149`).
5. Tap **Direct AWDL Hotspot**. Wait ~6 to 10 seconds for `owl` and `wg0` to initialize, then tap **Ping Mac** (tests `10.66.66.1`, `8.8.8.8`, and `google.com`).

*(Alternative without WireGuard: turn off **Full-Tunnel WireGuard (wg0)** to use the HTTP proxy over `awdl0` on port `8888`. Requires `wifi-bridge start` on Mac instead of `wifi-bridge-wg`.)*

### Mode 2: Same-Wi-Fi Bridge (Fastest LAN Proxy)
1. Connect both Mac and phone to the **same Wi-Fi network**.
2. Mac: verify `wifi-bridge status` reports `state = running` and note `10.x.x.x:8888`.
3. Phone: enter the **Mac Wi-Fi IP** and **Port `8888`**, then tap **Same-Wi-Fi Bridge**.
4. No AirDrop, Bluetooth, or USB cable needed.

### Mode 3: USB Share (Phone 5G/Wi-Fi to Mac)
1. Connect phone to Mac over USB.
2. Phone: ensure mobile data (5G) or Wi-Fi is active, then tap **USB Share -> Mac** (enables `rndis` / `ncm`).
3. Mac: internet becomes available automatically over the USB network interface.

### Mode 4: USB Receive (Mac Internet to Phone)
1. Connect phone to Mac over USB with **USB Debugging** enabled.
2. Mac: run `wifi-bridge usb` (starts proxy on `:8888` and runs `adb reverse tcp:8888 tcp:8888`).
3. Phone: tap **USB Receive <- Mac** (sets global proxy to `127.0.0.1:8888`).
4. Note: unplugging USB drops the `adb reverse` tunnel; run `wifi-bridge usb` again after reconnecting.

### Mode 5: Normal Wi-Fi Restore
1. Tap **Normal Wi-Fi** (or **Stock Wi-Fi** shortcut) at any time.
2. Tears down `wg0`, stops `owl`, clears global HTTP proxy keys, unmounts the RAM-only `tmpfs` firmware overlay, reloads the stock Wi-Fi module, and re-enables Android Wi-Fi.
3. Rebooting the phone also restores stock Wi-Fi cleanly because `/vendor` and `/vendor_dlkm` are never modified.
