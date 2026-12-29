import AppKit
import SwiftUI

@main
struct MacLinkMenuBarApp: App {
    @ObservedObject private var vm = BridgeViewModel.shared

    var body: some Scene {
        MenuBarExtra {
            MenuContentView(vm: vm)
                .frame(width: 348)
        } label: {
            Image(systemName: vm.menuIconName)
                .symbolRenderingMode(.hierarchical)
        }
        .menuBarExtraStyle(.window)
    }
}

enum MacLinkMode: String, CaseIterable, Identifiable {
    case awdl = "awdl"
    case lan = "lan"
    case usbShare = "usb_share"
    case usbReceive = "usb_receive"
    case stock = "stock"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .awdl: return "1. Direct AWDL Hotspot"
        case .lan: return "2. Same-Wi-Fi Bridge"
        case .usbShare: return "3. USB Share -> Mac"
        case .usbReceive: return "4. USB Receive <- Mac"
        case .stock: return "5. Normal Wi-Fi Restore"
        }
    }

    var subtitle: String {
        switch self {
        case .awdl: return "5 GHz AirDrop + WireGuard + owl"
        case .lan: return "LAN Proxy :8888 (same Wi-Fi)"
        case .usbShare: return "Phone 5G/Wi-Fi -> Mac over USB"
        case .usbReceive: return "Mac internet -> Phone (adb reverse)"
        case .stock: return "Stop bridge, clear proxy & restore"
        }
    }

    var icon: String {
        switch self {
        case .awdl: return "dot.radiowaves.left.and.right"
        case .lan: return "wifi"
        case .usbShare: return "iphone.and.arrow.forward"
        case .usbReceive: return "laptopcomputer.and.arrow.down"
        case .stock: return "arrow.counterclockwise.circle"
        }
    }
}

struct MenuContentView: View {
    @ObservedObject var vm: BridgeViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            // Header
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("MacLink Hotspot")
                        .font(.system(size: 14, weight: .semibold))
                    Text("v2.0 • One-Click 5-Mode Native Control")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(vm.activeBadgeText)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(vm.isAnyActive ? Color.green.opacity(0.18) : Color.secondary.opacity(0.14))
                    )
                    .foregroundStyle(vm.isAnyActive ? Color.green : Color.secondary)
            }

            // Live Readiness Strip (shows prerequisites BEFORE user clicks!)
            VStack(spacing: 5) {
                HStack(spacing: 6) {
                    ReadinessPill(
                        label: "ADB",
                        value: vm.adbConnected ? (vm.adbModel.isEmpty ? "Ready" : vm.adbModel) : "Unplugged",
                        ok: vm.adbConnected,
                        warn: false
                    )
                    ReadinessPill(
                        label: "AirDrop",
                        value: vm.isAirDropEveryone ? "Everyone" : vm.airDropMode,
                        ok: vm.isAirDropEveryone,
                        warn: !vm.isAirDropEveryone
                    )
                }
                HStack(spacing: 6) {
                    ReadinessPill(
                        label: "Route",
                        value: vm.egressIface.isEmpty ? "None" : (vm.egressIface.hasPrefix("utun") ? "\(vm.egressIface) (VPN)" : vm.egressIface),
                        ok: !vm.egressIface.isEmpty && !vm.egressIface.hasPrefix("utun"),
                        warn: vm.egressIface.hasPrefix("utun")
                    )
                    ReadinessPill(
                        label: "Sudo",
                        value: vm.hasPasswordlessSudo ? "No Prompt" : "Prompt",
                        ok: vm.hasPasswordlessSudo,
                        warn: !vm.hasPasswordlessSudo
                    )
                }
            }

            if !vm.isAirDropEveryone {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                    Text("Mode 1 needs AirDrop = Everyone (10m)")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Open") { vm.openAirDropSettings() }
                        .controlSize(.mini)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.orange.opacity(0.10)))
            }

            // 5 One-Click Mode Switches
            VStack(spacing: 6) {
                ForEach(MacLinkMode.allCases) { mode in
                    ModeSwitchRow(
                        mode: mode,
                        isActive: vm.activeMode == mode && mode != .stock,
                        isBusy: vm.busyMode == mode,
                        isDisabled: vm.isBusy || vm.isModeBlocked(mode),
                        blockReason: vm.blockReason(mode),
                        action: { vm.activateMode(mode) }
                    )
                }
            }

            // Egress NAT Picker for Mode 1
            HStack(spacing: 8) {
                Text("Mode 1 NAT")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Picker("Egress NAT", selection: $vm.egressMode) {
                    Text("Auto (WARP/en0)").tag("auto")
                    Text("Direct (en0)").tag("direct")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                .disabled(vm.isBusy)
            }

            Divider()

            // Live Addresses & Copy Buttons
            VStack(spacing: 5) {
                InfoRow(
                    label: "AWDL IPv6",
                    value: vm.awdlIpv6.isEmpty ? "Unavailable" : vm.awdlIpv6,
                    copyId: "awdl",
                    copiedKey: $vm.copiedKey,
                    onCopy: { vm.copy(vm.awdlIpv6, id: "awdl") }
                )
                InfoRow(
                    label: "Mac Wi-Fi IP",
                    value: vm.lanIp.isEmpty ? "Disconnected" : "\(vm.lanIp):8888",
                    copyId: "lan",
                    copiedKey: $vm.copiedKey,
                    onCopy: { vm.copy(vm.lanIp, id: "lan") }
                )
                InfoRow(
                    label: "WG PubKey",
                    value: vm.wgPubKey.isEmpty ? "Missing" : String(vm.wgPubKey.prefix(20)) + "…",
                    copyId: "wgpub",
                    copiedKey: $vm.copiedKey,
                    onCopy: { vm.copy(vm.wgPubKey, id: "wgpub") }
                )
            }

            if !vm.hasPasswordlessSudo && vm.hasWgScript {
                Button(action: { vm.installPasswordlessSudo() }) {
                    Label("Enable Passwordless Toggle (One-Time)", systemImage: "lock.open")
                        .font(.system(size: 11))
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)
                .disabled(vm.isBusy)
            }

            if !vm.lastMessage.isEmpty {
                Text(vm.lastMessage)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(vm.lastMessage.hasPrefix("[ERR]") ? .red : (vm.lastMessage.hasPrefix("[+]") ? .green : .secondary))
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            HStack {
                Button(action: { vm.refresh() }) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Refresh live state")

                Text("@Satyamjha108")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
            }
        }
        .padding(14)
        .onAppear { vm.refresh() }
    }
}

