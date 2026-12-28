# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.3.0] - 2026-12-28

### Added
- Android app with dual-stack proxy and helper scripts.
- USB Share -> Mac and USB Receive <- Mac modes in the Android app.
- `AwdlLocalRelay` (`127.0.0.1` -> `awdl0` IPv6) and 3D landing page.
- Kernel WireGuard `wg0` scripts for full TCP/UDP tunneling.
- Zero-dependency SwiftUI menu bar toggle app (MacLink Menu), including scoped passwordless sudoers toggle.
- GitHub Actions workflow for the Android ARM64 `wg` binary.
- GitHub Actions Pages workflow updates (`actions/upload-pages-artifact@v4`).
- Visual README with hero banner and full SEO indexing package.
- MIT `LICENSE`, `SECURITY.md`, `CONTRIBUTING.md`, and issue templates.
- Homebrew install command (`satyamjha108/tap/maclink-hotspot`).

### Changed
- Renamed the project to `maclink-hotspot`.
- Switched the Android app's WireGuard integration to native GoBackend VpnService (v1.0) to eliminate offline banners.
- Added `BridgeVpnService` with `setHttpProxy` so Chrome and apps see active internet.
- Auto-detect WARP/en0 NAT, stop `tun0` `IIF_MATCH`, and register `netId 200` DNS.
- Auto-discover rotated Mac `awdl0` IPv6 via EUI-64 with instant fast-path roaming.
- Redesigned the website as an architectural monograph and aligned the 5 mode doors.
- Added a release badge and verified download links to the README.

### Fixed
- Enabled `SO_RECV_ANYIF` (`0x1104`) so XNU accepts `awdl0` TCP connections.
- Avoided zsh globbing in the osascript sudoers installer and WireGuard toggle.
- Cleared hidden `global_http_proxy_host`/`port` and broadcast `PROXY_CHANGE` on disconnect.
- Widened topology SVG wire label gaps and fixed scroll anchors.

## [1.2.0] - 2026-12-28

### Added
- `setup_mac.sh`.

### Changed
- Sanitized personal IPs and prepared the public v1.2.0 release.

## [1.1.0] - 2026-12-28

### Added
- Custom adaptive launcher icon and Satyam Kumar admin branding.

### Fixed
- Added `gradle.properties` with `android.useAndroidX=true`.

## [1.0.0] - 2026-12-28

### Added
- Android app, USB Share -> Mac and USB Receive <- Mac modes, dual-stack C proxy, and helper scripts.
- Cloud build workflows for Android ARM64 `owl` and the `breeze` `adrastea.ko` module.
- Static `libnl-3.9.0`/`libnl-route-3.a` support and owl direct-clang build fixes.
- Qualcomm vendor header overlays (`qcom-iommu-util.h`, `cnss_utils.h`/`icnss2.h`).
- Weak stubs for 6 omitted `hdd_debugfs_*` symbols and trailing tab column in `breeze_symvers.txt` for 5.10 modpost.
- Disabled `TRIM_UNUSED_KSYMS` whitelist path and defined `in_addr_t` for libnl.
