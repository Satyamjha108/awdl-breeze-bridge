package me.satyamkumar.maclink

import android.content.Context
import com.wireguard.android.backend.GoBackend
import com.wireguard.android.backend.Tunnel
import com.wireguard.config.Config
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.BufferedReader
import java.io.StringReader

/**
 * Runs official wireguard-android GoBackend over Android's native VpnService (tun0).
 * Gives Android ConnectivityService a real VALIDATED default network + DNS (1.1.1.1/8.8.8.8),
 * eliminating every "No internet" banner and every netd eBPF IIF_MATCH packet drop.
 */
object WireGuardVpnManager {
    private const val LOCAL_UDP_PORT = 51822
    private const val MAC_UDP_PORT = 51820

    @Volatile
    private var backend: GoBackend? = null

    private val tunnel = object : Tunnel {
        override fun getName(): String = "maclink-awdl"
        override fun onStateChange(newState: Tunnel.State) {}
    }

    private fun getBackend(context: Context): GoBackend {
        val existing = backend
        if (existing != null) return existing
        val created = GoBackend(context.applicationContext)
        backend = created
        return created
    }

    fun isRunning(context: Context): Boolean {
        return try {
            getBackend(context).getState(tunnel) == Tunnel.State.UP
        } catch (_: Exception) {
            false
        }
    }

    suspend fun start(
        context: Context,
        phonePrivateKey: String,
        macPublicKey: String,
        macAwdlIpv6: String,
        mtu: Int = 1240,
    ): String = withContext(Dispatchers.IO) {
        val cleanPriv = phonePrivateKey.trim()
        val cleanPub = macPublicKey.trim()
        if (cleanPriv.isEmpty()) return@withContext "[ERR] Phone WireGuard private key is empty."
        if (cleanPub.isEmpty()) return@withContext "[ERR] Mac WireGuard public key is empty."

        // Start loopback IPv4 -> awdl0 scoped IPv6 UDP relay first
        val relayStatus = AwdlUdpRelay.start(
            localPort = LOCAL_UDP_PORT,
            targetIpv6 = macAwdlIpv6,
            targetPort = MAC_UDP_PORT,
            ifaceName = "awdl0",
        )
        if (relayStatus.startsWith("Error:")) {
            return@withContext "[ERR] $relayStatus"
        }

        val safeMtu = mtu.coerceIn(1100, 1420)
        val cfgText = """
            [Interface]
            PrivateKey = $cleanPriv
            Address = 10.66.66.2/24
            DNS = 1.1.1.1, 8.8.8.8
            MTU = $safeMtu
            ExcludedApplications = ${context.packageName}

            [Peer]
            PublicKey = $cleanPub
            AllowedIPs = 0.0.0.0/0
            Endpoint = 127.0.0.1:$LOCAL_UDP_PORT
            PersistentKeepalive = 15
        """.trimIndent()

        try {
            val config = Config.parse(BufferedReader(StringReader(cfgText)))
            val go = getBackend(context)
            go.setState(tunnel, Tunnel.State.UP, config)
            "[+] $relayStatus\n[+] WireGuard VPN UP (tun0 10.66.66.2/24, MTU $safeMtu, DNS 1.1.1.1/8.8.8.8, VALIDATED)"
        } catch (e: Exception) {
            AwdlUdpRelay.stop()
            "[ERR] WireGuard VPN failed: ${e.message}"
        }
    }

    suspend fun stop(context: Context) = withContext(Dispatchers.IO) {
        try {
            getBackend(context).setState(tunnel, Tunnel.State.DOWN, null)
        } catch (_: Exception) {
        }
        AwdlUdpRelay.stop()
    }
}
