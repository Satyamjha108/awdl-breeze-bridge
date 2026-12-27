# awdl-breeze-bridge

Private cloud-build repository for bridging macOS `awdl0` <-> Redmi 13 5G (`breeze`, SM4450, `qca_cld3_adrastea.ko`, Android 17 / Kernel `5.10.266-android12-9-00669-g28b6779ba2ed`).

- `.github/workflows/build-owl.yml`: Builds `seemoo-lab/owl` for `aarch64-linux-android` (patched for `/dev/tun`).
- `.github/workflows/build-adrastea.yml`: Builds patched `qca_cld3_adrastea.ko` with raw 802.11 TX injection once `breeze_defconfig` and `breeze_symvers.txt` are added.
