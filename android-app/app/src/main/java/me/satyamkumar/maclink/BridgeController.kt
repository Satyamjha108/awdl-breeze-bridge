package me.satyamkumar.maclink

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
    val patchedDriverLoaded: Boolean = false,
    val httpProxy: String = "null",
    val usbFuncs: String = "",
    val awdlIp: String = "",
    val wlanIp: String = "",
)

object BridgeController {
    private const val MOD_PATH = "/data/local/tmp/qca_cld3_adrastea.ko"
    private const val OWL_PATH = "/data/local/tmp/owl"
    private const val STOCK_MOD = "/vendor_dlkm/lib/modules/qca_cld3_adrastea.ko"

    suspend fun runRoot(command: String): Pair<Int, String> = withContext(Dispatchers.IO) {
        try {
            val process = ProcessBuilder("su", "-c", command)
                .redirectErrorStream(true)
                .start()
            val out = BufferedReader(InputStreamReader(process.inputStream)).use { it.readText() }
            val code = process.waitFor()
            code to out.trim()
        } catch (e: Exception) {
            -1 to "Root error: ${e.message}"
        }
    }

    suspend fun refreshStatus(): BridgeStatus {
        val (code, out) = runRoot(
            """
            echo "ROOT=OK"
            echo "CON=$(cat /sys/module/adrastea/parameters/con_mode 2>/dev/null || echo ?)"
            echo "OWL=$(pidof owl 2>/dev/null || echo '')"
            echo "PAT=$(grep -q wma_mon_inject_raw_frame /proc/kallsyms 2>/dev/null && echo 1 || echo 0)"
            echo "PRX=$(settings get global http_proxy 2>/dev/null || echo null)"
            echo "USB=$(getprop sys.usb.config 2>/dev/null || echo '')"
            echo "AIP=$(ip -6 addr show dev awdl0 2>/dev/null | awk '/fe80/{print $2; exit}')"
            echo "WIP=$(ip -4 addr show dev wlan0 2>/dev/null | awk '/inet /{print $2; exit}')"
            """.trimIndent()
        )
        if (code != 0 || !out.contains("ROOT=OK")) {
            return BridgeStatus(hasRoot = false)
        }
        val map = out.lines()
            .filter { it.contains("=") }
            .associate { it.substringBefore("=") to it.substringAfter("=") }

        val owlRunning = !map["OWL"].isNullOrBlank()
        val conMode = map["CON"] ?: "?"
        val proxy = map["PRX"] ?: "null"
        val usbFuncs = map["USB"] ?: ""
        val mode = when {
            owlRunning || conMode == "4" -> BridgeMode.AWDL
            usbFuncs.contains("rndis") || usbFuncs.contains("ncm") -> BridgeMode.USB_SHARE
            proxy.startsWith("127.0.0.1:") -> BridgeMode.USB_RECEIVE
            proxy.isNotBlank() && proxy != "null" && proxy != ":0" -> BridgeMode.LAN
            else -> BridgeMode.STOCK
        }
        return BridgeStatus(
            hasRoot = true,
            activeMode = mode,
            conMode = conMode,
            owlRunning = owlRunning,
            patchedDriverLoaded = map["PAT"] == "1",
            httpProxy = proxy,
            usbFuncs = usbFuncs,
            awdlIp = map["AIP"] ?: "",
            wlanIp = map["WIP"] ?: "",
        )
    }

    suspend fun enableUsbShareToMac(): String {
        AwdlLocalRelay.stop()
        val (_, out) = runRoot(
            """
            echo "[*] Enabling USB Tethering (Phone -> Mac)..."
            settings delete global http_proxy 2>/dev/null || true
            svc usb setFunctions rndis 2>&1 || svc usb setFunctions ncm 2>&1 || true
            sleep 1
            echo "[+] USB Share active. USB config: $(getprop sys.usb.config)"
            ip -4 addr show dev rndis0 2>/dev/null || ip -4 addr show dev ncm0 2>/dev/null || true
            """.trimIndent()
        )
        return out
    }

    suspend fun enableUsbReceiveFromMac(port: String): String {
        AwdlLocalRelay.stop()
        val cleanPort = port.trim().ifEmpty { "8888" }
        val (_, out) = runRoot(
            """
            echo "[*] Enabling USB Reverse Tethering (Mac -> Phone)..."
            killall owl 2>/dev/null || true
            settings put global http_proxy "127.0.0.1:$cleanPort"
            settings put global captive_portal_mode 0
            echo "[+] Phone proxy set to 127.0.0.1:$cleanPort"
            echo "[i] On Mac run: wifi-bridge usb (runs adb reverse tcp:$cleanPort tcp:$cleanPort)"
            """.trimIndent()
        )
        return out
    }

