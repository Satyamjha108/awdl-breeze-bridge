package me.satyamkumar.maclink

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.BufferedReader
import java.io.InputStreamReader

enum class BridgeMode(val label: String) {
    STOCK("Normal Wi-Fi"),
    LAN("Same-Wi-Fi Bridge"),
    AWDL("Direct AWDL Hotspot"),
    USB_SHARE("USB Share → Mac"),
    USB_RECEIVE("USB Receive ← Mac"),
}

data class BridgeStatus(
    val hasRoot: Boolean = false,
    val activeMode: BridgeMode = BridgeMode.STOCK,
    val conMode: String = "?",
    val owlRunning: Boolean = false,
    val wgUp: Boolean = false,
    val wgVpnUp: Boolean = false,
    val dnsNetActive: Boolean = false,
    val patchedDriverLoaded: Boolean = false,
    val httpProxy: String = "null",
    val globalProxyHost: String = "null",
    val globalProxyPort: String = "null",
    val proxyDirty: Boolean = false,
    val staleRules: Boolean = false,
    val mobileDataOn: Boolean = false,
    val usbFuncs: String = "",
    val awdlIp: String = "",
    val wgIp: String = "",
    val wlanIp: String = "",
)

object BridgeController {
    private const val MOD_PATH = "/data/local/tmp/qca_cld3_adrastea.ko"
    private const val OWL_PATH = "/data/local/tmp/owl"
    private const val WG_KEY_PATH = "/data/local/tmp/wg_phone.key"
    private const val WG_STOP_SCRIPT = "/data/local/tmp/wg_stop_redmi.sh"
    private const val STOCK_MOD = "/vendor_dlkm/lib/modules/qca_cld3_adrastea.ko"
    private const val WG_NET_ID = 200

    private val ipv4Regex = Regex("""^((25[0-5]|2[0-4]\d|[01]?\d\d?)\.){3}(25[0-5]|2[0-4]\d|[01]?\d\d?)$""")
    private val ipv6Regex = Regex("""^[0-9a-fA-F:.]{2,45}$""")
    private val pubKeyRegex = Regex("""^[A-Za-z0-9+/=]{44}$""")

    private val clearProxySnippet = """
        settings put global http_proxy :0 2>/dev/null || true
        settings delete global http_proxy 2>/dev/null || true
        settings delete global global_http_proxy_host 2>/dev/null || true
        settings delete global global_http_proxy_port 2>/dev/null || true
        settings delete global global_http_proxy_exclusion_list 2>/dev/null || true
        settings delete global global_proxy_pac_url 2>/dev/null || true
        settings put global captive_portal_mode 1 2>/dev/null || true
        am broadcast -a android.intent.action.PROXY_CHANGE >/dev/null 2>&1 || true
    """.trimIndent()

    private val wgTeardownSnippet = """
        if [ -x "$WG_STOP_SCRIPT" ]; then
          "$WG_STOP_SCRIPT" >/dev/null 2>&1 || true
        fi
        service call dnsresolver 9 i32 $WG_NET_ID >/dev/null 2>&1 || true
        ndc network destroy $WG_NET_ID >/dev/null 2>&1 || true
        ip rule del pref 100 2>/dev/null || true
        ip route flush table 100 2>/dev/null || true
        ip link del dev wg0 2>/dev/null || true
    """.trimIndent()

    private fun isDirtyValue(v: String?): Boolean {
        val clean = v?.trim().orEmpty()
        return clean.isNotEmpty() && clean != "null" && clean != ":0" && clean != "0"
    }

    suspend fun runRoot(command: String): Pair<Int, String> = withContext(Dispatchers.IO) {
        try {
            // Use KernelSU -M (--mount-master) so tmpfs mounts on /vendor/firmware are visible to ueventd
            val process = ProcessBuilder("su", "-M", "-c", command)
                .redirectErrorStream(true)
                .start()
            val out = BufferedReader(InputStreamReader(process.inputStream)).use { it.readText() }
            val code = process.waitFor()
            code to out.trim()
        } catch (e: Exception) {
            -1 to "Root error: ${e.message}"
        }
    }