struct ReadinessPill: View {
    let label: String
    let value: String
    let ok: Bool
    let warn: Bool

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(ok ? Color.green : (warn ? Color.orange : Color.secondary.opacity(0.6)))
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
            Spacer(minLength: 2)
            Text(value)
                .font(.system(size: 9.5, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 5).fill(Color.secondary.opacity(0.10)))
    }
}

struct ModeSwitchRow: View {
    let mode: MacLinkMode
    let isActive: Bool
    let isBusy: Bool
    let isDisabled: Bool
    let blockReason: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(isActive ? Color.green.opacity(0.22) : Color.secondary.opacity(0.14))
                        .frame(width: 28, height: 28)
                    if isBusy {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: mode.icon)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(isActive ? Color.green : Color.primary)
                    }
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(mode.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isDisabled ? .secondary : .primary)
                    Text(blockReason.isEmpty ? mode.subtitle : blockReason)
                        .font(.system(size: 10))
                        .foregroundStyle(blockReason.isEmpty ? Color.secondary : Color.orange)
                        .lineLimit(1)
                }
                Spacer()
                if isActive {
                    Text("ON")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.green.opacity(0.16)))
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(isActive ? Color.green.opacity(0.08) : Color.secondary.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .stroke(isActive ? Color.green.opacity(0.45) : Color.secondary.opacity(0.15), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }
}

struct InfoRow: View {
    let label: String
    let value: String
    let copyId: String
    @Binding var copiedKey: String?
    let onCopy: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 10.5, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.middle)
            if !value.isEmpty && value != "Unavailable" && value != "Disconnected" && value != "Missing" {
                Button(action: onCopy) {
                    Image(systemName: copiedKey == copyId ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 9.5))
                        .foregroundStyle(copiedKey == copyId ? .green : .secondary)
                }
                .buttonStyle(.borderless)
                .help("Copy \(label)")
            }
        }
    }
}

final class BridgeViewModel: ObservableObject {
    static let shared = BridgeViewModel()

    @Published var activeMode: MacLinkMode = .stock
    @Published var busyMode: MacLinkMode?
    @Published var isWgRunning = false
    @Published var isProxyRunning = false
    @Published var hasWgScript = false
    @Published var hasPasswordlessSudo = false
    @Published var adbConnected = false
    @Published var adbModel = ""
    @Published var awdlIpv6 = ""
    @Published var lanIp = ""
    @Published var wgPubKey = ""
    @Published var airDropMode = "Unknown"
    @Published var egressIface = ""
    @Published var egressMode = "auto"
    @Published var lastMessage = ""
    @Published var copiedKey: String?