    suspend fun enableNormalWifi(): String {
        AwdlLocalRelay.stop()
        val (_, out) = runRoot(
            """
            echo "[*] Stopping owl and restoring normal Wi-Fi..."
            killall owl 2>/dev/null || true
            ip -6 rule del lookup main pref 50 2>/dev/null || true
            settings delete global http_proxy 2>/dev/null || true
            settings put global captive_portal_mode 1 2>/dev/null || true
            if getprop sys.usb.config | grep -qE "rndis|ncm"; then
              svc usb setFunctions mtp 2>/dev/null || true
            fi
            echo 0 > /sys/module/adrastea/parameters/con_mode 2>/dev/null || true
            sleep 1
            rmmod adrastea 2>/dev/null || true
            sleep 1
            umount /vendor/firmware/wlan/qca_cld 2>/dev/null || true
            insmod $STOCK_MOD 2>/dev/null || true
            sleep 2
            svc wifi enable
            echo "[+] Normal stock Wi-Fi restored."
            """.trimIndent()
        )
        return out
    }

    suspend fun enableLanBridge(macIp: String, port: String): String {
        val cleanIp = macIp.trim()
        if (cleanIp.isEmpty()) {
            return "[ERR] Please enter your Mac Wi-Fi IP (run 'wifi-bridge ip' on Mac)."
        }
        val cleanPort = port.trim().ifEmpty { "8888" }
        AwdlLocalRelay.stop()
        val (_, out) = runRoot(
            """
            echo "[*] Switching to Same-Wi-Fi Bridge ($cleanIp:$cleanPort)..."
            killall owl 2>/dev/null || true
            ip -6 rule del lookup main pref 50 2>/dev/null || true
            if [ "$(cat /sys/module/adrastea/parameters/con_mode 2>/dev/null)" = "4" ]; then
              echo 0 > /sys/module/adrastea/parameters/con_mode 2>/dev/null || true
              sleep 1
              rmmod adrastea 2>/dev/null || true
              sleep 1
              umount /vendor/firmware/wlan/qca_cld 2>/dev/null || true
              insmod $STOCK_MOD 2>/dev/null || true
              sleep 2
            fi
            svc wifi enable
            settings put global http_proxy "$cleanIp:$cleanPort"
            settings put global captive_portal_mode 0
            echo "[+] LAN Bridge active -> $cleanIp:$cleanPort"
            """.trimIndent()
        )
        return out
    }

    suspend fun enableAwdlHotspot(channel: String, macAwdlIpv6: String, port: String): String {
        val ch = channel.trim().ifEmpty { "149" }
        val macV6 = macAwdlIpv6.trim().removePrefix("[").removeSuffix("]").substringBefore("%")
        if (macV6.isEmpty()) {
            return "[ERR] Please enter your Mac awdl0 IPv6 (run 'wifi-bridge status' on Mac)."
        }
        val cleanPort = port.trim().ifEmpty { "8888" }
        val portInt = cleanPort.toIntOrNull() ?: 8888
        val (_, out) = runRoot(
            """
            set -e
            if [ ! -f "$MOD_PATH" ] || [ ! -f "$OWL_PATH" ]; then
              echo "[ERR] Missing $MOD_PATH or $OWL_PATH"
              exit 1
            fi
            chmod +x "$OWL_PATH"
            echo "[*] Disabling normal Wi-Fi..."
            svc wifi disable
            sleep 2
            if ! grep -q "wma_mon_inject_raw_frame" /proc/kallsyms; then
              echo "[*] Mounting RAM firmware overlay..."
              if ! mount | grep -q "/vendor/firmware/wlan/qca_cld "; then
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
            killall owl 2>/dev/null || true
            echo "[*] Starting owl on channel $ch..."
            "$OWL_PATH" -i wlan0 -c "$ch" -N > /data/local/tmp/owl.log 2>&1 &
            sleep 3
            ip -6 route replace fe80::/64 dev awdl0 table main 2>/dev/null || true
            ip -6 rule del lookup main pref 50 2>/dev/null || true
            ip -6 rule add to "$macV6/128" lookup main pref 50 2>/dev/null || true
            settings put global captive_portal_mode 0
            settings put global http_proxy "127.0.0.1:$cleanPort"
            echo "[+] AWDL link ready on ch $ch (make sure Mac AirDrop is Everyone for 10m)."
            ip -6 addr show dev awdl0 | grep inet6 || true
            """.trimIndent()
        )
        val relayMsg = AwdlLocalRelay.start(portInt, macV6, portInt, "awdl0")
        return "$out\n[+] $relayMsg"
    }

    suspend fun pingTest(mode: BridgeMode, macIp: String, macAwdlIpv6: String): String {
        val cmd = if (mode == BridgeMode.AWDL) {
            "ping6 -c 3 -W 2 ${macAwdlIpv6.trim()}%awdl0 2>&1"
        } else {
            "ping -c 3 -W 2 ${macIp.trim()} 2>&1"
        }
        val (_, out) = runRoot(cmd)
        return out
    }
}
