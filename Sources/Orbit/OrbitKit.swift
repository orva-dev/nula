import SwiftUI
import AppKit

/// Shared desktop metrics, semantic surfaces, and tactile controls.
enum OrbitKit {
    static let rail: CGFloat = 62
    /// Exact 40pt height matches macOS `.unifiedCompact` titlebar traffic light center (20.0pt from top edge).
    static let titleHeight: CGFloat = 40
    static let panel: CGFloat = 360
    static let canvas = Color(nsColor: .windowBackgroundColor)
    static let field = Color(nsColor: .textBackgroundColor)
    static let separator = Color(nsColor: .separatorColor)
    static let hover = Color.primary.opacity(0.065)

    static let mark: NSImage? = {
        guard let url = Bundle.main.url(forResource: "Mark", withExtension: "png"),
              let image = NSImage(contentsOf: url) else { return nil }
        image.isTemplate = true
        return image
    }()

    static func accent(_ name: String) -> Color {
        switch name {
        case "teal": return .teal
        case "orange": return .orange
        case "green": return .green
        case "pink": return .pink
        case "indigo": return .indigo
        case "purple": return .purple
        case "gray": return .gray
        case "red": return .red
        default: return Color(red: 0.14, green: 0.48, blue: 0.96)
        }
    }

    static func origin(_ url: URL?) -> String {
        guard let url, let scheme = url.scheme, let host = url.host else { return "" }
        return scheme + "://" + host + (url.port.map { ":\($0)" } ?? "")
    }

    /// Human-readable domain without noisy https:// or www. prefix.
    static func cleanHost(_ raw: String) -> String {
        guard let url = URL(string: raw), let host = url.host else { return "" }
        let stripped = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        if let port = url.port { return "\(stripped):\(port)" }
        return stripped
    }

    /// Adaptive high-contrast brand tint for fallback site monograms (lifted luminance in dark mode).
    static func monogramColor(for seed: String, dark: Bool = false) -> Color {
        let palette: [Color] = dark ? [
            Color(red: 0.48, green: 0.74, blue: 1.00),
            Color(red: 0.36, green: 0.86, blue: 0.72),
            Color(red: 0.74, green: 0.66, blue: 1.00),
            Color(red: 1.00, green: 0.62, blue: 0.52),
            Color(red: 0.98, green: 0.58, blue: 0.76),
            Color(red: 0.42, green: 0.82, blue: 0.96)
        ] : [
            Color(red: 0.16, green: 0.48, blue: 0.92),
            Color(red: 0.10, green: 0.60, blue: 0.46),
            Color(red: 0.44, green: 0.34, blue: 0.86),
            Color(red: 0.82, green: 0.36, blue: 0.26),
            Color(red: 0.76, green: 0.28, blue: 0.50),
            Color(red: 0.12, green: 0.54, blue: 0.72)
        ]
        let hash = seed.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        return palette[abs(hash) % palette.count]
    }
}

/// Hosting view that prevents NSTitlebarView from hijacking clicks/double-clicks on top toolbar buttons.
final class OrbitHostingView<Content: View>: NSHostingView<Content> {
    override var mouseDownCanMoveWindow: Bool { false }
}

/// Minimalist single-shape "Eclipse Zero" vector mark for Nula.
/// One pure continuous closed path — razor-sharp from 16px to 1024px and supports native hardware `.shadow(.inner(...))`.
struct OrbitMarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let s = side / 532.0
        let cx = rect.midX
        let cy = rect.midY
        let outerR: CGFloat = 266.0 * s
        let innerR: CGFloat = 158.0 * s
        let dx: CGFloat = 46.0 * s
        let dy: CGFloat = 42.0 * s

        let outer = Path(ellipseIn: CGRect(x: cx - outerR, y: cy - outerR, width: outerR * 2, height: outerR * 2))
        let inner = Path(ellipseIn: CGRect(x: cx + dx - innerR, y: cy + dy - innerR, width: innerR * 2, height: innerR * 2))
        return outer.subtracting(inner)
    }
}

/// Crisp vector monochrome Nula mark (automatically inherits foregroundStyle in light & dark mode).
struct OrbitMark: View {
    var body: some View {
        OrbitMarkShape()
            .fill(.foreground)
            .aspectRatio(1, contentMode: .fit)
            .allowsHitTesting(false)
    }
}

/// Recessed / debossed Nula emblem with true inner shadow & bottom catch-light lip (Dia-style).
struct DebossedOrbitMark: View {
    var size: CGFloat = 70
    var darkSurface: Bool = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let isDark = darkSurface || scheme == .dark
        ZStack {
            // Subtle bottom catch-light lip so the mark looks physically pressed into the canvas
            OrbitMarkShape()
                .fill(isDark ? Color.white.opacity(darkSurface ? 0.16 : 0.10) : Color.white.opacity(0.96))
                .offset(y: 1.35)
                .blur(radius: 0.4)

            // Recessed cavity with authentic top-down inner shadow + soft bottom inner bounce
            OrbitMarkShape()
                .fill(
                    (isDark
                        ? Color.white.opacity(darkSurface ? 0.14 : 0.085)
                        : Color.black.opacity(0.068)
                    )
                    .shadow(.inner(
                        color: isDark ? Color.black.opacity(0.76) : Color.black.opacity(0.24),
                        radius: isDark ? 4.4 : 4.0,
                        x: 0,
                        y: 2.8
                    ))
                    .shadow(.inner(
                        color: isDark ? Color.white.opacity(0.14) : Color.white.opacity(0.84),
                        radius: 1.8,
                        x: 0,
                        y: -1.3
                    ))
                )
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// Minimal monochrome B&W outline Orbit emblem for Welcome and About (matches macOS Dock icon).
struct OrbitEmblem: View {
    var size: CGFloat = 52
    var accent: Color = Color(red: 0.14, green: 0.48, blue: 0.96)
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(scheme == .dark ? Color(white: 0.14) : Color.white)
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .strokeBorder(
                            scheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.08),
                            lineWidth: 0.9
                        )
                }
                .shadow(color: Color.black.opacity(scheme == .dark ? 0.35 : 0.10), radius: size * 0.16, y: size * 0.06)

