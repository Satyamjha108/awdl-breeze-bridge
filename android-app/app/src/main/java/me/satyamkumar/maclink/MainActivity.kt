package me.satyamkumar.maclink

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.VpnService
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch

private val BgObsidian = Color(0xFF0A0D12)
private val SurfaceCard = Color(0xFF131823)
private val SurfaceElevated = Color(0xFF1A2130)
private val BorderSubtle = Color(0xFF242D3F)
private val TextPrimary = Color(0xFFF1F5F9)
private val TextSecondary = Color(0xFF94A3B8)

private val AccentStock = Color(0xFF34D399)
private val AccentLan = Color(0xFFFBBF24)
private val AccentAwdl = Color(0xFF38BDF8)
private val AccentUsbShare = Color(0xFFA78BFA)
private val AccentUsbRecv = Color(0xFFFB7185)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme(
                colorScheme = darkColorScheme(
                    background = BgObsidian,
                    surface = SurfaceCard,
                    primary = AccentAwdl,
                    onBackground = TextPrimary,
                    onSurface = TextPrimary,
                )
            ) {
                MacLinkScreen()
            }
        }
    }
}

@Composable
private fun MacLinkScreen() {
    val context = LocalContext.current
    val prefs = remember { context.getSharedPreferences("maclink_prefs", Context.MODE_PRIVATE) }
    val scope = rememberCoroutineScope()

    var status by remember { mutableStateOf(BridgeStatus()) }
    var busy by remember { mutableStateOf(false) }
    var macIp by remember { mutableStateOf(prefs.getString("mac_ip", "") ?: "") }
    var macAwdlV6 by remember {
        mutableStateOf(prefs.getString("mac_awdl_v6", "") ?: "")
    }
    var useWireGuard by remember {
        mutableStateOf(prefs.getBoolean("use_wireguard", true))
    }
    var macWgPub by remember {
        mutableStateOf(prefs.getString("mac_wg_pub", "") ?: "")
    }
    var wgMtu by remember {
        mutableStateOf(prefs.getString("wg_mtu", "1240") ?: "1240")
    }
    var port by remember { mutableStateOf(prefs.getString("port", "8888") ?: "8888") }
    var channel by remember { mutableStateOf(prefs.getString("channel", "149") ?: "149") }
    var logs by remember { mutableStateOf("Ready. Tap any mode to switch instantly.") }
    var pendingVpnPort by remember { mutableStateOf<Int?>(null) }
    var pendingWgStart by remember { mutableStateOf(false) }

    fun savePrefs() {
        prefs.edit()
            .putString("mac_ip", macIp)
            .putString("mac_awdl_v6", macAwdlV6)
            .putBoolean("use_wireguard", useWireGuard)
            .putString("mac_wg_pub", macWgPub)
            .putString("wg_mtu", wgMtu)
            .putString("port", port)
            .putString("channel", channel)
            .apply()
    }

    fun refresh() {
        scope.launch {
            status = BridgeController.refreshStatus(context)
        }
    }

    fun startLocalVpnService(p: Int) {
        val intent = Intent(context, BridgeVpnService::class.java).apply {
            action = BridgeVpnService.ACTION_START
            putExtra(BridgeVpnService.EXTRA_PORT, p)
        }
        context.startService(intent)
    }

    fun stopLocalVpnService() {
        val intent = Intent(context, BridgeVpnService::class.java).apply {
            action = BridgeVpnService.ACTION_STOP
        }
        context.startService(intent)
    }

    fun launchAwdlHotspot() {
        savePrefs()
        busy = true
        logs = if (useWireGuard) {
            "[*] Starting Direct AWDL + WireGuard VPN on ch $channel..."
        } else {
            "[*] Starting Direct AWDL Hotspot (HTTP proxy) on ch $channel..."
        }
        scope.launch {
            if (useWireGuard) {
                stopLocalVpnService()
            }
            logs = BridgeController.enableAwdlHotspot(
                context = context,
                channel = channel,
                macAwdlIpv6 = macAwdlV6,
                port = port,
                useWireGuard = useWireGuard,
                macWgPubKey = macWgPub,
                wgMtu = wgMtu,
            )
            if (!useWireGuard && logs.contains("Relay active:")) {
                val p = port.trim().toIntOrNull() ?: 8888
                startLocalVpnService(p)
            }
            status = BridgeController.refreshStatus(context)
            busy = false
        }
    }

    val vpnPermissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) { res ->
        if (res.resultCode == Activity.RESULT_OK) {
            if (pendingWgStart) {
                launchAwdlHotspot()
            } else {
                pendingVpnPort?.let { startLocalVpnService(it) }
            }
        } else if (pendingWgStart) {
            logs = "[ERR] VPN permission is required for WireGuard full-tunnel mode."
        }
        pendingVpnPort = null
        pendingWgStart = false
    }

    fun ensureVpn(portStr: String) {
        val p = portStr.trim().toIntOrNull() ?: 8888
        val prep = VpnService.prepare(context)
        if (prep != null) {
            pendingVpnPort = p
            vpnPermissionLauncher.launch(prep)
        } else {
            startLocalVpnService(p)
        }
    }

    fun ensureWgAndLaunch() {
        val prep = VpnService.prepare(context)
        if (prep != null) {
            pendingWgStart = true
            vpnPermissionLauncher.launch(prep)
        } else {
            launchAwdlHotspot()
        }
    }

    LaunchedEffect(Unit) { refresh() }

    val activeColor = when (status.activeMode) {
        BridgeMode.STOCK -> AccentStock
        BridgeMode.LAN -> AccentLan
        BridgeMode.AWDL -> AccentAwdl
        BridgeMode.USB_SHARE -> AccentUsbShare
        BridgeMode.USB_RECEIVE -> AccentUsbRecv
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(BgObsidian)
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 18.dp, vertical = 20.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        // Header
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Column {
                Text(
                    "MacLink Hotspot",
                    fontSize = 26.sp,
                    fontWeight = FontWeight.Bold,
                    color = TextPrimary,
                )
                Text(
                    "Wireless Bridge • Admin: Satyam Kumar",
                    fontSize = 12.sp,
                    color = TextSecondary,
                )
            }
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(50))
                    .background(if (status.hasRoot) AccentStock.copy(alpha = 0.14f) else Color.Red.copy(alpha = 0.14f))
                    .padding(horizontal = 12.dp, vertical = 6.dp)
            ) {
                Text(
                    text = if (status.hasRoot) "ROOT OK" else "NO ROOT",
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (status.hasRoot) AccentStock else Color(0xFFF87171),
                )
            }
        }

        // Live Status Hero Card
        Card(
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(20.dp),
            colors = CardDefaults.cardColors(containerColor = SurfaceCard),
            border = BorderStroke(1.dp, activeColor.copy(alpha = 0.35f)),
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(
                        Brush.verticalGradient(
                            listOf(activeColor.copy(alpha = 0.12f), Color.Transparent)
                        )
                    )
                    .padding(18.dp)
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Box(
                            modifier = Modifier
                                .size(12.dp)
                                .clip(CircleShape)
                                .background(activeColor)
                        )
                        Text(
                            status.activeMode.label,
                            fontSize = 18.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = TextPrimary,
                        )
                        Spacer(Modifier.weight(1f))
                        if (busy) {
                            CircularProgressIndicator(
                                modifier = Modifier.size(18.dp),
                                strokeWidth = 2.dp,
                                color = activeColor,
                            )
                        } else {
                            IconButton(
                                onClick = { refresh() },
                                modifier = Modifier.size(28.dp),
                            ) {
                                Icon(
                                    Icons.Rounded.Refresh,
                                    contentDescription = "Refresh",
                                    tint = TextSecondary,
                                    modifier = Modifier.size(18.dp),
                                )
                            }
                        }
                    }

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        MiniPill("con: ${status.conMode}")
                        MiniPill(if (status.owlRunning) "owl: ON" else "owl: OFF")
                        MiniPill(if (status.wgVpnUp) "WG VPN: ON" else if (status.wgUp) "wg0: ON" else "WG: OFF")
                        if (status.dnsNetActive) {
                            MiniPill("DNS: 1.1.1.1")
                        } else {
                            MiniPill(if (status.patchedDriverLoaded) "MON_INJ" else "Stock drv")
                        }
                    }

                    val ipLine = when {
                        status.wgVpnUp -> "tun0  ${status.wgIp}   •   awdl0  ${status.awdlIp.substringBefore("/")}"
                        status.wgUp -> "wg0  ${status.wgIp}   •   awdl0  ${status.awdlIp.substringBefore("/")}"
                        status.activeMode == BridgeMode.AWDL && status.awdlIp.isNotEmpty() -> "awdl0  ${status.awdlIp}"
                        status.wlanIp.isNotEmpty() -> "wlan0  ${status.wlanIp}"
                        else -> "proxy  ${status.httpProxy}"
                    }
                    Text(
                        ipLine,
                        fontSize = 12.sp,
                        fontFamily = FontFamily.Monospace,
                        color = TextSecondary,
                    )
                }
            }
        }

        // Mode Cards
        Text(
            "CONNECTION MODE",
            fontSize = 11.sp,
            fontWeight = FontWeight.Bold,
            color = TextSecondary,
            letterSpacing = 1.2.sp,
        )

        ModeCard(
            title = "Direct AWDL Hotspot",
            subtitle = if (useWireGuard) {
                "WireGuard VPN • No offline banners • WhatsApp, calls, Chrome"
            } else {
                "HTTP proxy mode • Works out of range of Wi-Fi"
            },
            badge = if (useWireGuard) "WG VPN" else "5 GHz P2P",
            icon = Icons.Rounded.WifiTethering,
            accent = AccentAwdl,
            selected = status.activeMode == BridgeMode.AWDL,
            enabled = !busy,
            onClick = {
                if (useWireGuard) {
                    ensureWgAndLaunch()
                } else {
                    launchAwdlHotspot()
                }
            }
        )

        ModeCard(
            title = "Same-Wi-Fi Bridge",
            subtitle = "Fastest when both devices are on the same Wi-Fi",
            badge = "LAN Proxy",
            icon = Icons.Rounded.Router,
            accent = AccentLan,
            selected = status.activeMode == BridgeMode.LAN,
            enabled = !busy,
            onClick = {
                savePrefs()
                busy = true
                logs = "[*] Switching to Same-Wi-Fi Bridge..."
                scope.launch {
                    stopLocalVpnService()
                    logs = BridgeController.enableLanBridge(context, macIp, port)
                    status = BridgeController.refreshStatus(context)
                    busy = false
                }
            }
        )

        ModeCard(
            title = "USB Share → Mac",
            subtitle = "Share phone's 5G or Wi-Fi to MacBook over USB cable",
            badge = "USB Out",
            icon = Icons.Rounded.Usb,
            accent = AccentUsbShare,
            selected = status.activeMode == BridgeMode.USB_SHARE,
            enabled = !busy,
            onClick = {
                busy = true
                logs = "[*] Enabling USB Tethering (Phone → Mac)..."
                scope.launch {
                    stopLocalVpnService()
                    logs = BridgeController.enableUsbShareToMac(context)
                    status = BridgeController.refreshStatus(context)
                    busy = false
                }
            }
        )

        ModeCard(
            title = "USB Receive ← Mac",
            subtitle = "Use Mac's internet on phone over USB cable (no Wi-Fi)",
            badge = "USB In",
            icon = Icons.Rounded.Cable,
            accent = AccentUsbRecv,
            selected = status.activeMode == BridgeMode.USB_RECEIVE,
            enabled = !busy,
            onClick = {
                savePrefs()
                busy = true
                logs = "[*] Enabling USB Reverse Tethering (Mac → Phone)..."
                scope.launch {
                    logs = BridgeController.enableUsbReceiveFromMac(context, port)
                    ensureVpn(port)
                    status = BridgeController.refreshStatus(context)
                    busy = false
                }
            }
        )

        ModeCard(
            title = "Normal Wi-Fi",
            subtitle = "Stops bridge & restores untouched stock Wi-Fi",
            badge = "Stock",
            icon = Icons.Rounded.Wifi,
            accent = AccentStock,
            selected = status.activeMode == BridgeMode.STOCK,
            enabled = !busy,
            onClick = {
                busy = true
                logs = "[*] Restoring stock Wi-Fi..."
                scope.launch {
                    stopLocalVpnService()
                    logs = BridgeController.enableNormalWifi(context)
                    status = BridgeController.refreshStatus(context)
                    busy = false
                }
            }
        )

        // Settings Card
        Card(
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(18.dp),
            colors = CardDefaults.cardColors(containerColor = SurfaceCard),
            border = BorderStroke(1.dp, BorderSubtle),
        ) {
            Column(
                modifier = Modifier.padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(
                    "BRIDGE SETTINGS",
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Bold,
                    color = TextSecondary,
                    letterSpacing = 1.2.sp,
                )

                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedTextField(
                        value = macIp,
                        onValueChange = { macIp = it },
                        label = { Text("Mac Wi-Fi IP") },
                        placeholder = { Text("e.g. 192.168.1.50") },
                        singleLine = true,
                        modifier = Modifier.weight(2f),
                    )
                    OutlinedTextField(
                        value = port,
                        onValueChange = { port = it },
                        label = { Text("Port") },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                }

                OutlinedTextField(
                    value = macAwdlV6,
                    onValueChange = { macAwdlV6 = it },
                    label = { Text("Mac awdl0 IPv6") },
                    placeholder = { Text("fe80::... (ifconfig awdl0)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            "WireGuard VPN (No Offline Banner)",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Medium,
                            color = TextPrimary,
                        )
                        Text(
                            "Native VALIDATED network • DNS 1.1.1.1 • WhatsApp/UDP",
                            fontSize = 11.sp,
                            color = TextSecondary,
                        )
                    }
                    Switch(
                        checked = useWireGuard,
                        onCheckedChange = {
                            useWireGuard = it
                            savePrefs()
                        },
                    )
                }

                if (useWireGuard) {
                    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedTextField(
                            value = macWgPub,
                            onValueChange = { macWgPub = it },
                            label = { Text("Mac WG Public Key") },
                            placeholder = { Text("base64 pubkey") },
                            singleLine = true,
                            modifier = Modifier.weight(2.4f),
                        )
                        OutlinedTextField(
                            value = wgMtu,
                            onValueChange = { wgMtu = it },
                            label = { Text("MTU") },
                            singleLine = true,
                            modifier = Modifier.weight(0.9f),
                        )
                    }
                }

                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text("AWDL Channel", fontSize = 13.sp, color = TextSecondary)
                    Spacer(Modifier.weight(1f))
                    listOf("149", "44", "6").forEach { ch ->
                        val active = channel == ch
                        FilterChip(
                            selected = active,
                            onClick = {
                                channel = ch
                                savePrefs()
                            },
                            label = { Text("Ch $ch") },
                        )
                    }
                }
            }
        }

        // Action Row
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            OutlinedButton(
                onClick = {
                    savePrefs()
                    busy = true
                    logs = "[*] Running ping test..."
                    scope.launch {
                        logs = BridgeController.pingTest(status, macIp, macAwdlV6)
                        busy = false
                    }
                },
                enabled = !busy,
                modifier = Modifier.weight(1f),
                shape = RoundedCornerShape(14.dp),
            ) {
                Icon(Icons.Rounded.Speed, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Text("Ping Mac")
            }

            Button(
                onClick = {
                    busy = true
                    logs = "[*] Restoring normal Wi-Fi..."
                    scope.launch {
                        stopLocalVpnService()
                        logs = BridgeController.enableNormalWifi(context)
                        status = BridgeController.refreshStatus(context)
                        busy = false
                    }
                },
                enabled = !busy,
                modifier = Modifier.weight(1f),
                shape = RoundedCornerShape(14.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = AccentStock,
                    contentColor = Color(0xFF042F1E),
                ),
            ) {
                Icon(Icons.Rounded.PowerSettingsNew, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Text("Stock Wi-Fi", fontWeight = FontWeight.Bold)
            }
        }

        // Terminal Output Log
        Card(
            modifier = Modifier.fillMaxWidth(),
            shape = RoundedCornerShape(16.dp),
            colors = CardDefaults.cardColors(containerColor = Color(0xFF070A0F)),
            border = BorderStroke(1.dp, BorderSubtle),
        ) {
            Column(modifier = Modifier.padding(14.dp)) {
                Text(
                    "STATUS LOG",
                    fontSize = 10.sp,
                    fontWeight = FontWeight.Bold,
                    color = TextSecondary,
                    letterSpacing = 1.2.sp,
                )
                Spacer(Modifier.height(6.dp))
                Text(
                    logs,
                    fontSize = 11.sp,
                    lineHeight = 16.sp,
                    fontFamily = FontFamily.Monospace,
                    color = Color(0xFFCBD5E1),
                )
            }
        }

        // Footer branding
        Text(
            "MacLink Hotspot v1.0 • Satyam Kumar (@Satyamjha108)",
            fontSize = 11.sp,
            color = TextSecondary.copy(alpha = 0.7f),
            modifier = Modifier
                .align(Alignment.CenterHorizontally)
                .padding(top = 4.dp, bottom = 12.dp),
        )
    }
}