    suspend fun refreshStatus(context: Context): BridgeStatus {
        val wgVpnUp = WireGuardVpnManager.isRunning(context)
        val (code, out) = runRoot(
            """
            echo "ROOT=OK"
            echo "CON=$(cat /sys/module/adrastea/parameters/con_mode 2>/dev/null || echo ?)"
            echo "OWL=$(pidof owl 2>/dev/null || echo '')"
            echo "PAT=$(grep -q wma_mon_inject_raw_frame /proc/kallsyms 2>/dev/null && echo 1 || echo 0)"
            echo "PRX=$(settings get global http_proxy 2>/dev/null || echo null)"
            echo "GPH=$(settings get global global_http_proxy_host 2>/dev/null || echo null)"
            echo "GPP=$(settings get global global_http_proxy_port 2>/dev/null || echo null)"
            echo "MDATA=$(settings get global mobile_data 2>/dev/null || echo 0)"
            echo "R100=$(ip rule show 2>/dev/null | grep -q '^100:' && echo 1 || echo 0)"
            echo "R50=$(ip -6 rule show 2>/dev/null | grep -q '^50:' && echo 1 || echo 0)"
            echo "USB=$(getprop sys.usb.config 2>/dev/null || echo '')"
            echo "AIP=$(ip -6 addr show dev awdl0 2>/dev/null | awk '/fe80/{print $2; exit}')"
            echo "WIP=$(ip -4 addr show dev wlan0 2>/dev/null | awk '/inet /{print $2; exit}')"
            echo "WGIP=$(ip -4 addr show dev wg0 2>/dev/null | awk '/inet /{print $2; exit}')"
            echo "TUNIP=$(ip -4 addr show dev tun0 2>/dev/null | awk '/inet /{print $2; exit}')"
            echo "DNS=$(dumpsys dnsresolver 2>/dev/null | grep -q '^NetId: $WG_NET_ID$' && echo 1 || echo 0)"
            """.trimIndent()
        )
        if (code != 0 || !out.contains("ROOT=OK")) {
            return BridgeStatus(hasRoot = false, wgVpnUp = wgVpnUp)
        }
        val map = out.lines()
            .filter { it.contains("=") }
            .associate { it.substringBefore("=") to it.substringAfter("=") }

        val owlRunning = !map["OWL"].isNullOrBlank()
        val kernelWgIp = map["WGIP"] ?: ""
        val tunIp = map["TUNIP"] ?: ""
        val wgIp = if (wgVpnUp && tunIp.isNotEmpty()) tunIp else kernelWgIp
        val wgUp = wgVpnUp || kernelWgIp.isNotEmpty()
        val conMode = map["CON"] ?: "?"
        val proxy = map["PRX"] ?: "null"
        val gph = map["GPH"] ?: "null"
        val gpp = map["GPP"] ?: "null"
        val usbFuncs = map["USB"] ?: ""
        val proxyDirty = isDirtyValue(proxy) || isDirtyValue(gph) || isDirtyValue(gpp)
        val staleRules = (!wgUp && map["R100"] == "1") || (!owlRunning && map["R50"] == "1")
        val mobileDataOn = map["MDATA"] == "1"

        val effectiveProxy = when {
            isDirtyValue(proxy) -> proxy
            isDirtyValue(gph) && isDirtyValue(gpp) -> "$gph:$gpp"
            isDirtyValue(gph) -> gph
            else -> ""
        }

        val mode = when {
            owlRunning || conMode == "4" || wgUp -> BridgeMode.AWDL
            usbFuncs.contains("rndis") || usbFuncs.contains("ncm") -> BridgeMode.USB_SHARE
            effectiveProxy.startsWith("127.0.0.1:") -> BridgeMode.USB_RECEIVE
            effectiveProxy.isNotEmpty() -> BridgeMode.LAN
            else -> BridgeMode.STOCK
        }
        return BridgeStatus(
            hasRoot = true,
            activeMode = mode,
            conMode = conMode,
            owlRunning = owlRunning,
            wgUp = wgUp,
            wgVpnUp = wgVpnUp,
            dnsNetActive = wgVpnUp || map["DNS"] == "1",
            patchedDriverLoaded = map["PAT"] == "1",
            httpProxy = proxy,
            globalProxyHost = gph,
            globalProxyPort = gpp,
            proxyDirty = proxyDirty,
            staleRules = staleRules,
            mobileDataOn = mobileDataOn,
            usbFuncs = usbFuncs,
            awdlIp = map["AIP"] ?: "",
            wgIp = wgIp,
            wlanIp = map["WIP"] ?: "",
        )
    }

