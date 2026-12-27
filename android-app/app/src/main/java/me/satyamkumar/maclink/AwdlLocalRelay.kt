package me.satyamkumar.maclink

import java.io.InputStream
import java.io.OutputStream
import java.net.Inet6Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.NetworkInterface
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Lightweight local IPv4 -> IPv6 link-local relay (127.0.0.1:port -> [fe80::...%awdl0]:port).
 * Prevents Android browsers/OkHttp from choking on '%awdl0' scope IDs inside global http_proxy.
 */
object AwdlLocalRelay {
    private val running = AtomicBoolean(false)
    private var serverSocket: ServerSocket? = null
    private val pool = Executors.newCachedThreadPool()

    val isRunning: Boolean
        get() = running.get()

    fun start(localPort: Int, targetIpv6: String, targetPort: Int, ifaceName: String = "awdl0"): String {
        stop()
        val cleanHost = targetIpv6.trim().removePrefix("[").removeSuffix("]").substringBefore("%")
        if (cleanHost.isEmpty()) return "Error: Mac awdl0 IPv6 address is empty."

        val ni = NetworkInterface.getByName(ifaceName)
            ?: return "Error: interface $ifaceName not found yet."
        val rawAddr = InetAddress.getByName(cleanHost)
        if (rawAddr !is Inet6Address) {
            return "Error: $cleanHost is not a valid IPv6 address."
        }
        val scopedAddr = Inet6Address.getByAddress(null, rawAddr.address, ni)

        val srv = ServerSocket()
        srv.reuseAddress = true
        srv.bind(InetSocketAddress("127.0.0.1", localPort), 128)
        serverSocket = srv
        running.set(true)

        pool.execute {
            try {
                while (running.get()) {
                    val client = srv.accept()
                    pool.execute { handleClient(client, scopedAddr, targetPort) }
                }
            } catch (_: Exception) {
                // Socket closed on stop()
            } finally {
                running.set(false)
            }
        }
        return "Relay active: 127.0.0.1:$localPort -> [$cleanHost%$ifaceName]:$targetPort"
    }

    fun stop() {
        running.set(false)
        try {
            serverSocket?.close()
        } catch (_: Exception) {
        }
        serverSocket = null
    }

    private fun handleClient(client: Socket, remoteAddr: Inet6Address, remotePort: Int) {
        var remote: Socket? = null
        try {
            client.tcpNoDelay = true
            remote = Socket()
            remote.tcpNoDelay = true
            remote.connect(InetSocketAddress(remoteAddr, remotePort), 8000)

            val cIn = client.getInputStream()
            val cOut = client.getOutputStream()
            val rIn = remote.getInputStream()
            val rOut = remote.getOutputStream()

            val t = Thread { pipe(cIn, rOut) }
            t.start()
            pipe(rIn, cOut)
            t.join(2000)
        } catch (_: Exception) {
        } finally {
            try {
                remote?.close()
            } catch (_: Exception) {
            }
            try {
                client.close()
            } catch (_: Exception) {
            }
        }
    }

    private fun pipe(input: InputStream, output: OutputStream) {
        val buf = ByteArray(65536)
        try {
            while (true) {
                val n = input.read(buf)
                if (n <= 0) break
                output.write(buf, 0, n)
                output.flush()
            }
        } catch (_: Exception) {
        }
    }
}
