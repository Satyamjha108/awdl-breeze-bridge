import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            if let window = NSApp.windows.first(where: { $0.canBecomeMain }) {
                window.makeKeyAndOrderFront(nil)
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            for window in sender.windows where window.canBecomeMain {
                window.makeKeyAndOrderFront(nil)
            }
        }
        sender.activate(ignoringOtherApps: true)
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
}

@main
struct MacLinkApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var vm = BridgeViewModel.shared

    var body: some Scene {
        WindowGroup("MacLink Hotspot") {
            MacLinkRootView(vm: vm, compactPopover: false)
                .frame(minWidth: 380, idealWidth: 396, maxWidth: 440, minHeight: 610, idealHeight: 670)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 396, height: 670)

        MenuBarExtra {
            MacLinkRootView(vm: vm, compactPopover: true)
                .frame(width: 364)
        } label: {
            Image(systemName: vm.menuIconName)
                .symbolRenderingMode(.hierarchical)
        }
        .menuBarExtraStyle(.window)
    }
}

enum MacLinkTab: String, CaseIterable, Identifiable {
    case controls = "Controls"
    case admin = "Admin / Dev"

    var id: String { rawValue }
}

enum MacLinkMode: String, CaseIterable, Identifiable {
    case stock = "stock"
    case awdl = "awdl"
    case lan = "lan"
    case usbShare = "usb_share"
    case usbReceive = "usb_receive"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stock: return "Normal Wi-Fi (Default)"
        case .awdl: return "1. Direct AWDL Hotspot"
        case .lan: return "2. Same-Wi-Fi Bridge"
        case .usbShare: return "3. USB Share -> Mac"
        case .usbReceive: return "4. USB Receive <- Mac"
        }
    }

    var subtitle: String {
        switch self {
        case .stock: return "Clean stock Wi-Fi & untouched 5G data"
        case .awdl: return "5 GHz AirDrop + WireGuard + owl"
        case .lan: return "LAN Proxy :8888 (same Wi-Fi)"
        case .usbShare: return "Phone 5G/Wi-Fi -> Mac over USB"
        case .usbReceive: return "Mac internet -> Phone (adb reverse)"
        }
    }

    var icon: String {
        switch self {
        case .stock: return "wifi"
        case .awdl: return "dot.radiowaves.left.and.right"
        case .lan: return "network"
        case .usbShare: return "iphone.and.arrow.forward"
        case .usbReceive: return "laptopcomputer.and.arrow.down"
        }
    }
}

struct MacLinkRootView: View {
    @ObservedObject var vm: BridgeViewModel
    let compactPopover: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            // Header
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("MacLink Hotspot")
                        .font(.system(size: compactPopover ? 14 : 16, weight: .bold))
                    Text("v3.0 • Native 5-Mode Bridge")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(vm.activeBadgeText)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(
                        RoundedRectangle(cornerRadius: 5)
                            .fill(vm.badgeColor.opacity(0.18))
                    )
                    .foregroundStyle(vm.badgeColor)
            }

            // Segmented Tab Switcher
            Picker("View", selection: $vm.selectedTab) {
                ForEach(MacLinkTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if vm.selectedTab == .admin {
                AdminDeveloperPanel(compactPopover: compactPopover)
            } else {
                ControlsPanel(vm: vm)
            }

            Divider()

            HStack(spacing: 8) {
                Button(action: { vm.refresh() }) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Refresh live state")

                Text("Satyam Kumar (@Satyamjha108)")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)

                Spacer()

                if compactPopover {
                    Button("Open Window") {
                        NSApp.activate(ignoringOtherApps: true)
                        if let win = NSApp.windows.first(where: { $0.canBecomeMain && $0.title == "MacLink Hotspot" }) {
                            win.makeKeyAndOrderFront(nil)
                        }
                    }
                    .buttonStyle(.borderless)
                    .font(.system(size: 10.5))
                }

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
            }
        }
        .padding(compactPopover ? 14 : 16)
        .onAppear { vm.refresh() }
    }
}