    suspend fun enableUsbShareToMac(context: Context): String {
        WireGuardVpnManager.stop(context)
        AwdlLocalRelay.stop()
        val (_, out) = runRoot(
            """
            echo "[*] Enabling USB Tethering (Phone -> Mac)..."
            $wgTeardownSnippet
            $clearProxySnippet
            svc usb setFunctions rndis 2>&1 || svc usb setFunctions ncm 2>&1 || true
            sleep 1
            echo "[+] USB Share active. USB config: $(getprop sys.usb.config)"
            ip -4 addr show dev rndis0 2>/dev/null || ip -4 addr show dev ncm0 2>/dev/null || true
            """.trimIndent()
        )
        return out
    }

    suspend fun enableUsbReceiveFromMac(context: Context, port: String): String {
        WireGuardVpnManager.stop(context)
        AwdlLocalRelay.stop()
        val cleanPort = port.trim().toIntOrNull()?.coerceIn(1, 65535)?.toString() ?: "8888"
        val (_, out) = runRoot(
            """
            echo "[*] Enabling USB Reverse Tethering (Mac -> Phone)..."
            $wgTeardownSnippet
            killall owl 2>/dev/null || true
            settings put global http_proxy "127.0.0.1:$cleanPort"
            settings put global captive_portal_mode 0
            am broadcast -a android.intent.action.PROXY_CHANGE >/dev/null 2>&1 || true
            echo "[+] Phone proxy set to 127.0.0.1:$cleanPort"
            echo "[i] On Mac run: wifi-bridge usb (or tap Mode 4 in MacLink)"
            """.trimIndent()
        )
        return out
    }

    suspend fun healMobileData(context: Context): String {
        WireGuardVpnManager.stop(context)
        AwdlLocalRelay.stop()
        val (_, out) = runRoot(
            """
            echo "[*] Healing mobile data (no reboot needed)..."
            $wgTeardownSnippet
            killall owl 2>/dev/null || true
            ip -6 rule del lookup main pref 50 2>/dev/null || true
            $clearProxySnippet
            if getprop sys.usb.config 2>/dev/null | grep -qE "rndis|ncm"; then
              svc usb setFunctions mtp 2>/dev/null || true
            fi
            if [ "$(cat /sys/module/adrastea/parameters/con_mode 2>/dev/null || echo 0)" = "4" ] || grep -q wma_mon_inject_raw_frame /proc/kallsyms 2>/dev/null; then
              echo "[*] Reloading stock Wi-Fi driver..."
              echo 0 > /sys/module/adrastea/parameters/con_mode 2>/dev/null || true
              sleep 1
              rmmod adrastea 2>/dev/null || true
              sleep 1
              umount /vendor/firmware/wlan/qca_cld 2>/dev/null || true
              insmod $STOCK_MOD 2>/dev/null || true
              sleep 2
            fi
            svc data disable 2>/dev/null || true
            sleep 1
            svc data enable 2>/dev/null || true
            echo "[+] Cleared all proxy keys (http_proxy, global_http_proxy_host/port/pac), stale routes & recycled 5G/LTE data."
            echo "    http_proxy=$(settings get global http_proxy 2>/dev/null || echo null)"
            echo "    global_http_proxy_host=$(settings get global global_http_proxy_host 2>/dev/null || echo null)"
            echo "    global_http_proxy_port=$(settings get global global_http_proxy_port 2>/dev/null || echo null)"
            """.trimIndent()
        )
        return out
    }

    suspend fun enableNormalWifi(context: Context): String {
        WireGuardVpnManager.stop(context)
        AwdlLocalRelay.stop()
        val (_, out) = runRoot(
            """
            echo "[*] Stopping WireGuard/owl and restoring normal Wi-Fi..."
            $wgTeardownSnippet
            killall owl 2>/dev/null || true
            ip -6 rule del lookup main pref 50 2>/dev/null || true
            $clearProxySnippet
            if getprop sys.usb.config 2>/dev/null | grep -qE "rndis|ncm"; then
              svc usb setFunctions mtp 2>/dev/null || true
            fi
            if [ "$(cat /sys/module/adrastea/parameters/con_mode 2>/dev/null || echo 0)" = "4" ] || grep -q wma_mon_inject_raw_frame /proc/kallsyms 2>/dev/null; then
              echo 0 > /sys/module/adrastea/parameters/con_mode 2>/dev/null || true
              sleep 1
              rmmod adrastea 2>/dev/null || true
              sleep 1
              umount /vendor/firmware/wlan/qca_cld 2>/dev/null || true
              insmod $STOCK_MOD 2>/dev/null || true
              sleep 2
            fi
            svc wifi enable 2>/dev/null || true
            if [ "$(settings get global mobile_data 2>/dev/null || echo 0)" = "1" ]; then
              svc data disable 2>/dev/null || true
              sleep 1
              svc data enable 2>/dev/null || true
            fi
            echo "[+] Normal stock Wi-Fi restored & all proxy keys cleared."
            """.trimIndent()
        )
        return out
    }

