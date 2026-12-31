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
                .frame(minWidth: 390, idealWidth: 406, maxWidth: 450, minHeight: 625, idealHeight: 685)
                .background(MacLinkWindowConfigurator())
                .clearWindowContainer()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultSize(width: 406, height: 685)

        MenuBarExtra {
            MacLinkRootView(vm: vm, compactPopover: true)
                .frame(width: 372, height: 590)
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

    var style: MacLinkModeStyle {
        switch self {
        case .stock: return .stock
        case .awdl: return .awdl
        case .lan: return .lan
        case .usbShare: return .usbShare
        case .usbReceive: return .usbReceive
        }
    }
}

struct MacLinkRootView: View {
    @ObservedObject var vm: BridgeViewModel
    let compactPopover: Bool
    @Namespace private var tabNS
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            MacLinkVisualEffectView(
                material: compactPopover ? .popover : .hudWindow,
                blendingMode: .behindWindow,
                state: .active
            )
            .ignoresSafeArea()

            // Subtle ambient jewel tint reflecting the active mode
            RadialGradient(
                colors: [vm.activeMode.style.auraColor.opacity(0.14), Color.clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()
            .animation(.easeOut(duration: 0.35), value: vm.activeMode)

            VStack(spacing: 0) {
                // Luminous translucent header bar
                HStack(alignment: .center, spacing: 10) {
                    MacLinkJewelBadge(
                        symbol: vm.activeMode.icon,
                        topColor: vm.activeMode.style.topColor,
                        bottomColor: vm.activeMode.style.bottomColor,
                        size: compactPopover ? 26 : 30
                    )
                    VStack(alignment: .leading, spacing: 1) {
                        Text("MacLink Hotspot")
                            .font(.system(size: compactPopover ? 13.5 : 15, weight: .semibold))
                            .tracking(-0.25)
                            .foregroundStyle(MacLinkPalette.textPrimary)
                        HStack(spacing: 5) {
                            Circle()
                                .fill(vm.phoneProxyDirty && vm.activeMode == .stock ? MacLinkPalette.amber : MacLinkPalette.emerald)
                                .frame(width: 6, height: 6)
                            Text(vm.activeBadgeText.lowercased().capitalized + (vm.egressIface.isEmpty ? "" : " · \(vm.egressIface)"))
                                .font(.system(size: 10.5, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(MacLinkPalette.textSecondary)
                        }
                    }
                    Spacer()
                    Button(action: { vm.refresh() }) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(MacLinkPalette.textSecondary)
                            .frame(width: 26, height: 26)
                            .macLinkGlassCard(cornerRadius: 7)
                    }
                    .buttonStyle(MacLinkGlassButtonStyle(prominent: false))
                    .help("Refresh live state (⌘R)")
                    .keyboardShortcut("r", modifiers: .command)
                }
                .padding(.horizontal, compactPopover ? 14 : 18)
                .padding(.top, compactPopover ? 12 : 28)
                .padding(.bottom, 10)

                // Sliding Liquid Glass tab switcher
                HStack(spacing: 3) {
                    ForEach(MacLinkTab.allCases) { tab in
                        let isSelected = vm.selectedTab == tab
                        Button {
                            withAnimation(reduceMotion ? .easeOut(duration: 0.1) : .snappy(duration: 0.24)) {
                                vm.selectedTab = tab
                            }
                        } label: {
                            Text(tab.rawValue)
                                .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? MacLinkPalette.textPrimary : MacLinkPalette.textSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5.5)
                                .background {
                                    if isSelected {
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(Color.white.opacity(0.14))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                    .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.5)
                                            )
                                            .matchedGeometryEffect(id: "maclink-tab-pill", in: tabNS)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(MacLinkPalette.glassWell, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.5)
                )
                .padding(.horizontal, compactPopover ? 14 : 18)
                .padding(.bottom, 10)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 11) {
                        if vm.selectedTab == .admin {
                            AdminDeveloperPanel(compactPopover: compactPopover)
                        } else {
                            ControlsPanel(vm: vm)
                        }
                    }
                    .padding(.horizontal, compactPopover ? 14 : 18)
                    .padding(.vertical, 4)
                    .padding(.bottom, 8)
                }
                .scrollContentBackground(.hidden)

                Rectangle()
                    .fill(Color.white.opacity(0.10))
                    .frame(height: 0.5)

                // Footer strip
                HStack(spacing: 10) {
                    Text("v3.2 · @Satyamjha108")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(MacLinkPalette.textTertiary)

                    Spacer()

                    if compactPopover {
                        Button("Open Window") {
                            NSApp.activate(ignoringOtherApps: true)
                            if let win = NSApp.windows.first(where: { $0.canBecomeMain && $0.title == "MacLink Hotspot" }) {
                                win.makeKeyAndOrderFront(nil)
                            }
                        }
                        .buttonStyle(.borderless)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(MacLinkPalette.textSecondary)
                    }

                    Button("Quit") {
                        NSApplication.shared.terminate(nil)
                    }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(MacLinkPalette.textSecondary)
                    .keyboardShortcut("q", modifiers: .command)
                }
                .padding(.horizontal, compactPopover ? 14 : 18)
                .padding(.vertical, 9)
            }
        }
        .onAppear { vm.refresh() }
    }
}