    var isBusy: Bool { busyMode != nil }
    var isAnyActive: Bool { activeMode != .stock }
    var isAirDropEveryone: Bool {
        airDropMode.localizedCaseInsensitiveContains("Everyone")
    }
    var menuIconName: String {
        switch activeMode {
        case .awdl: return "wifi.circle.fill"
        case .lan: return "network"
        case .usbShare, .usbReceive: return "cable.connector"
        case .stock: return "wifi.circle"
        }
    }
    var activeBadgeText: String {
        switch activeMode {
        case .awdl: return "AWDL ON"
        case .lan: return "LAN ON"
        case .usbShare: return "USB OUT"
        case .usbReceive: return "USB IN"
        case .stock: return "IDLE"
        }
    }

    func isModeBlocked(_ mode: MacLinkMode) -> Bool {
        switch mode {
        case .usbShare, .usbReceive:
            return !adbConnected
        case .awdl:
            return !hasWgScript
        case .lan, .stock:
            return false
        }
    }

    func blockReason(_ mode: MacLinkMode) -> String {
        switch mode {
        case .usbShare, .usbReceive:
            return adbConnected ? "" : "Plug in USB phone (ADB)"
        case .awdl:
            return hasWgScript ? "" : "wifi-bridge-wg missing"
        case .lan, .stock:
            return ""
        }
    }

