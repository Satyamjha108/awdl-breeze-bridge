package me.satyamkumar.maclink

import android.content.Intent
import android.net.ProxyInfo
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor

/**
 * Registers a lightweight local VPN interface with ProxyInfo=127.0.0.1:<port> so Android
 * ConnectivityService reports an active default INTERNET network even when Wi-Fi & mobile data
 * are off (Direct AWDL Hotspot / USB Receive modes). Excludes this app to prevent loops.
 */
class BridgeVpnService : VpnService() {
    private var vpnInterface: ParcelFileDescriptor? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopVpn()
            stopSelf()
            return START_NOT_STICKY
        }

        val port = intent?.getIntExtra(EXTRA_PORT, 8888) ?: 8888
        startVpn(port)
        return START_STICKY
    }

    private fun startVpn(port: Int) {
        stopVpn()
        try {
            val builder = Builder()
                .setSession("MacLink Hotspot")
                .setMtu(1400)
                .addAddress("10.233.233.2", 32)
                .addRoute("0.0.0.0", 0)
                .addDnsServer("1.1.1.1")
                .addDisallowedApplication(packageName)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                builder.setHttpProxy(ProxyInfo.buildDirectProxy("127.0.0.1", port))
                builder.setMetered(false)
            }

            vpnInterface = builder.establish()
        } catch (_: Exception) {
        }
    }

    private fun stopVpn() {
        try {
            vpnInterface?.close()
        } catch (_: Exception) {
        }
        vpnInterface = null
    }

    override fun onDestroy() {
        stopVpn()
        super.onDestroy()
    }

    companion object {
        const val ACTION_START = "me.satyamkumar.maclink.VPN_START"
        const val ACTION_STOP = "me.satyamkumar.maclink.VPN_STOP"
        const val EXTRA_PORT = "port"
    }
}