            OrbitMark()
                .foregroundStyle(scheme == .dark ? Color.white : Color(white: 0.06))
                .frame(width: size * 0.72, height: size * 0.72)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct OrbitButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var over = false
    var active = false
    var pressScale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(fillColor(pressed: pressed))
                    .overlay {
                        if active || (over && enabled) {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(
                                    Color.white.opacity(scheme == .dark ? (active ? 0.16 : 0.08) : (active ? 0.90 : 0.55)),
                                    lineWidth: 0.6
                                )
                        }
                    }
                    .shadow(
                        color: active ? Color.black.opacity(scheme == .dark ? 0.22 : 0.07) : .clear,
                        radius: active ? 4 : 0,
                        y: active ? 1.5 : 0
                    )
                    .allowsHitTesting(false)
            }
            .opacity(enabled ? 1 : 0.35)
            .scaleEffect(!reduceMotion && pressed ? pressScale : 1)
            .onHover { over = $0 }
            .animation(reduceMotion ? nil : .spring(response: 0.20, dampingFraction: 0.82), value: over)
            .animation(reduceMotion ? nil : .spring(response: 0.16, dampingFraction: 0.78), value: pressed)
    }

    private func fillColor(pressed: Bool) -> Color {
        if pressed {
            return scheme == .dark ? Color.white.opacity(0.18) : Color.black.opacity(0.09)
        }
        if active {
            return scheme == .dark ? Color.white.opacity(0.16) : Color.white.opacity(0.90)
        }
        if over && enabled {
            return scheme == .dark ? Color.white.opacity(0.085) : Color.white.opacity(0.55)
        }
        return .clear
    }
}

struct OrbitButton: View {
    var symbol: String
    var label: String
    var active: Bool
    var size: CGFloat
    var weight: Font.Weight
    var action: () -> Void

    init(_ symbol: String, _ label: String, active: Bool = false, size: CGFloat = 36, weight: Font.Weight = .medium, action: @escaping () -> Void) {
        self.symbol = symbol
        self.label = label
        self.active = active
        self.size = size
        self.weight = weight
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size <= 24 ? 11 : size <= 30 ? 13 : 14, weight: weight))
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(OrbitButtonStyle(active: active))
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Site favicon glyph with automatic disk/memory cache lookup and graceful high-contrast monogram fallback.
struct SiteGlyph: View {
    var icon: NSImage?
    var url: String
    var size: CGFloat = 16
    var title: String = ""
    var bare: Bool = false
    var allowNetwork: Bool = true
    @ObservedObject private var cache = OrbitFaviconCache.shared
    @Environment(\.colorScheme) private var scheme

    private var resolvedIcon: NSImage? {
        if let icon { return icon }
        guard !url.isEmpty else { return nil }
        let _ = cache.revision
        return cache.icon(for: url, allowNetwork: allowNetwork)
    }

    var body: some View {
        Group {
            if let img = resolvedIcon {
                Image(nsImage: img)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: max(3, size * 0.22), style: .continuous))
            } else if !url.isEmpty {
                let source = title.trimmingCharacters(in: .whitespacesAndNewlines)
                let key = source.isEmpty ? OrbitKit.cleanHost(url) : source
                let initial = String(key.prefix(1)).uppercased()
                if !initial.isEmpty {
                    let tint = OrbitKit.monogramColor(for: key, dark: scheme == .dark)
                    if bare {
                        Text(initial)
                            .font(.system(size: max(12, size * 0.78), weight: .semibold, design: .rounded))
                            .foregroundStyle(tint)
                    } else {
                        ZStack {
                            RoundedRectangle(cornerRadius: max(4, size * 0.28), style: .continuous)
                                .fill(tint.opacity(scheme == .dark ? 0.22 : 0.14))
                            Text(initial)
                                .font(.system(size: max(8.5, size * 0.56), weight: .semibold, design: .rounded))
                                .foregroundStyle(tint)
                        }
                    }
                } else {
                    RoundedRectangle(cornerRadius: max(4, size * 0.28), style: .continuous)
                        .fill(Color.primary.opacity(0.12))
                }
            } else {
                OrbitMark()
                    .foregroundStyle(.primary.opacity(scheme == .dark ? 0.78 : 0.65))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// Safe drag grip placed ONLY in explicit empty chrome spaces (never behind interactive controls).
struct WindowGrip: NSViewRepresentable {
    final class Grip: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 { window?.performZoom(nil) }
            else { window?.performDrag(with: event) }
        }
    }
    func makeNSView(context: Context) -> NSView { Grip() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
