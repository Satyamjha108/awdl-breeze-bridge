import SwiftUI
import AppKit

// MARK: - Adaptive Color Helper

extension Color {
    static func macLinkDynamic(light: UInt32, dark: UInt32, alpha: CGFloat = 1.0) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: alpha
            )
        })
    }
}

// MARK: - Jewel Palette (Vermilion + Amber + Teal/Emerald + Indigo)

enum MacLinkPalette {
    static let vermilionTop    = Color.macLinkDynamic(light: 0xFF5A3C, dark: 0xFF5E42)
    static let vermilionBottom = Color.macLinkDynamic(light: 0xD93218, dark: 0xE03A20)
    static let vermilion       = Color.macLinkDynamic(light: 0xE5391E, dark: 0xFF4D33)

    static let amberTop        = Color.macLinkDynamic(light: 0xFFB32C, dark: 0xFFB838)
    static let amberBottom     = Color.macLinkDynamic(light: 0xD97706, dark: 0xE68A00)
    static let amber           = Color.macLinkDynamic(light: 0xD97706, dark: 0xFF9F0A)

    static let emeraldTop      = Color.macLinkDynamic(light: 0x34D399, dark: 0x36DC7A)
    static let emeraldBottom   = Color.macLinkDynamic(light: 0x059669, dark: 0x1FA855)
    static let emerald         = Color.macLinkDynamic(light: 0x0D9468, dark: 0x30D158)

    static let tealTop         = Color.macLinkDynamic(light: 0x38BDF8, dark: 0x40C8E0)
    static let tealBottom      = Color.macLinkDynamic(light: 0x0284C7, dark: 0x0E93B4)
    static let teal            = Color.macLinkDynamic(light: 0x0284C7, dark: 0x32ADE6)

    static let indigoTop       = Color.macLinkDynamic(light: 0x818CF8, dark: 0x7D7AFF)
    static let indigoBottom    = Color.macLinkDynamic(light: 0x4F46E5, dark: 0x5856D6)
    static let indigo          = Color.macLinkDynamic(light: 0x4F46E5, dark: 0x6C6AF5)

    static let glassSurface    = Color.macLinkDynamic(light: 0xFFFFFF, dark: 0xFFFFFF, alpha: 0.08)
    static let glassWell       = Color.macLinkDynamic(light: 0x000000, dark: 0x000000, alpha: 0.20)
    static let glassHover      = Color.macLinkDynamic(light: 0xFFFFFF, dark: 0xFFFFFF, alpha: 0.13)

    static let textPrimary     = Color.macLinkDynamic(light: 0x111214, dark: 0xF5F6F8)
    static let textSecondary   = Color.macLinkDynamic(light: 0x4B4E56, dark: 0xB6BAC4)
    static let textTertiary    = Color.macLinkDynamic(light: 0x767A84, dark: 0x828794)
}

// MARK: - 5-Mode Jewel Icon Definitions

enum MacLinkModeStyle: String, CaseIterable {
    case stock
    case awdl
    case lan
    case usbShare
    case usbReceive

    var topColor: Color {
        switch self {
        case .stock:      return MacLinkPalette.emeraldTop
        case .awdl:       return MacLinkPalette.vermilionTop
        case .lan:        return MacLinkPalette.tealTop
        case .usbShare:   return MacLinkPalette.amberTop
        case .usbReceive: return MacLinkPalette.indigoTop
        }
    }

    var bottomColor: Color {
        switch self {
        case .stock:      return MacLinkPalette.emeraldBottom
        case .awdl:       return MacLinkPalette.vermilionBottom
        case .lan:        return MacLinkPalette.tealBottom
        case .usbShare:   return MacLinkPalette.amberBottom
        case .usbReceive: return MacLinkPalette.indigoBottom
        }
    }

    var auraColor: Color {
        switch self {
        case .stock:      return MacLinkPalette.emerald
        case .awdl:       return MacLinkPalette.vermilion
        case .lan:        return MacLinkPalette.teal
        case .usbShare:   return MacLinkPalette.amber
        case .usbReceive: return MacLinkPalette.indigo
        }
    }
}

// MARK: - Real NSVisualEffectView (.behindWindow) + NSWindow Glass Configurator