struct ControlsPanel: View {
    @ObservedObject var vm: BridgeViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Live Readiness Strip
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
                        label: "Phone Proxy",
                        value: !vm.adbConnected ? "No Phone" : (vm.phoneProxyDirty ? "Stuck" : "Clean"),
                        ok: vm.adbConnected && !vm.phoneProxyDirty,
                        warn: vm.adbConnected && vm.phoneProxyDirty
                    )
                    ReadinessPill(
                        label: "Sudo",
                        value: vm.hasPasswordlessSudo ? "No Prompt" : "Prompt",
                        ok: vm.hasPasswordlessSudo,
                        warn: !vm.hasPasswordlessSudo
                    )
                }
            }

            if vm.adbConnected && vm.phoneProxyDirty && vm.activeMode == .stock {
                Button(action: { vm.healPhoneMobileData() }) {
                    HStack {
                        Image(systemName: "bandage.fill")
                        Text("Heal Stuck Phone Mobile Data (\(vm.phoneProxySummary))")
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .controlSize(.small)
                .disabled(vm.isBusy)
            }

            if !vm.isAirDropEveryone {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10.5))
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

            // 5 One-Click Mode Switches (Normal Wi-Fi first & default)
            VStack(spacing: 6) {
                ForEach(MacLinkMode.allCases) { mode in
                    ModeSwitchRow(
                        mode: mode,
                        isActive: vm.activeMode == mode,
                        isBusy: vm.busyMode == mode,
                        isDisabled: vm.isBusy || vm.isModeBlocked(mode),
                        blockReason: vm.blockReason(mode),
                        action: { vm.activateMode(mode) }
                    )
                }
            }

            // Action Row: Heal Phone Data + Mode 1 Egress NAT
            HStack(spacing: 8) {
                Text("Mode 1 NAT")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Picker("Egress NAT", selection: $vm.egressMode) {
                    Text("Auto (WARP)").tag("auto")
                    Text("Direct (en0)").tag("direct")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                .disabled(vm.isBusy)
            }

            HStack(spacing: 8) {
                Button(action: { vm.healPhoneMobileData() }) {
                    Label("Heal Phone Data", systemImage: "cross.case")
                        .font(.system(size: 11, weight: .medium))
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)
                .disabled(vm.isBusy || !vm.adbConnected)

                Button(action: { vm.runQuickPing() }) {
                    Label("Ping Test", systemImage: "speedometer")
                        .font(.system(size: 11, weight: .medium))
                        .frame(maxWidth: .infinity)
                }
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
        }
    }
}

struct AdminDeveloperPanel: View {
    let compactPopover: Bool

    private var portraitImage: NSImage? {
        if let url = Bundle.main.url(forResource: "satyam-portrait", withExtension: "jpg") {
            return NSImage(contentsOf: url)
        }
        return nil
    }

    private func openURL(_ urlString: String) {
        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            if let img = portraitImage {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: compactPopover ? 92 : 108, height: compactPopover ? 92 : 108)
                    .clipShape(Circle())
                    .overlay(
                        Circle().stroke(Color(red: 0.784, green: 0.427, blue: 0.231), lineWidth: 2)
                    )
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 3) {
                Text("Satyam Kumar")
                    .font(.system(size: 18, weight: .bold))
                Text("Developer & Maintainer • @Satyamjha108")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Color(red: 0.784, green: 0.427, blue: 0.231))
                Text("B.Tech AI & ML · Sandip University, Nashik")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Text("Building native macOS & Android utilities, local-first AI tools, and open-source networking systems.")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)

            Button(action: { openURL("https://github.com/Satyamjha108") }) {
                Label("Follow on GitHub", systemImage: "star.fill")
                    .font(.system(size: 12.5, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.784, green: 0.427, blue: 0.231))

            VStack(spacing: 6) {
                AdminLinkRow(icon: "globe", title: "Portfolio", value: "satyamkumar.me") {
                    openURL("https://satyamkumar.me/")
                }
                AdminLinkRow(icon: "briefcase", title: "LinkedIn", value: "in/satyamkumarjhha") {
                    openURL("https://linkedin.com/in/satyamkumarjhha")
                }
                AdminLinkRow(icon: "at", title: "X (Twitter)", value: "@Satyam_jhha") {
                    openURL("https://x.com/Satyam_jhha")
                }
                AdminLinkRow(icon: "envelope", title: "Email", value: "Satyamjha8424@gmail.com") {
                    openURL("mailto:Satyamjha8424@gmail.com")
                }
                AdminLinkRow(icon: "chevron.left.forwardslash.chevron.right", title: "Source Repo", value: "maclink-hotspot") {
                    openURL("https://github.com/Satyamjha108/maclink-hotspot")
                }
            }

            if !compactPopover {
                Spacer(minLength: 4)
            }
        }
        .padding(.vertical, 8)
    }
}

