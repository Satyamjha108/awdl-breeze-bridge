package me.satyamkumar.maclink

import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.Inet6Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.NetworkInterface
import java.net.SocketAddress
import java.util.concurrent.atomic.AtomicBoolean

/**
 * High-throughput local UDP relay: 127.0.0.1:<localPort> <-> [<macAwdlIpv6>%awdl0]:<remotePort>.
 * Needed because wireguard-android's InetEndpoint parser rejects IPv6 link-local '%awdl0' zone IDs.
 * Runs inside the excluded MacLink app UID so packets leave directly over awdl0 with zero VPN loop.
 */
object AwdlUdpRelay {
    private const val SOCK_BUF_BYTES = 4 * 1024 * 1024
    private val running = AtomicBoolean(false)

    @Volatile
    private var localSocket: DatagramSocket? = null

    @Volatile
    private var remoteSocket: DatagramSocket? = null

    @Volatile
    private var clientAddr: SocketAddress? = null

    @Volatile
    private var txThread: Thread? = null

    @Volatile
    private var rxThread: Thread? = null

    val isRunning: Boolean
        get() = running.get()

    fun start(
        localPort: Int = 51822,
        targetIpv6: String,
        targetPort: Int = 51820,
        ifaceName: String = "awdl0",
    ): String {
        stop()
        val cleanHost = targetIpv6.trim().removePrefix("[").removeSuffix("]").substringBefore("%")
        if (cleanHost.isEmpty()) return "Error: Mac awdl0 IPv6 address is empty."

        // Wait briefly for owl to finish creating awdl0 if just launched
        var ni: NetworkInterface? = null
        repeat(6) {
            ni = NetworkInterface.getByName(ifaceName)
            if (ni != null) return@repeat
            try {
                Thread.sleep(250)
            } catch (_: InterruptedException) {
            }
        }
        val iface = ni ?: return "Error: interface $ifaceName not found yet."

        val rawAddr = InetAddress.getByName(cleanHost)
        if (rawAddr !is Inet6Address) {
            return "Error: $cleanHost is not a valid IPv6 address."
        }
        val scopedAddr = Inet6Address.getByAddress(null, rawAddr.address, iface)

        val lSock = DatagramSocket(null).apply {
            reuseAddress = true
            receiveBufferSize = SOCK_BUF_BYTES
            sendBufferSize = SOCK_BUF_BYTES
            bind(InetSocketAddress("127.0.0.1", localPort))
        }
        val rSock = DatagramSocket(null).apply {
            reuseAddress = true
            receiveBufferSize = SOCK_BUF_BYTES
            sendBufferSize = SOCK_BUF_BYTES
            bind(InetSocketAddress(0))
        }

        localSocket = lSock
        remoteSocket = rSock
        clientAddr = null
        running.set(true)

        val remoteTarget = InetSocketAddress(scopedAddr, targetPort)

        txThread = Thread({
            val buf = ByteArray(65535)
            val inPkt = DatagramPacket(buf, buf.size)
            try {
                while (running.get()) {
                    lSock.receive(inPkt)
                    clientAddr = inPkt.socketAddress
                    val outPkt = DatagramPacket(buf, inPkt.length, remoteTarget)
                    rSock.send(outPkt)
                }
            } catch (_: Exception) {
                // Closed on stop()
            }
        }, "awdl-udp-tx").apply {
            isDaemon = true
            start()
        }

        rxThread = Thread({
            val buf = ByteArray(65535)
            val inPkt = DatagramPacket(buf, buf.size)
            try {
                while (running.get()) {
                    rSock.receive(inPkt)
                    val dest = clientAddr ?: continue
                    val outPkt = DatagramPacket(buf, inPkt.length, dest)
                    lSock.send(outPkt)
                }
            } catch (_: Exception) {
                // Closed on stop()
            }
        }, "awdl-udp-rx").apply {
            isDaemon = true
            start()
        }

        return "UDP relay active: 127.0.0.1:$localPort <-> [$cleanHost%$ifaceName]:$targetPort"
    }

    fun stop() {
        running.set(false)
        try {
            localSocket?.close()
        } catch (_: Exception) {
        }
        try {
            remoteSocket?.close()
        } catch (_: Exception) {
        }
        localSocket = null
        remoteSocket = null
        clientAddr = null
        txThread?.interrupt()
        rxThread?.interrupt()
        txThread = null
        rxThread = null
    }
}