struct ControlsPanel: View {
    @ObservedObject var vm: BridgeViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            // Luminous Glass Status Ledger
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    StatusMetricCell(
                        label: "ADB",
                        value: vm.adbConnected ? (vm.adbModel.isEmpty ? "Ready" : vm.adbModel) : "Unplugged",
                        dotColor: vm.adbConnected ? MacLinkPalette.emerald : MacLinkPalette.textTertiary
                    )
                    Rectangle().fill(Color.white.opacity(0.10)).frame(width: 0.5, height: 28)
                    StatusMetricCell(
                        label: "AirDrop",
                        value: vm.isAirDropEveryone ? "Everyone" : vm.airDropMode,
                        dotColor: vm.isAirDropEveryone ? MacLinkPalette.emerald : MacLinkPalette.amber
                    )
                }
                Rectangle().fill(Color.white.opacity(0.10)).frame(height: 0.5)
                HStack(spacing: 0) {
                    StatusMetricCell(
                        label: "Proxy",
                        value: !vm.adbConnected ? "No Phone" : (vm.phoneProxyDirty ? "Stuck" : "Clean"),
                        dotColor: !vm.adbConnected ? MacLinkPalette.textTertiary : (vm.phoneProxyDirty ? MacLinkPalette.amber : MacLinkPalette.emerald)
                    )
                    Rectangle().fill(Color.white.opacity(0.10)).frame(width: 0.5, height: 28)
                    StatusMetricCell(
                        label: "Sudo",
                        value: vm.hasPasswordlessSudo ? "No Prompt" : "Prompt",
                        dotColor: vm.hasPasswordlessSudo ? MacLinkPalette.emerald : MacLinkPalette.amber
                    )
                }
            }
            .macLinkGlassCard(cornerRadius: 12)
            .macLinkScrollLift()

            if vm.adbConnected && vm.phoneProxyDirty && vm.activeMode == .stock {
                Button(action: { vm.healPhoneMobileData() }) {
                    HStack(spacing: 6) {
                        Image(systemName: "bandage.fill")
                        Text("Heal Phone Data (\(vm.phoneProxySummary))")
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                }
                .buttonStyle(MacLinkGlassButtonStyle(tint: MacLinkPalette.vermilion, prominent: true, cornerRadius: 9))
                .disabled(vm.isBusy)
            }

            if !vm.isAirDropEveryone {
                HStack(spacing: 8) {
                    MacLinkJewelBadge(
                        symbol: "airdrop",
                        topColor: MacLinkPalette.amberTop,
                        bottomColor: MacLinkPalette.amberBottom,
                        size: 20
                    )
                    Text("Mode 1 needs AirDrop → Everyone")
                        .font(.system(size: 11))
                        .foregroundStyle(MacLinkPalette.textSecondary)
                    Spacer()
                    Button("Open") { vm.openAirDropSettings() }
                        .buttonStyle(.borderless)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(MacLinkPalette.amber)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .macLinkGlassCard(cornerRadius: 10, glowColor: MacLinkPalette.amber, isActive: true)
            }

            // 5 Jewel-Toned Liquid Glass Mode Tiles
            VStack(spacing: 6) {
                HStack {
                    Text("BRIDGE MODES")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(MacLinkPalette.textTertiary)
                    Spacer()
                    Text("5 transports")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(MacLinkPalette.textTertiary)
                }
                .padding(.horizontal, 2)

                ForEach(MacLinkMode.allCases) { mode in
                    ModeSwitchRow(
                        mode: mode,
                        isActive: vm.activeMode == mode,
                        isBusy: vm.busyMode == mode,
                        isDisabled: vm.isBusy || vm.isModeBlocked(mode),
                        blockReason: vm.blockReason(mode),
                        action: { vm.activateMode(mode) }
                    )
                    .macLinkScrollLift()
                }
            }

            // NAT egress & quick tools
            HStack(spacing: 8) {
                Text("Mode 1 NAT")
                    .font(.system(size: 11))
                    .foregroundStyle(MacLinkPalette.textSecondary)
                Spacer()
                Picker("Egress NAT", selection: $vm.egressMode) {
                    Text("Auto").tag("auto")
                    Text("Direct (en0)").tag("direct")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                .frame(width: 158)
                .disabled(vm.isBusy)
            }

            HStack(spacing: 8) {
                Button(action: { vm.healPhoneMobileData() }) {
                    Label("Heal Data", systemImage: "cross.case.fill")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(MacLinkPalette.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .macLinkGlassCard(cornerRadius: 9)
                }
                .buttonStyle(MacLinkGlassButtonStyle(prominent: false))
                .disabled(vm.isBusy || !vm.adbConnected)

                Button(action: { vm.runQuickPing() }) {
                    Label("Ping 1.1.1.1", systemImage: "waveform.path.ecg")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(MacLinkPalette.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .macLinkGlassCard(cornerRadius: 9)
                }
                .buttonStyle(MacLinkGlassButtonStyle(prominent: false))
                .disabled(vm.isBusy)
            }

            // Live endpoints ledger
            VStack(spacing: 0) {
                InfoRow(
                    label: "AWDL IPv6",
                    value: vm.awdlIpv6.isEmpty ? "Unavailable" : vm.awdlIpv6,
                    copyId: "awdl",
                    copiedKey: $vm.copiedKey,
                    onCopy: { vm.copy(vm.awdlIpv6, id: "awdl") }
                )
                Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
                InfoRow(
                    label: "Mac Wi-Fi",
                    value: vm.lanIp.isEmpty ? "Disconnected" : "\(vm.lanIp):8888",
                    copyId: "lan",
                    copiedKey: $vm.copiedKey,
                    onCopy: { vm.copy(vm.lanIp, id: "lan") }
                )
                Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
                InfoRow(
                    label: "WG PubKey",
                    value: vm.wgPubKey.isEmpty ? "Missing" : String(vm.wgPubKey.prefix(18)) + "…",
                    copyId: "wgpub",
                    copiedKey: $vm.copiedKey,
                    onCopy: { vm.copy(vm.wgPubKey, id: "wgpub") }
                )
            }
            .padding(.horizontal, 11)
            .macLinkGlassCard(cornerRadius: 11)

            if !vm.hasPasswordlessSudo && vm.hasWgScript {
                Button(action: { vm.installPasswordlessSudo() }) {
                    Label("Enable Passwordless Toggle (One-Time)", systemImage: "lock.open.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                }
                .buttonStyle(MacLinkGlassButtonStyle(tint: MacLinkPalette.vermilion, prominent: true, cornerRadius: 9))
                .disabled(vm.isBusy)
            }

            if !vm.lastMessage.isEmpty {
                Text(vm.lastMessage)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(
                        vm.lastMessage.hasPrefix("[ERR]")
                            ? MacLinkPalette.vermilion
                            : (vm.lastMessage.hasPrefix("[+]") ? MacLinkPalette.emerald : MacLinkPalette.textSecondary)
                    )
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .macLinkGlassCard(cornerRadius: 9)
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
                    .frame(width: compactPopover ? 84 : 96, height: compactPopover ? 84 : 96)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(MacLinkPalette.vermilion.opacity(0.65), lineWidth: 1.5))
                    .shadow(color: MacLinkPalette.vermilion.opacity(0.28), radius: 10, x: 0, y: 4)
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 68))
                    .foregroundStyle(MacLinkPalette.textTertiary)
            }

            VStack(spacing: 3) {
                Text("Satyam Kumar")
                    .font(.system(size: 17, weight: .semibold))
                    .tracking(-0.3)
                    .foregroundStyle(MacLinkPalette.textPrimary)
                Text("@Satyamjha108")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(MacLinkPalette.vermilion)
                Text("B.Tech AI & ML · Sandip University, Nashik")
                    .font(.system(size: 11))
                    .foregroundStyle(MacLinkPalette.textSecondary)
            }

            Text("Building native macOS & Android utilities, local-first AI tools, and open-source networking systems.")
                .font(.system(size: 11.5))
                .foregroundStyle(MacLinkPalette.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)

            Button(action: { openURL("https://github.com/Satyamjha108") }) {
                Label("Follow on GitHub", systemImage: "star.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
            }
            .buttonStyle(MacLinkGlassButtonStyle(tint: MacLinkPalette.vermilion, prominent: true, cornerRadius: 9))

            VStack(spacing: 0) {
                AdminLinkRow(icon: "globe", top: MacLinkPalette.tealTop, bottom: MacLinkPalette.tealBottom, title: "Portfolio", value: "satyamkumar.me") {
                    openURL("https://satyamkumar.me/")
                }
                Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
                AdminLinkRow(icon: "briefcase.fill", top: MacLinkPalette.indigoTop, bottom: MacLinkPalette.indigoBottom, title: "LinkedIn", value: "in/satyamkumarjhha") {
                    openURL("https://linkedin.com/in/satyamkumarjhha")
                }
                Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
                AdminLinkRow(icon: "at", top: MacLinkPalette.vermilionTop, bottom: MacLinkPalette.vermilionBottom, title: "X (Twitter)", value: "@Satyam_jhha") {
                    openURL("https://x.com/Satyam_jhha")
                }
                Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
                AdminLinkRow(icon: "envelope.fill", top: MacLinkPalette.emeraldTop, bottom: MacLinkPalette.emeraldBottom, title: "Email", value: "Satyamjha8424@gmail.com") {
                    openURL("mailto:Satyamjha8424@gmail.com")
                }
                Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
                AdminLinkRow(icon: "chevron.left.forwardslash.chevron.right", top: MacLinkPalette.amberTop, bottom: MacLinkPalette.amberBottom, title: "Source Repo", value: "maclink-hotspot") {
                    openURL("https://github.com/Satyamjha108/maclink-hotspot")
                }
            }
            .macLinkGlassCard(cornerRadius: 12)
        }
        .padding(.vertical, 6)
    }
}

struct AdminLinkRow: View {
    let icon: String
    let top: Color
    let bottom: Color
    let title: String
    let value: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                MacLinkJewelBadge(symbol: icon, topColor: top, bottomColor: bottom, size: 22)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(MacLinkPalette.textPrimary)
                Spacer()
                Text(value)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(MacLinkPalette.textSecondary)
                    .lineLimit(1)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 9.5))
                    .foregroundStyle(MacLinkPalette.textTertiary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct StatusMetricCell: View {
    let label: String
    let value: String
    let dotColor: Color

    var body: some View {
        HStack(spacing: 6) {
            ZStack {
                Circle().fill(dotColor.opacity(0.30)).frame(width: 10, height: 10)
                Circle().fill(dotColor).frame(width: 5.5, height: 5.5)
            }
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(MacLinkPalette.textSecondary)
            Spacer(minLength: 4)
            Text(value)
                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                .monospacedDigit()
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(MacLinkPalette.textPrimary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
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
            HStack(spacing: 10) {
                if isBusy {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 28, height: 28)
                } else {
                    MacLinkJewelBadge(
                        symbol: mode.icon,
                        topColor: mode.style.topColor,
                        bottomColor: mode.style.bottomColor,
                        size: 28
                    )
                    .opacity(isDisabled && !isActive ? 0.45 : 1.0)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(mode.title)
                        .font(.system(size: 12.5, weight: isActive ? .semibold : .medium))
                        .foregroundStyle(isDisabled && !isActive ? MacLinkPalette.textTertiary : MacLinkPalette.textPrimary)
                    Text(blockReason.isEmpty ? mode.subtitle : blockReason)
                        .font(.system(size: 10.5))
                        .foregroundStyle(blockReason.isEmpty ? MacLinkPalette.textSecondary : MacLinkPalette.amber)
                        .lineLimit(1)
                }
                Spacer()
                if isActive {
                    HStack(spacing: 4) {
                        Circle().fill(mode.style.auraColor).frame(width: 6, height: 6)
                        Text(mode == .stock ? "Default" : "Live")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(MacLinkPalette.textPrimary)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(mode.style.auraColor.opacity(0.22)))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .macLinkGlassCard(cornerRadius: 11, glowColor: mode.style.auraColor, isActive: isActive)
        }
        .buttonStyle(MacLinkGlassButtonStyle(tint: mode.style.auraColor, prominent: false, cornerRadius: 11))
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
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(MacLinkPalette.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 11, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(MacLinkPalette.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
            if !value.isEmpty && value != "Unavailable" && value != "Disconnected" && value != "Missing" {
                Button(action: onCopy) {
                    Image(systemName: copiedKey == copyId ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 10))
                        .foregroundStyle(copiedKey == copyId ? MacLinkPalette.emerald : MacLinkPalette.textTertiary)
                }
                .buttonStyle(.borderless)
                .help("Copy \(label)")
            }
        }
        .padding(.vertical, 7)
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
            let relayUp = Self.runShell("/usr/bin/pgrep -f 'awdl_udp_relay 5182[02]' >/dev/null 2>&1").code == 0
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
                // Apple Silicon macOS has no RNDIS driver (HoRNDIS blocked); CDC-NCM is native.
                // `svc usb setFunctions` exits 0 even if a function fails to apply, so verify sys.usb.state.
                let phCmd = """
                \(Self.clearPhoneProxyShell)
                svc usb setFunctions ncm 2>&1 || true
                OK=0
                for i in 1 2 3 4 5 6 7 8 9 10; do
                  case ",$(getprop sys.usb.state 2>/dev/null)," in *,ncm,*) OK=1; break ;; esac
                  sleep 0.2
                done
                if [ "$OK" = "0" ]; then
                  svc usb setFunctions rndis 2>&1 || true
                  for i in 1 2 3 4 5 6 7 8 9 10; do
                    case ",$(getprop sys.usb.state 2>/dev/null)," in *,rndis,*) OK=2; break ;; esac
                    sleep 0.2
                  done
                fi
                echo "USB_MODE=$OK state=$(getprop sys.usb.state 2>/dev/null)"
                [ "$OK" != "0" ]
                """
                let phRes = Self.runProcess(adb, args: ["shell", "su", "-c", phCmd], timeout: 14)
                if phRes.out.contains("USB_MODE=1") {
                    msg = "[+] Mode 3 LIVE (CDC-NCM): Phone sharing internet to Mac via USB!"
                } else if phRes.out.contains("USB_MODE=2") {
                    msg = "[!] Phone fell back to RNDIS (unsupported on Apple Silicon macOS — use Hotspot)."
                } else {
                    msg = "[ERR] USB share failed: \(phRes.out.prefix(120))"
                }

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
        if runShell("/usr/bin/pgrep -f 'awdl_udp_relay 5182[02]' >/dev/null 2>&1").code == 0 {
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