struct AdminLinkRow: View {
    let icon: String
    let title: String
    let value: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(red: 0.784, green: 0.427, blue: 0.231))
                    .frame(width: 18)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(value)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color.secondary.opacity(0.10)))
        }
        .buttonStyle(.plain)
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
                .foregroundStyle(warn ? Color.orange : Color.primary)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 5).fill(warn ? Color.orange.opacity(0.12) : Color.secondary.opacity(0.10)))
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
                    Text(mode == .stock ? "NORMAL" : "ON")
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

    @Published var selectedTab: MacLinkTab = .controls
    @Published var activeMode: MacLinkMode = .stock
    @Published var busyMode: MacLinkMode?
    @Published var isWgRunning = false
    @Published var isProxyRunning = false
    @Published var hasWgScript = false
    @Published var hasPasswordlessSudo = false
    @Published var adbConnected = false
    @Published var adbModel = ""
    @Published var phoneProxyDirty = false
    @Published var phoneProxySummary = ""
    @Published var awdlIpv6 = ""
    @Published var lanIp = ""
    @Published var wgPubKey = ""
    @Published var airDropMode = "Unknown"
    @Published var egressIface = ""
    @Published var egressMode = "auto"
    @Published var lastMessage = ""
    @Published var copiedKey: String?

    var isBusy: Bool { busyMode != nil }
    var isAirDropEveryone: Bool {
        airDropMode.localizedCaseInsensitiveContains("Everyone")
    }
    var badgeColor: Color {
        switch activeMode {
        case .stock: return phoneProxyDirty ? .orange : .green
        case .awdl, .lan, .usbShare, .usbReceive: return .green
        }
    }
    var menuIconName: String {
        switch activeMode {
        case .awdl: return "wifi.circle.fill"
        case .lan: return "network"
        case .usbShare, .usbReceive: return "cable.connector"
        case .stock: return "wifi"
        }
    }
    var activeBadgeText: String {
        switch activeMode {
        case .awdl: return "AWDL ON"
        case .lan: return "LAN ON"
        case .usbShare: return "USB OUT"
        case .usbReceive: return "USB IN"
        case .stock: return phoneProxyDirty ? "PROXY STUCK" : "NORMAL WI-FI"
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
    private var lanModeRequested = false

    init() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self = self, !self.isBusy else { return }
            self.refresh()
        }
    }

    deinit {
        timer?.invalidate()
    }

    private static func isDirtySetting(_ value: String) -> Bool {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return !v.isEmpty && v != "null" && v != ":0" && v != "0"
    }

    private static let clearPhoneProxyShell = "settings put global http_proxy :0 2>/dev/null || true; settings delete global http_proxy 2>/dev/null || true; settings delete global global_http_proxy_host 2>/dev/null || true; settings delete global global_http_proxy_port 2>/dev/null || true; settings delete global global_http_proxy_exclusion_list 2>/dev/null || true; settings delete global global_proxy_pac_url 2>/dev/null || true; settings put global captive_portal_mode 1 2>/dev/null || true; am broadcast -a android.intent.action.PROXY_CHANGE >/dev/null 2>&1 || true"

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

            let adbRes = Self.runProcess(adb, args: ["devices", "-l"], timeout: 4)
            let deviceLine = adbRes.out.components(separatedBy: "\n").first { $0.contains("\tdevice") || $0.contains(" device ") }
            let connected = deviceLine != nil
            var model = ""
            if let line = deviceLine, let r = line.range(of: "device:") {
                model = String(line[r.upperBound...]).components(separatedBy: " ").first ?? ""
            }

            // Default ALWAYS to .stock (Normal Wi-Fi) — never fake LAN ON just because LaunchAgent is alive
            var detected: MacLinkMode = .stock
            var pDirty = false
            var pSummary = ""

            if relayUp {
                detected = .awdl
            } else if connected {
                let rev = Self.runProcess(adb, args: ["reverse", "--list"], timeout: 3).out
                let usbCfg = Self.runProcess(adb, args: ["shell", "getprop", "sys.usb.config"], timeout: 3).out
                let pxy = Self.runProcess(adb, args: ["shell", "settings", "get", "global", "http_proxy"], timeout: 3).out
                let gph = Self.runProcess(adb, args: ["shell", "settings", "get", "global", "global_http_proxy_host"], timeout: 3).out
                let gpp = Self.runProcess(adb, args: ["shell", "settings", "get", "global", "global_http_proxy_port"], timeout: 3).out

                pDirty = Self.isDirtySetting(pxy) || Self.isDirtySetting(gph) || Self.isDirtySetting(gpp)
                if Self.isDirtySetting(gph) {
                    pSummary = Self.isDirtySetting(gpp) ? "\(gph):\(gpp)" : gph
                } else if Self.isDirtySetting(pxy) {
                    pSummary = pxy
                }

                if usbCfg.contains("rndis") || usbCfg.contains("ncm") {
                    detected = .usbShare
                } else if rev.contains("tcp:8888") && pxy.hasPrefix("127.0.0.1:") {
                    detected = .usbReceive
                } else if proxyUp && !lan.isEmpty && (pxy == "\(lan):8888" || (gph == lan && gpp == "8888")) {
                    detected = .lan
                }
            } else if proxyUp && self?.lanModeRequested == true {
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
                self.phoneProxyDirty = pDirty
                self.phoneProxySummary = pSummary
                if !self.isBusy {
                    self.activeMode = detected
                }
            }
        }
    }

    func healPhoneMobileData() {
        guard !isBusy, adbConnected else { return }
        busyMode = .stock
        lanModeRequested = false
        lastMessage = "Healing phone mobile data (clearing stuck proxy keys & recycling 5G)…"
        let adb = adbBin
        let wgPath = wgScript

        opsQueue.async { [weak self] in
            Self.stopWgQuiet(wgPath: wgPath)
            _ = Self.runProcess(adb, args: ["reverse", "--remove-all"], timeout: 4)
            let cmd = "if [ -x /data/local/tmp/wg_stop_redmi.sh ]; then /data/local/tmp/wg_stop_redmi.sh >/dev/null 2>&1 || true; fi; killall owl 2>/dev/null || true; ip -6 rule del lookup main pref 50 2>/dev/null || true; ip rule del pref 100 2>/dev/null || true; ip route flush table 100 2>/dev/null || true; \(Self.clearPhoneProxyShell); svc data disable 2>/dev/null || true; sleep 1; svc data enable 2>/dev/null || true"
            let res = Self.runProcess(adb, args: ["shell", "su", "-M", "-c", cmd], timeout: 18)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.busyMode = nil
                self.lastMessage = res.code == 0
                    ? "[+] Phone healed! All proxy keys & stale routes cleared, mobile data recycled."
                    : "[ERR] Heal failed: \(res.out.prefix(120))"
                self.refresh()
            }
        }
    }

    func runQuickPing() {
        guard !isBusy else { return }
        busyMode = activeMode
        lastMessage = "Pinging 1.1.1.1…"
        opsQueue.async { [weak self] in
            let res = Self.runProcess("/sbin/ping", args: ["-c", "2", "-W", "1500", "1.1.1.1"], timeout: 6)
            let summary = res.out.components(separatedBy: "\n").last ?? res.out
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.busyMode = nil
                self.lastMessage = res.code == 0 ? "[+] Mac OK: \(summary)" : "[ERR] Ping failed: \(summary.prefix(120))"
            }
        }
    }

    func activateMode(_ mode: MacLinkMode) {
        if isBusy { return }
        let target: MacLinkMode = (mode == activeMode && mode != .stock) ? .stock : mode
        lanModeRequested = (target == .lan)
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
                if phoneOk {
                    _ = Self.runProcess(adb, args: ["reverse", "--remove-all"], timeout: 4)
                }
                var wgRes = Self.runProcess("/usr/bin/sudo", args: ["-n", wgPath, "start", natMode], timeout: 22)
                if wgRes.code != 0 {
                    wgRes = Self.runAdminShell("\"\(wgPath)\" start \(natMode)")
                }
                if wgRes.code != 0 {
                    msg = "[ERR] Mac WG failed: \(wgRes.out.prefix(120))"
                    break
                }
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
                    let phRes = Self.runProcess(adb, args: ["shell", "su", "-M", "-c", phCmd], timeout: 25)
                    msg = phRes.code == 0
                        ? "[+] Mode 1 LIVE (Mac + Phone WG0)! IPv6 copied."
                        : "[ERR] Mac WG ON, phone failed: \(phRes.out.prefix(110))"
                } else {
                    msg = "[+] Mac WG active (\(natMode)). Live AWDL IPv6 copied!"
                }

            case .lan:
                Self.stopWgQuiet(wgPath: wgPath)
                let alreadyUp = Self.runShell("/usr/bin/pgrep -f 'mac_wifi_bridge' >/dev/null 2>&1").code == 0
                if !alreadyUp {
                    let pRes = Self.runProcess(pScript, args: ["start"], timeout: 15)
                    guard pRes.code == 0 || Self.runShell("/usr/bin/pgrep -f 'mac_wifi_bridge' >/dev/null 2>&1").code == 0 else {
                        msg = "[ERR] Failed to start wifi-bridge proxy."
                        break
                    }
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
                let phCmd = "\(Self.clearPhoneProxyShell); svc usb setFunctions rndis 2>&1 || svc usb setFunctions ncm 2>&1"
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
                    let phCmd = "if [ -x /data/local/tmp/awdl_stop_redmi.sh ]; then /data/local/tmp/awdl_stop_redmi.sh >/dev/null 2>&1 || true; fi; \(Self.clearPhoneProxyShell); svc wifi enable 2>/dev/null || true"
                    _ = Self.runProcess(adb, args: ["shell", "su", "-M", "-c", phCmd], timeout: 18)
                    msg = "[+] Restored Mac + Phone to Normal Wi-Fi (all proxy keys cleared)."
                } else {
                    msg = "[+] Normal Wi-Fi active (Mac tunnels stopped)."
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
        lanModeRequested = false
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
