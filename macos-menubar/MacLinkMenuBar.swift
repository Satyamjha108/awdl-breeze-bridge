import AppKit
import SwiftUI

@main
struct MacLinkMenuBarApp: App {
    @ObservedObject private var vm = BridgeViewModel.shared

    var body: some Scene {
        MenuBarExtra {
            MenuContentView(vm: vm)
                .frame(width: 320)
        } label: {
            Image(systemName: vm.isWgRunning ? "wifi.circle.fill" : "wifi.circle")
                .symbolRenderingMode(.hierarchical)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuContentView: View {
    @ObservedObject var vm: BridgeViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("MacLink Hotspot")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Direct 5 GHz AWDL • WireGuard")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(vm.isWgRunning ? "ACTIVE" : "STOPPED")
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule().fill(vm.isWgRunning ? Color.green.opacity(0.18) : Color.secondary.opacity(0.15))
                    )
                    .foregroundStyle(vm.isWgRunning ? Color.green : Color.secondary)
            }

            // Master Toggle Button
            Button(action: { vm.toggleWireGuard() }) {
                HStack(spacing: 8) {
                    if vm.isBusy {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: vm.isWgRunning ? "stop.circle.fill" : "play.circle.fill")
                            .font(.system(size: 15))
                    }
                    Text(vm.isWgRunning ? "Stop WireGuard Hotspot" : "Start WireGuard Hotspot")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(vm.isWgRunning ? .red : .accentColor)
            .disabled(vm.isBusy || !vm.hasWgScript)

            // Egress Mode Picker
            Picker("Egress NAT", selection: $vm.egressMode) {
                Text("Auto (WARP/en0)").tag("auto")
                Text("Direct (en0)").tag("direct")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .disabled(vm.isBusy)

            Divider()

            // AirDrop Warning / Status
            HStack {
                Image(systemName: vm.isAirDropEveryone ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(vm.isAirDropEveryone ? .green : .orange)
                Text(vm.isAirDropEveryone ? "AirDrop: Everyone" : "AirDrop: \(vm.airDropMode)")
                    .font(.system(size: 12))
                Spacer()
                if !vm.isAirDropEveryone {
                    Button("Open") { vm.openAirDropSettings() }
                        .controlSize(.small)
                }
            }

            // Info Rows
            VStack(spacing: 6) {
                InfoRow(
                    label: "AWDL IPv6",
                    value: vm.awdlIpv6.isEmpty ? "Unavailable" : vm.awdlIpv6,
                    copyId: "awdl",
                    copiedKey: $vm.copiedKey,
                    onCopy: { vm.copy(vm.awdlIpv6, id: "awdl") }
                )
                InfoRow(
                    label: "Mac Wi-Fi IP",
                    value: vm.lanIp.isEmpty ? "Disconnected" : vm.lanIp,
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
                HStack {
                    Text("Egress Route")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(vm.egressIface.isEmpty ? "—" : vm.egressIface)
                        .font(.system(size: 11, design: .monospaced))
                }
                HStack {
                    Text("HTTP Proxy (8888)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(vm.isProxyRunning ? "Stop" : "Start") {
                        vm.toggleHttpProxy()
                    }
                    .controlSize(.mini)
                }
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
                    .foregroundStyle(vm.lastMessage.hasPrefix("[ERR]") ? .red : .secondary)
                    .lineLimit(3)
            }

            Divider()

            HStack {
                Button(action: { vm.refresh() }) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Refresh status")

                Text("v1.0 • @Satyamjha108")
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

struct InfoRow: View {
    let label: String
    let value: String
    let copyId: String
    @Binding var copiedKey: String?
    let onCopy: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 11, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.middle)
            if !value.isEmpty && value != "Unavailable" && value != "Disconnected" && value != "Missing" {
                Button(action: onCopy) {
                    Image(systemName: copiedKey == copyId ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 10))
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

    @Published var isWgRunning = false
    @Published var isProxyRunning = false
    @Published var isBusy = false
    @Published var hasWgScript = false
    @Published var hasPasswordlessSudo = false
    @Published var awdlIpv6 = ""
    @Published var lanIp = ""
    @Published var wgPubKey = ""
    @Published var airDropMode = "Unknown"
    @Published var egressIface = ""
    @Published var egressMode = "auto"
    @Published var lastMessage = ""
    @Published var copiedKey: String?

    var isAirDropEveryone: Bool {
        airDropMode.localizedCaseInsensitiveContains("Everyone")
    }

    private let home = FileManager.default.homeDirectoryForCurrentUser.path
    private var wgScript: String { "\(home)/.local/bin/wifi-bridge-wg" }
    private var proxyScript: String { "\(home)/.local/bin/wifi-bridge" }
    private var pubKeyPath: String { "\(home)/.local/share/wifi-bridge/wg/mac.pub" }
    private var sudoersPath: String { "/etc/sudoers.d/maclink-wg" }
    private var timer: Timer?

    init() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    deinit {
        timer?.invalidate()
    }

    func refresh() {
        let wgPath = wgScript
        let pubPath = pubKeyPath
        let sPath = sudoersPath
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let wgExists = FileManager.default.isExecutableFile(atPath: wgPath)
            let relayUp = Self.runShell("pgrep -f 'awdl_udp_relay 51820' >/dev/null 2>&1").code == 0
            let proxyUp = Self.runShell("pgrep -f 'mac_wifi_bridge' >/dev/null 2>&1").code == 0
            let awdl = Self.runShell("ifconfig awdl0 2>/dev/null | awk '/inet6 fe80/{print $2; exit}' | cut -d% -f1").out
            let lan = Self.runShell("ipconfig getifaddr en0 2>/dev/null || true").out
            let airDrop = Self.runShell("defaults read com.apple.sharingd DiscoverableMode 2>/dev/null || echo Unknown").out
            let egress = Self.runShell("route -n get 8.8.8.8 2>/dev/null | awk '/interface:/{print $2; exit}'").out
            let pub = (try? String(contentsOfFile: pubPath, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let sudoOk = FileManager.default.fileExists(atPath: sPath)
                || Self.runShell("sudo -n -l '\(wgPath)' >/dev/null 2>&1").code == 0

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
            }
        }
    }

    func toggleWireGuard() {
        let action = isWgRunning ? "stop" : "start \(egressMode)"
        isBusy = true
        lastMessage = isWgRunning ? "Stopping WireGuard…" : "Starting WireGuard (\(egressMode))…"
        let cmd = "\"\(wgScript)\" \(action)"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            // Prefer passwordless sudo if configured; otherwise show native macOS admin prompt
            var res = Self.runProcess("/usr/bin/sudo", args: ["-n", self?.wgScript ?? ""] + action.split(separator: " ").map(String.init))
            if res.code != 0 {
                res = Self.runAdminShell(cmd)
            }
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isBusy = false
                if res.code == 0 {
                    self.lastMessage = self.isWgRunning ? "Stopped WireGuard & NAT." : "WireGuard active!"
                } else {
                    self.lastMessage = "[ERR] \(res.out.prefix(160))"
                }
                self.refresh()
            }
        }
    }

    func toggleHttpProxy() {
        let sub = isProxyRunning ? "stop" : "start"
        let p = proxyScript
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = Self.runProcess(p, args: [sub])
            DispatchQueue.main.async { self?.refresh() }
        }
    }

    func installPasswordlessSudo() {
        isBusy = true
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
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let res = Self.runAdminShell(shellCmd)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isBusy = false
                if res.code == 0 {
                    self.hasPasswordlessSudo = true
                    self.lastMessage = "Passwordless toggle enabled!"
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

    private static func runAdminShell(_ shellCmd: String) -> (code: Int32, out: String) {
        let escaped = shellCmd
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
        return runProcess("/usr/bin/osascript", args: ["-e", "do shell script \"\(escaped)\" with administrator privileges"])
    }

    private static func runProcess(_ executable: String, args: [String]) -> (code: Int32, out: String) {
        let p = Process()
        let pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: executable)
        p.arguments = args
        p.standardOutput = pipe
        p.standardError = pipe
        do {
            try p.run()
            p.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let str = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return (p.terminationStatus, str)
        } catch {
            return (-1, error.localizedDescription)
        }
    }

    private static func runShell(_ cmd: String) -> (code: Int32, out: String) {
        return runProcess("/bin/zsh", args: ["-c", cmd])
    }
}