    // Serial queue guarantees zero overlapping mode switches
    private let opsQueue = DispatchQueue(label: "me.satyamkumar.maclink.ops", qos: .userInitiated)
    private let home = FileManager.default.homeDirectoryForCurrentUser.path
    private var wgScript: String { "\(home)/.local/bin/wifi-bridge-wg" }
    private var proxyScript: String { "\(home)/.local/bin/wifi-bridge" }
    private var pubKeyPath: String { "\(home)/.local/share/wifi-bridge/wg/mac.pub" }
    private var sudoersPath: String { "/etc/sudoers.d/maclink-wg" }
    private var adbBin: String {
        let candidates = [
            "/opt/homebrew/bin/adb",
            "\(home)/Library/Android/sdk/platform-tools/adb",
            "/usr/local/bin/adb",
        ]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) } ?? "/opt/homebrew/bin/adb"
    }
    private var timer: Timer?

    init() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { [weak self] _ in
            guard let self = self, !self.isBusy else { return }
            self.refresh()
        }
    }

    deinit {
        timer?.invalidate()
    }

    func refresh() {
        let wgPath = wgScript
        let pubPath = pubKeyPath
        let sPath = sudoersPath
        let adb = adbBin

        DispatchQueue.global(qos: .utility).async { [weak self] in
            let wgExists = FileManager.default.isExecutableFile(atPath: wgPath)
            let relayUp = Self.runShell("/usr/bin/pgrep -f 'awdl_udp_relay 51820' >/dev/null 2>&1").code == 0
            let proxyUp = Self.runShell("/usr/bin/pgrep -f 'mac_wifi_bridge' >/dev/null 2>&1").code == 0
            let awdl = Self.runShell("/sbin/ifconfig awdl0 2>/dev/null | /usr/bin/awk '/inet6 fe80/{print $2; exit}' | /usr/bin/cut -d% -f1").out
            let lan = Self.runShell("/usr/sbin/ipconfig getifaddr en0 2>/dev/null || true").out
            let airDrop = Self.runShell("/usr/bin/defaults read com.apple.sharingd DiscoverableMode 2>/dev/null || echo Off").out
            let egress = Self.runShell("/sbin/route -n get 8.8.8.8 2>/dev/null | /usr/bin/awk '/interface:/{print $2; exit}'").out
            let pub = (try? String(contentsOfFile: pubPath, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let sudoOk = FileManager.default.fileExists(atPath: sPath)
                || Self.runProcess("/usr/bin/sudo", args: ["-n", "-l", wgPath], timeout: 3).code == 0

            // Detect attached Android phone via absolute ADB path
            let adbRes = Self.runProcess(adb, args: ["devices", "-l"], timeout: 4)
            let deviceLine = adbRes.out.components(separatedBy: "\n").first { $0.contains("\tdevice") || $0.contains(" device ") }
            let connected = deviceLine != nil
            var model = ""
            if let line = deviceLine, let r = line.range(of: "device:") {
                model = String(line[r.upperBound...]).components(separatedBy: " ").first ?? ""
            }

            var detected: MacLinkMode = .stock
            if relayUp {
                detected = .awdl
            } else if connected {
                let rev = Self.runProcess(adb, args: ["reverse", "--list"], timeout: 3).out
                let usbCfg = Self.runProcess(adb, args: ["shell", "getprop", "sys.usb.config"], timeout: 3).out
                let pxy = Self.runProcess(adb, args: ["shell", "settings", "get", "global", "http_proxy"], timeout: 3).out
                if usbCfg.contains("rndis") || usbCfg.contains("ncm") {
                    detected = .usbShare
                } else if rev.contains("tcp:8888") && pxy.hasPrefix("127.0.0.1:") {
                    detected = .usbReceive
                } else if proxyUp && !pxy.isEmpty && pxy != "null" && pxy != ":0" {
                    detected = .lan
                }
            } else if proxyUp {
                detected = .lan
            }

            DispatchQueue.main.async {
                guard let self = self else { return }
                self.hasWgScript = wgExists
                self.isWgRunning = relayUp
                self.isProxyRunning = proxyUp
                self.awdlIpv6 = awdl
                self.lanIp = lan
                self.wgPubKey = pub
                self.airDropMode = airDrop.isEmpty ? "Off" : airDrop
                self.egressIface = egress
                self.hasPasswordlessSudo = sudoOk
                self.adbConnected = connected
                self.adbModel = model
                if !self.isBusy {
                    self.activeMode = detected
                }
            }
        }
    }

    func activateMode(_ mode: MacLinkMode) {
        if isBusy { return }
        // Tapping the already-active mode toggles safely back to Stock Wi-Fi!
        let target: MacLinkMode = (mode == activeMode && mode != .stock) ? .stock : mode
        busyMode = target
        lastMessage = "Switching to \(target.title)…"

        let wgPath = wgScript
        let pScript = proxyScript
        let adb = adbBin
        let natMode = (egressMode == "direct") ? "direct" : "auto"
        let liveAwdl = awdlIpv6
        let liveLan = lanIp
        let pub = wgPubKey
        let phoneOk = adbConnected
        let airDropOk = isAirDropEveryone

        opsQueue.async { [weak self] in
            var msg = ""

            switch target {
            case .awdl:
                if !airDropOk {
                    msg = "[ERR] Set Mac AirDrop to Everyone (10m) first, then retry Mode 1."
                    break
                }
                // Tear down conflicting adb reverse
                if phoneOk {
                    _ = Self.runProcess(adb, args: ["reverse", "--remove-all"], timeout: 4)
                }
                // Use exact scoped sudoers arguments so passwordless sudo matches!
                var wgRes = Self.runProcess("/usr/bin/sudo", args: ["-n", wgPath, "start", natMode], timeout: 22)
                if wgRes.code != 0 {
                    wgRes = Self.runAdminShell("\"\(wgPath)\" start \(natMode)")
                }
                if wgRes.code != 0 {
                    msg = "[ERR] Mac WG failed: \(wgRes.out.prefix(120))"
                    break
                }
                // Re-read fresh rotated awdl0 IPv6 after WG start
                let freshAwdl = Self.runShell("/sbin/ifconfig awdl0 2>/dev/null | /usr/bin/awk '/inet6 fe80/{print $2; exit}' | /usr/bin/cut -d% -f1").out
                let v6 = freshAwdl.isEmpty ? liveAwdl : freshAwdl
                if !v6.isEmpty && Self.isValidIPv6(v6) {
                    DispatchQueue.main.async {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(v6, forType: .string)
                    }
                }
                if phoneOk && Self.isValidIPv6(v6) && Self.isValidPubKey(pub) {
                    let phCmd = "/data/local/tmp/awdl_start_redmi.sh 149 \(v6) && /data/local/tmp/wg_start_redmi.sh auto \(pub) 1240"
                    let phRes = Self.runProcess(adb, args: ["shell", "su", "-c", phCmd], timeout: 25)
                    if phRes.code == 0 {
                        msg = "[+] Mode 1 LIVE (Mac + Phone WG0)! IPv6 copied."
                    } else {
                        msg = "[ERR] Mac WG ON, phone failed: \(phRes.out.prefix(110))"
                    }
                } else {
                    msg = "[+] Mac WG active (\(natMode)). Live AWDL IPv6 copied!"
                }

            case .lan:
                Self.stopWgQuiet(wgPath: wgPath)
                let pRes = Self.runProcess(pScript, args: ["start"], timeout: 8)
                guard pRes.code == 0 || Self.runShell("/usr/bin/pgrep -f 'mac_wifi_bridge' >/dev/null 2>&1").code == 0 else {
                    msg = "[ERR] Failed to start wifi-bridge proxy."
                    break
                }
                let ip = Self.runShell("/usr/sbin/ipconfig getifaddr en0 2>/dev/null || true").out
                let targetIp = ip.isEmpty ? liveLan : ip
                if phoneOk && Self.isValidIPv4(targetIp) {
                    let phCmd = "svc wifi enable; settings put global http_proxy \(targetIp):8888; settings put global captive_portal_mode 0; am broadcast -a android.intent.action.PROXY_CHANGE >/dev/null 2>&1 || true"
                    let phRes = Self.runProcess(adb, args: ["shell", "su", "-c", phCmd], timeout: 10)
                    msg = phRes.code == 0
                        ? "[+] Mode 2 LIVE -> \(targetIp):8888 set on phone!"
                        : "[+] Proxy ON (\(targetIp):8888). Set on phone manually."
                } else {
                    msg = "[+] Proxy ON at \(targetIp):8888"
                }

            case .usbShare:
                guard phoneOk else {
                    msg = "[ERR] Plug in USB phone with Debugging enabled."
                    break
                }
                Self.stopWgQuiet(wgPath: wgPath)
                _ = Self.runProcess(adb, args: ["reverse", "--remove-all"], timeout: 4)
                let phCmd = "settings delete global http_proxy 2>/dev/null || true; settings put global http_proxy :0 2>/dev/null || true; svc usb setFunctions rndis 2>&1 || svc usb setFunctions ncm 2>&1"
                let phRes = Self.runProcess(adb, args: ["shell", "su", "-c", phCmd], timeout: 12)
                msg = phRes.code == 0
                    ? "[+] Mode 3 LIVE: Phone sharing internet to Mac via USB!"
                    : "[ERR] USB share failed: \(phRes.out.prefix(120))"

            case .usbReceive:
                guard phoneOk else {
                    msg = "[ERR] Plug in USB phone with Debugging enabled."
                    break
                }
                Self.stopWgQuiet(wgPath: wgPath)
                let uRes = Self.runProcess(pScript, args: ["usb"], timeout: 10)
                if uRes.code != 0 {
                    msg = "[ERR] wifi-bridge usb failed: \(uRes.out.prefix(110))"
                    break
                }
                let phCmd = "killall owl 2>/dev/null || true; settings put global http_proxy 127.0.0.1:8888; settings put global captive_portal_mode 0; am broadcast -a android.intent.action.PROXY_CHANGE >/dev/null 2>&1 || true"
                let phRes = Self.runProcess(adb, args: ["shell", "su", "-c", phCmd], timeout: 10)
                msg = phRes.code == 0
                    ? "[+] Mode 4 LIVE: Mac internet -> Phone (127.0.0.1:8888)!"
                    : "[ERR] Reverse tunnel ON, proxy failed: \(phRes.out.prefix(100))"

            case .stock:
                Self.stopWgQuiet(wgPath: wgPath)
                if phoneOk {
                    _ = Self.runProcess(adb, args: ["reverse", "--remove-all"], timeout: 4)
                    let phCmd = "if [ -x /data/local/tmp/wg_stop_redmi.sh ]; then /data/local/tmp/wg_stop_redmi.sh >/dev/null 2>&1 || true; fi; if [ -x /data/local/tmp/awdl_stop_redmi.sh ]; then /data/local/tmp/awdl_stop_redmi.sh >/dev/null 2>&1 || true; fi; killall owl 2>/dev/null || true; settings put global http_proxy :0 2>/dev/null || true; settings delete global http_proxy 2>/dev/null || true; settings delete global global_http_proxy_host 2>/dev/null || true; settings delete global global_http_proxy_port 2>/dev/null || true; settings put global captive_portal_mode 1 2>/dev/null || true; svc wifi enable 2>/dev/null || true"
                    _ = Self.runProcess(adb, args: ["shell", "su", "-c", phCmd], timeout: 18)
                    msg = "[+] Restored Mac + Phone to Normal Wi-Fi."
                } else {
                    msg = "[+] Stopped Mac WireGuard & tunnels."
                }
            }

            DispatchQueue.main.async {
                guard let self = self else { return }
                self.busyMode = nil
                self.lastMessage = msg
                self.refresh()
            }
        }
    }

    func installPasswordlessSudo() {
        guard !isBusy else { return }
        busyMode = .stock
        lastMessage = "Requesting admin approval once…"
        let user = NSUserName()
        let scriptPath = wgScript
        let ruleLine = "\(user) ALL=(root) NOPASSWD: \(scriptPath) start, \(scriptPath) start auto, \(scriptPath) start direct, \(scriptPath) stop, \(scriptPath) status"
        let shellCmd = """
        cat <<'MACLINK_EOF' > /tmp/maclink-wg.sudoers
        \(ruleLine)
        MACLINK_EOF
        /usr/sbin/visudo -cf /tmp/maclink-wg.sudoers && /usr/bin/install -m 0440 -o root -g wheel /tmp/maclink-wg.sudoers /etc/sudoers.d/maclink-wg && /bin/rm -f /tmp/maclink-wg.sudoers
        """
        opsQueue.async { [weak self] in
            let res = Self.runAdminShell(shellCmd)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.busyMode = nil
                if res.code == 0 {
                    self.hasPasswordlessSudo = true
                    self.lastMessage = "[+] Passwordless toggle enabled!"
                } else {
                    self.lastMessage = "[ERR] \(res.out.prefix(140))"
                }
                self.refresh()
            }
        }
    }

    func openAirDropSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.AirDrop-Handoff-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    func copy(_ text: String, id: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        copiedKey = id
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            if self?.copiedKey == id { self?.copiedKey = nil }
        }
    }

    // Strict input allowlist validators (prevents shell injection)
    private static func isValidIPv4(_ s: String) -> Bool {
        let parts = s.split(separator: ".")
        guard parts.count == 4 else { return false }
        return parts.allSatisfy { if let n = Int($0), n >= 0 && n <= 255 { return true }; return false }
    }

    private static func isValidIPv6(_ s: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "0123456789abcdefABCDEF:.")
        return !s.isEmpty && s.count <= 45 && s.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func isValidPubKey(_ s: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=")
        return s.count == 44 && s.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func stopWgQuiet(wgPath: String) {
        if runShell("/usr/bin/pgrep -f 'awdl_udp_relay 51820' >/dev/null 2>&1").code == 0 {
            _ = runProcess("/usr/bin/sudo", args: ["-n", wgPath, "stop"], timeout: 10)
        }
    }

    private static func runAdminShell(_ shellCmd: String) -> (code: Int32, out: String) {
        let escaped = shellCmd
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
        return runProcess("/usr/bin/osascript", args: ["-e", "do shell script \"\(escaped)\" with administrator privileges"], timeout: 60)
    }

    // Async pipe drain + hard timeout (prevents deadlocks & hung UI)
    private static func runProcess(_ executable: String, args: [String], timeout: TimeInterval = 10) -> (code: Int32, out: String) {
        guard FileManager.default.isExecutableFile(atPath: executable) else {
            return (-1, "Binary not found: \(executable)")
        }
        let p = Process()
        let pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: executable)
        p.arguments = args
        p.standardOutput = pipe
        p.standardError = pipe

        var outputData = Data()
        let dataQueue = DispatchQueue(label: "me.satyamkumar.maclink.pipe")
        let readGroup = DispatchGroup()
        readGroup.enter()
        pipe.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                readGroup.leave()
            } else {
                dataQueue.sync { outputData.append(chunk) }
            }
        }

        let sem = DispatchSemaphore(value: 0)
        p.terminationHandler = { _ in sem.signal() }

        do {
            try p.run()
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            return (-1, error.localizedDescription)
        }

        let waitResult = sem.wait(timeout: .now() + timeout)
        if waitResult == .timedOut {
            p.terminate()
            _ = sem.wait(timeout: .now() + 1.0)
            pipe.fileHandleForReading.readabilityHandler = nil
            return (-2, "Command timed out after \(Int(timeout))s")
        }

        _ = readGroup.wait(timeout: .now() + 1.0)
        pipe.fileHandleForReading.readabilityHandler = nil
        let str = dataQueue.sync {
            String(data: outputData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }
        return (p.terminationStatus, str)
    }

    private static func runShell(_ cmd: String) -> (code: Int32, out: String) {
        return runProcess("/bin/zsh", args: ["-c", cmd], timeout: 6)
    }
}