    suspend fun enableLanBridge(context: Context, macIp: String, port: String): String {
        val cleanIp = macIp.trim()
        if (!ipv4Regex.matches(cleanIp)) {
            return "[ERR] Enter a valid Mac Wi-Fi IPv4 address (e.g. 192.168.1.50)."
        }
        val cleanPort = port.trim().toIntOrNull()?.coerceIn(1, 65535)?.toString() ?: "8888"
        WireGuardVpnManager.stop(context)
        AwdlLocalRelay.stop()
        val (_, out) = runRoot(
            """
            echo "[*] Switching to Same-Wi-Fi Bridge ($cleanIp:$cleanPort)..."
            $wgTeardownSnippet
            killall owl 2>/dev/null || true
            ip -6 rule del lookup main pref 50 2>/dev/null || true
            if [ "$(cat /sys/module/adrastea/parameters/con_mode 2>/dev/null || echo 0)" = "4" ] || grep -q wma_mon_inject_raw_frame /proc/kallsyms 2>/dev/null; then
              echo 0 > /sys/module/adrastea/parameters/con_mode 2>/dev/null || true
              sleep 1
              rmmod adrastea 2>/dev/null || true
              sleep 1
              umount /vendor/firmware/wlan/qca_cld 2>/dev/null || true
              insmod $STOCK_MOD 2>/dev/null || true
              sleep 2
            fi
            svc wifi enable
            sleep 1
            settings put global http_proxy "$cleanIp:$cleanPort"
            settings put global captive_portal_mode 0
            am broadcast -a android.intent.action.PROXY_CHANGE >/dev/null 2>&1 || true
            echo "[+] LAN Bridge active -> $cleanIp:$cleanPort"
            """.trimIndent()
        )
        return out
    }