struct MacLinkVisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active
    var isEmphasized: Bool = true

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.isEmphasized = isEmphasized
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
        nsView.isEmphasized = isEmphasized
    }
}

struct MacLinkWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.isOpaque = false
            window.backgroundColor = .clear
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = true
            window.hasShadow = true
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: - System Settings-Style Jewel SF Symbol Badge

struct MacLinkJewelBadge: View {
    let symbol: String
    let topColor: Color
    let bottomColor: Color
    var size: CGFloat = 28

    var body: some View {
        let radius = size * 0.27
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [topColor, bottomColor],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.45), location: 0.0),
                            .init(color: Color.white.opacity(0.10), location: 0.45),
                            .init(color: Color.black.opacity(0.15), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.5
                )
            Image(systemName: symbol)
                .font(.system(size: size * 0.48, weight: .semibold))
                .foregroundColor(.white)
                .shadow(color: Color.black.opacity(0.22), radius: 1, x: 0, y: 0.5)
        }
        .frame(width: size, height: size)
        .shadow(color: bottomColor.opacity(0.32), radius: 4, x: 0, y: 2)
    }
}

// MARK: - Liquid Glass Surface Modifier (Stateless — Zero @State)

struct MacLinkGlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat = 14
    var glowColor: Color? = nil
    var isActive: Bool = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let baseFill: Color = colorScheme == .dark
            ? Color.white.opacity(isActive ? 0.11 : 0.065)
            : Color.white.opacity(isActive ? 0.78 : 0.58)
        let topRimOpacity: Double = colorScheme == .dark ? 0.22 : 0.85
        let midRimOpacity: Double = colorScheme == .dark ? 0.06 : 0.22
        let tailRimOpacity: Double = colorScheme == .dark ? 0.04 : 0.18

        content
            .background(
                ZStack {
                    shape.fill(baseFill)
                    if let aura = glowColor, isActive {
                        shape.fill(
                            RadialGradient(
                                colors: [
                                    aura.opacity(colorScheme == .dark ? 0.30 : 0.18),
                                    aura.opacity(colorScheme == .dark ? 0.09 : 0.04),
                                    Color.clear
                                ],
                                center: .topLeading,
                                startRadius: 4,
                                endRadius: 170
                            )
                        )
                    }
                }
            )
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        stops: [
                            .init(color: isActive && glowColor != nil
                                  ? glowColor!.opacity(0.60)
                                  : Color.white.opacity(topRimOpacity), location: 0.0),
                            .init(color: Color.white.opacity(midRimOpacity), location: 0.48),
                            .init(color: Color.white.opacity(tailRimOpacity), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.5
                )
            )
            .clipShape(shape)
    }
}

struct MacLinkGlassButtonStyle: ButtonStyle {
    var tint: Color = MacLinkPalette.vermilion
    var prominent: Bool = true
    var cornerRadius: CGFloat = 10

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        configuration.label
            .background(
                Group {
                    if prominent {
                        shape.fill(
                            LinearGradient(
                                colors: [tint.opacity(0.95), tint],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            shape.strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.35), Color.white.opacity(0.05)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.5
                            )
                        )
                    }
                }
            )
            .brightness(configuration.isPressed ? -0.06 : 0.0)
            .scaleEffect(configuration.isPressed ? 0.975 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.78), value: configuration.isPressed)
    }
}

struct MacLinkScrollLiftModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 14.0, *) {
            content.scrollTransition(.interactive, axis: .vertical) { view, phase in
                view
                    .opacity(phase.isIdentity ? 1.0 : 0.88)
                    .scaleEffect(phase.isIdentity ? 1.0 : 0.985)
            }
        } else {
            content
        }
    }
}

extension View {
    func macLinkGlassCard(cornerRadius: CGFloat = 14, glowColor: Color? = nil, isActive: Bool = false) -> some View {
        modifier(MacLinkGlassCardModifier(cornerRadius: cornerRadius, glowColor: glowColor, isActive: isActive))
    }

    func macLinkScrollLift() -> some View {
        modifier(MacLinkScrollLiftModifier())
    }

    func clearWindowContainer() -> some View {
        Group {
            if #available(macOS 15.0, *) {
                self.containerBackground(.clear, for: .window)
            } else {
                self
            }
        }
    }
}
