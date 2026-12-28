# Security Policy

## Scope
`maclink-hotspot` (`https://satyamkumar.me/maclink-hotspot/`) bridges Apple Silicon macOS (`awdl0` / `en0`) and rooted Android (`qcacld-3.0` / KernelSU).

- **RAM-only kernel overlay:** `qca_cld3_adrastea.ko` and `WCNSS_qcom_cfg.ini` run strictly inside `tmpfs`. `/vendor` and `/vendor_dlkm` are never written to disk.
- **Least-privilege macOS helper:** Optional `/etc/sudoers.d/maclink-wg` rule is narrowly scoped and validated with `visudo -cf` before install.
- **Local-only traffic:** `mac_wifi_bridge` listens on local LAN/AWDL/USB interfaces with zero cloud relays or telemetry.
- **Static docs CSP:** `docs/` vendors Three.js and GSAP locally with `script-src 'self'`.
- **Verified releases:** Every binary release ships with `SHA256SUMS.txt`.

## Reporting a Vulnerability
Do not open a public issue for security defects (especially around privilege escalation, sudoers, proxy SSRF, or kernel overlay handling). Email **Satyamjha8424@gmail.com** or open a private GitHub Security Advisory.