    suspend fun enableAwdlHotspot(
        context: Context,
        channel: String,
        macAwdlIpv6: String,
        port: String,
        useWireGuard: Boolean = true,
        macWgPubKey: String = "",
        wgMtu: String = "1240",
    ): String {
        val ch = when (channel.trim()) {
            "44", "6", "149" -> channel.trim()
            else -> "149"
        }
        val suppliedV6 = macAwdlIpv6.trim().removePrefix("[").removeSuffix("]").substringBefore("%")
        if (suppliedV6.isNotEmpty() && !ipv6Regex.matches(suppliedV6)) {
            return "[ERR] Invalid Mac awdl0 IPv6 format."
        }
        val cleanPub = macWgPubKey.trim()
        if (useWireGuard && !pubKeyRegex.matches(cleanPub)) {
            return "[ERR] Enter a valid 44-char Mac WireGuard Public Key in Bridge Settings."
        }
        val cleanMtu = wgMtu.trim().toIntOrNull()?.coerceIn(1100, 1420) ?: 1240
        val cleanPort = port.trim().toIntOrNull()?.coerceIn(1, 65535)?.toString() ?: "8888"
        val portInt = cleanPort.toInt()

        val bringUpRadio = """
            set -e
            if [ ! -f "$MOD_PATH" ] || [ ! -f "$OWL_PATH" ]; then
              echo "[ERR] Missing $MOD_PATH or $OWL_PATH"
              exit 1
            fi
            chmod +x "$OWL_PATH"
            if [ "$(cat /sys/module/adrastea/parameters/con_mode 2>/dev/null)" != "4" ] || ! grep -q "wma_mon_inject_raw_frame" /proc/kallsyms || ! ip link show wlan0 >/dev/null 2>&1 || ! grep -q "/vendor/firmware/wlan/qca_cld " /proc/1/mounts 2>/dev/null; then
              echo "[*] Disabling normal Wi-Fi..."
              svc wifi disable
              sleep 2
              if ! grep -q "wma_mon_inject_raw_frame" /proc/kallsyms || ! ip link show wlan0 >/dev/null 2>&1 || ! grep -q "/vendor/firmware/wlan/qca_cld " /proc/1/mounts 2>/dev/null; then
                echo "[*] Mounting RAM firmware overlay (global namespace)..."
                if ! grep -q "/vendor/firmware/wlan/qca_cld " /proc/1/mounts 2>/dev/null; then
                  mount -t tmpfs -o mode=755 tmpfs /vendor/firmware/wlan/qca_cld
                  mkdir -p /vendor/firmware/wlan/qca_cld/adrastea
                  cp /vendor/etc/wifi/adrastea/WCNSS_qcom_cfg.ini /vendor/firmware/wlan/qca_cld/WCNSS_qcom_cfg.ini
                  cp /vendor/etc/wifi/adrastea/WCNSS_qcom_cfg.ini /vendor/firmware/wlan/qca_cld/adrastea/WCNSS_qcom_cfg.ini
                  chcon -R u:object_r:vendor_firmware_file:s0 /vendor/firmware/wlan/qca_cld
                  chmod -R a+rX /vendor/firmware/wlan/qca_cld
                fi
                echo "[*] Loading patched qca_cld3_adrastea.ko..."
                rmmod adrastea 2>/dev/null || true
                sleep 1
                insmod "$MOD_PATH"
                sleep 3
              fi
              echo "[*] Switching wlan0 to monitor/injection mode..."
              echo 4 > /sys/module/adrastea/parameters/con_mode
              sleep 2
              ip link set wlan0 up
            fi
            OWL_PID="__DOLLAR__(pidof owl 2>/dev/null || echo '')"
            OWL_NEED_START=1
            if [ -n "__DOLLAR__OWL_PID" ]; then
              OWL_CMD="__DOLLAR__(tr '\0' ' ' < "/proc/__DOLLAR__OWL_PID/cmdline" 2>/dev/null || echo '')"
              if echo "__DOLLAR__OWL_CMD" | grep -q " -c $ch "; then
                OWL_NEED_START=0
                echo "[*] Reusing running owl on channel $ch."
              else
                echo "[*] Restarting owl (switching channel to $ch)..."
                killall owl 2>/dev/null || true
                sleep 1
              fi
            fi
            if [ "__DOLLAR__OWL_NEED_START" = "1" ]; then
              echo "[*] Starting owl on channel $ch..."
              : > /data/local/tmp/owl.log
              "$OWL_PATH" -i wlan0 -c "$ch" -N > /data/local/tmp/owl.log 2>&1 &
              sleep 3
            fi
            # Auto-discover rotated Mac awdl0 IPv6 via EUI-64 from owl.log
            derive_v6_from_owl() {
              [ -f /data/local/tmp/owl.log ] || return 1
              mac="__DOLLAR__(awk '/add peer/{m=__DOLLAR__6} END{print m}' /data/local/tmp/owl.log 2>/dev/null)"
              [ -n "__DOLLAR__mac" ] || return 1
              IFS=: read -r b1 b2 b3 b4 b5 b6 <<EOF
__DOLLAR__mac
EOF
              [ -n "__DOLLAR__b6" ] || return 1
              f1="__DOLLAR__(printf '%02x' __DOLLAR__(( 0x__DOLLAR__b1 ^ 2 )))"
              g1="__DOLLAR__(printf '%x' __DOLLAR__(( 0x__DOLLAR__{f1}__DOLLAR__{b2} )))"
              g2="__DOLLAR__(printf '%x' __DOLLAR__(( 0x__DOLLAR__{b3}ff )))"
              g3="__DOLLAR__(printf '%x' __DOLLAR__(( 0xfe__DOLLAR__{b4} )))"
              g4="__DOLLAR__(printf '%x' __DOLLAR__(( 0x__DOLLAR__{b5}__DOLLAR__{b6} )))"
              printf 'fe80::%s:%s:%s:%s\n' "__DOLLAR__g1" "__DOLLAR__g2" "__DOLLAR__g3" "__DOLLAR__g4"
            }
            LIVE_V6="__DOLLAR__(derive_v6_from_owl || true)"
            if [ -n "__DOLLAR__LIVE_V6" ]; then
              TARGET_V6="__DOLLAR__LIVE_V6"
              echo "DISCOVERED_V6=__DOLLAR__LIVE_V6"
            else
              TARGET_V6="$suppliedV6"
            fi
            if [ -z "__DOLLAR__TARGET_V6" ]; then
              echo "[ERR] Could not auto-detect Mac AWDL peer. Set Mac AirDrop to Everyone (10m) or enter awdl0 IPv6."
              exit 1
            fi
            ip -6 route replace fe80::/64 dev awdl0 table main 2>/dev/null || true
            ip -6 rule del lookup main pref 50 2>/dev/null || true
            ip -6 rule add to "__DOLLAR__{TARGET_V6}/128" lookup main pref 50 2>/dev/null || true
        """.trimIndent().replace("__DOLLAR__", "$")

        if (useWireGuard) {
            AwdlLocalRelay.stop()
            val (rc, out) = runRoot(
                """
                $wgTeardownSnippet
                $bringUpRadio
                $clearProxySnippet
                settings put global captive_portal_mode 0
                if [ ! -f "$WG_KEY_PATH" ]; then
                  echo "[ERR] Missing $WG_KEY_PATH"
                  exit 1
                fi
                echo "[+] AWDL radio ready on ch $ch."
                """.trimIndent()
            )
            if (rc != 0 || out.contains("[ERR]")) {
                return out
            }
            val discoveredV6 = out.lines()
                .firstOrNull { it.startsWith("DISCOVERED_V6=") }
                ?.substringAfter("=")
                ?.trim()
                ?.takeIf { ipv6Regex.matches(it) }
            val macV6 = discoveredV6 ?: suppliedV6
            if (macV6.isEmpty()) {
                return "$out\n[ERR] No Mac awdl0 IPv6 available."
            }
            val (keyRc, privKey) = runRoot("cat \"$WG_KEY_PATH\"")
            if (keyRc != 0 || privKey.isBlank()) {
                return "$out\n[ERR] Could not read phone WireGuard key at $WG_KEY_PATH"
            }
            val vpnMsg = WireGuardVpnManager.start(
                context = context,
                phonePrivateKey = privKey,
                macPublicKey = cleanPub,
                macAwdlIpv6 = macV6,
                mtu = cleanMtu,
            )
            return "$out\n$vpnMsg"
        }

        WireGuardVpnManager.stop(context)
        val (_, out) = runRoot(
            """
            $wgTeardownSnippet
            $bringUpRadio
            settings put global captive_portal_mode 0
            settings put global http_proxy "127.0.0.1:$cleanPort"
            am broadcast -a android.intent.action.PROXY_CHANGE >/dev/null 2>&1 || true
            echo "[+] AWDL HTTP proxy ready on ch $ch (make sure Mac AirDrop is Everyone for 10m)."
            ip -6 addr show dev awdl0 | grep inet6 || true
            """.trimIndent()
        )
        val discoveredV6 = out.lines()
            .firstOrNull { it.startsWith("DISCOVERED_V6=") }
            ?.substringAfter("=")
            ?.trim()
            ?.takeIf { ipv6Regex.matches(it) }
        val macV6 = discoveredV6 ?: suppliedV6
        if (macV6.isEmpty()) {
            return "$out\n[ERR] No Mac awdl0 IPv6 available for local relay."
        }
        val relayMsg = AwdlLocalRelay.start(portInt, macV6, portInt, "awdl0")
        return "$out\n[+] $relayMsg"
    }

    suspend fun pingTest(status: BridgeStatus, macIp: String, macAwdlIpv6: String): String {
        val cleanIp = macIp.trim().takeIf { ipv4Regex.matches(it) } ?: "8.8.8.8"
        val cleanV6 = macAwdlIpv6.trim().removePrefix("[").removeSuffix("]").substringBefore("%")
            .takeIf { ipv6Regex.matches(it) } ?: ""
        val cmd = when {
            status.activeMode == BridgeMode.AWDL && status.wgUp ->
                "ping -c 2 -W 2 10.66.66.1 2>&1; echo '---'; ping -c 2 -W 2 8.8.8.8 2>&1; echo '---'; ping -c 1 -W 3 google.com 2>&1"
            status.activeMode == BridgeMode.AWDL && cleanV6.isNotEmpty() ->
                "ping6 -c 3 -W 2 ${cleanV6}%awdl0 2>&1"
            else ->
                "ping -c 2 -W 2 $cleanIp 2>&1; echo '---'; ping -c 2 -W 2 1.1.1.1 2>&1"
        }
        val (_, out) = runRoot(cmd)
        return out
    }
}
