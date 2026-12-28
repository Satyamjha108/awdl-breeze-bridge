# Contributing to MacLink Hotspot

Thank you for helping improve MacLink Hotspot.

## Before Opening a PR
1. Keep changes focused and minimal.
2. Never hardcode personal IP addresses, MAC addresses, WireGuard private keys, or device serial numbers.
3. For Android kernel/driver changes, preserve the **RAM-only `tmpfs` overlay** guarantee (never flash or remount `/vendor` or `/vendor_dlkm` read-write).
4. For macOS changes, validate shell scripts (`bash -n`), C proxy (`clang -O3 -pthread -Wall -Wextra mac_wifi_bridge.c -o /tmp/mac_wifi_bridge`), and docs JS (`node --check docs/js/*.js`).
5. Include the device model, Android/macOS version, and test output in your PR description.

## Reporting Bugs
Use the Bug Report issue template with your macOS version, Android device codename/kernel version, mode used, and sanitized logs.