@Composable
private fun MiniPill(text: String) {
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(8.dp))
            .background(SurfaceElevated)
            .padding(horizontal = 8.dp, vertical = 4.dp)
    ) {
        Text(
            text = text,
            fontSize = 11.sp,
            fontFamily = FontFamily.Monospace,
            color = TextPrimary,
        )
    }
}

@Composable
private fun ModeCard(
    title: String,
    subtitle: String,
    badge: String,
    icon: ImageVector,
    accent: Color,
    selected: Boolean,
    enabled: Boolean,
    onClick: () -> Unit,
) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(enabled = enabled, onClick = onClick),
        shape = RoundedCornerShape(18.dp),
        colors = CardDefaults.cardColors(
            containerColor = if (selected) accent.copy(alpha = 0.12f) else SurfaceCard
        ),
        border = BorderStroke(
            width = if (selected) 1.5.dp else 1.dp,
            color = if (selected) accent else BorderSubtle,
        ),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Box(
                modifier = Modifier
                    .size(44.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(accent.copy(alpha = 0.16f)),
                contentAlignment = Alignment.Center,
            ) {
                Icon(icon, contentDescription = null, tint = accent, modifier = Modifier.size(24.dp))
            }
            Column(modifier = Modifier.weight(1f)) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text(title, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = TextPrimary)
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(6.dp))
                            .background(accent.copy(alpha = 0.18f))
                            .padding(horizontal = 6.dp, vertical = 2.dp)
                    ) {
                        Text(badge, fontSize = 10.sp, fontWeight = FontWeight.Bold, color = accent)
                    }
                }
                Spacer(Modifier.height(2.dp))
                Text(subtitle, fontSize = 12.sp, color = TextSecondary)
            }
            if (selected) {
                Icon(Icons.Rounded.CheckCircle, contentDescription = "Active", tint = accent)
            }
        }
    }
}
