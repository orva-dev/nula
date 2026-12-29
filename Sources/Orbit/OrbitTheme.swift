import SwiftUI
import AppKit
import ImageIO

/// Curated color themes for Orbit's translucent window frame, sidebar, and accents.
enum OrbitTheme: String, CaseIterable, Identifiable {
    case mint
    case sky
    case silk
    case lavender
    case rose
    case ocean
    case graphite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mint: tr("Mint", "Мята")
        case .sky: tr("Sky", "Небо")
        case .silk: tr("Warm Silk", "Шёлк")
        case .lavender: tr("Lavender", "Лаванда")
        case .rose: tr("Rose", "Роза")
        case .ocean: tr("Ocean", "Океан")
        case .graphite: tr("Graphite", "Графит")
        }
    }

    var accent: Color {
        switch self {
        case .mint: Color(red: 0.10, green: 0.66, blue: 0.50)
        case .sky: Color(red: 0.14, green: 0.48, blue: 0.96)
        case .silk: Color(red: 0.78, green: 0.48, blue: 0.24)
        case .lavender: Color(red: 0.44, green: 0.42, blue: 0.90)
        case .rose: Color(red: 0.80, green: 0.36, blue: 0.50)
        case .ocean: Color(red: 0.10, green: 0.56, blue: 0.74)
        case .graphite: Color(red: 0.34, green: 0.38, blue: 0.46)
        }
    }

    var swatch: [Color] {
        switch self {
        case .mint: [Color(red: 0.78, green: 0.93, blue: 0.88), Color(red: 0.26, green: 0.74, blue: 0.60)]
        case .sky: [Color(red: 0.78, green: 0.89, blue: 1.0), Color(red: 0.22, green: 0.54, blue: 0.96)]
        case .silk: [Color(red: 0.97, green: 0.90, blue: 0.81), Color(red: 0.84, green: 0.62, blue: 0.42)]
        case .lavender: [Color(red: 0.85, green: 0.84, blue: 0.99), Color(red: 0.48, green: 0.46, blue: 0.92)]
        case .rose: [Color(red: 0.97, green: 0.83, blue: 0.87), Color(red: 0.82, green: 0.40, blue: 0.54)]
        case .ocean: [Color(red: 0.74, green: 0.91, blue: 0.96), Color(red: 0.14, green: 0.56, blue: 0.76)]
        case .graphite: [Color(red: 0.88, green: 0.90, blue: 0.93), Color(red: 0.42, green: 0.45, blue: 0.52)]
        }
    }

    /// Translucent tint layered over the window vibrancy backdrop (frame + sidebar).
    func chromeWash(scheme: ColorScheme, isPrivate: Bool) -> LinearGradient {
        if isPrivate {
            return LinearGradient(
                colors: scheme == .dark
                    ? [Color(red: 0.09, green: 0.10, blue: 0.15).opacity(0.86), Color(red: 0.06, green: 0.07, blue: 0.11).opacity(0.90)]
                    : [Color(red: 0.86, green: 0.87, blue: 0.92).opacity(0.82), Color(red: 0.82, green: 0.84, blue: 0.90).opacity(0.86)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        switch (self, scheme) {
        case (.mint, .light):
            return LinearGradient(
                colors: [Color(red: 0.84, green: 0.93, blue: 0.89).opacity(0.86), Color(red: 0.82, green: 0.91, blue: 0.88).opacity(0.82)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.mint, .dark):
            return LinearGradient(
                colors: [Color(red: 0.07, green: 0.135, blue: 0.115).opacity(0.88), Color(red: 0.055, green: 0.095, blue: 0.085).opacity(0.92)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.sky, .light):
            return LinearGradient(
                colors: [Color(red: 0.86, green: 0.92, blue: 0.99).opacity(0.86), Color(red: 0.89, green: 0.94, blue: 1.0).opacity(0.80)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.sky, .dark):
            return LinearGradient(
                colors: [Color(red: 0.07, green: 0.115, blue: 0.21).opacity(0.88), Color(red: 0.05, green: 0.08, blue: 0.145).opacity(0.92)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.silk, .light):
            return LinearGradient(
                colors: [Color(red: 0.955, green: 0.915, blue: 0.865).opacity(0.88), Color(red: 0.935, green: 0.885, blue: 0.825).opacity(0.84)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.silk, .dark):
            return LinearGradient(
                colors: [Color(red: 0.155, green: 0.118, blue: 0.095).opacity(0.88), Color(red: 0.11, green: 0.088, blue: 0.072).opacity(0.92)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.lavender, .light):
            return LinearGradient(
                colors: [Color(red: 0.89, green: 0.89, blue: 0.98).opacity(0.86), Color(red: 0.92, green: 0.91, blue: 0.99).opacity(0.82)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.lavender, .dark):
            return LinearGradient(
                colors: [Color(red: 0.105, green: 0.10, blue: 0.19).opacity(0.88), Color(red: 0.078, green: 0.075, blue: 0.145).opacity(0.92)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.rose, .light):
            return LinearGradient(
                colors: [Color(red: 0.96, green: 0.90, blue: 0.92).opacity(0.88), Color(red: 0.94, green: 0.88, blue: 0.90).opacity(0.84)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.rose, .dark):
            return LinearGradient(
                colors: [Color(red: 0.165, green: 0.10, blue: 0.12).opacity(0.88), Color(red: 0.115, green: 0.075, blue: 0.092).opacity(0.92)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.ocean, .light):
            return LinearGradient(
                colors: [Color(red: 0.82, green: 0.92, blue: 0.96).opacity(0.86), Color(red: 0.86, green: 0.94, blue: 0.97).opacity(0.82)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.ocean, .dark):
            return LinearGradient(
                colors: [Color(red: 0.05, green: 0.125, blue: 0.175).opacity(0.88), Color(red: 0.04, green: 0.088, blue: 0.125).opacity(0.92)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.graphite, .light):
            return LinearGradient(
                colors: [Color(red: 0.91, green: 0.92, blue: 0.94).opacity(0.84), Color(red: 0.89, green: 0.90, blue: 0.92).opacity(0.80)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case (.graphite, .dark):
            return LinearGradient(
                colors: [Color(red: 0.11, green: 0.115, blue: 0.13).opacity(0.88), Color(red: 0.08, green: 0.085, blue: 0.10).opacity(0.92)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        @unknown default:
            return LinearGradient(colors: [.clear], startPoint: .top, endPoint: .bottom)
        }
    }

    /// Subtle soft page canvas tint for the default Air New Tab surface (exact Dia lightness).
    func cleanStartWash(scheme: ColorScheme) -> LinearGradient {
        if scheme == .dark {
            return LinearGradient(
                colors: [Color(red: 0.092, green: 0.10, blue: 0.12), Color(red: 0.072, green: 0.078, blue: 0.095)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        return LinearGradient(
            colors: [
                Color.white.opacity(0.98),
                swatch[0].opacity(0.18),
                Color.white.opacity(0.99)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Pure soft translucent tile background for sidebar pinned squares and collapsed rail tiles.
    func tileFill(scheme: ColorScheme, active: Bool, hovered: Bool) -> Color {
        if active {
            return scheme == .dark ? Color.white.opacity(0.16) : Color.white.opacity(0.96)
        }
        if hovered {
            return scheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.085)
        }
        return scheme == .dark ? Color.white.opacity(0.068) : Color.black.opacity(0.052)
    }

    static func resolve(_ raw: String) -> OrbitTheme {
        if let exact = OrbitTheme(rawValue: raw) { return exact }
        switch raw {
        case "glass", "sapphire": return .sky
        case "sage": return .mint
        case "twilight": return .lavender
        default: return .mint
        }
    }
}

/// Curated wallpapers for the New Tab canvas (Air + Orbit Space Collection + Atmospheric gradients).
enum OrbitWallpaper: String, CaseIterable, Identifiable {
    case clean
    case earth
    case dawn
    case cosmos
    case lunar
    case aurora
    case silk
    case meadow

    var id: String { rawValue }
    var storageValue: String { "scene:" + rawValue }

    var title: String {
        switch self {
        case .clean: tr("Air", "Воздух")
        case .earth: tr("Earth", "Земля")
        case .dawn: tr("Dawn", "Рассвет")
        case .cosmos: tr("Cosmos", "Космос")
        case .lunar: tr("Lunar", "Луна")
        case .aurora: tr("Sky", "Небо")
        case .silk: tr("Silk", "Шёлк")
        case .meadow: tr("Mist", "Туман")
        }
    }

    var imageName: String? {
        switch self {
        case .earth: return "earth_orbit"
        case .dawn: return "orbital_dawn"
        case .cosmos: return "deep_cosmos"
        case .lunar: return "lunar_mist"
        default: return nil
        }
    }

    /// True for dark photographic scenes that require light foreground ink even in Light Mode.
    var isDarkPhoto: Bool {
        switch self {
        case .earth, .dawn, .cosmos: return true
        default: return false
        }
    }

    static func from(wallpaperValue raw: String) -> OrbitWallpaper? {
        if raw.isEmpty { return .clean }
        if raw == "none" { return nil }
        if raw.hasPrefix("scene:") {
            let key = String(raw.dropFirst(6))
            if let exact = OrbitWallpaper(rawValue: key) { return exact }
            switch key {
            case "ocean": return .earth
            case "dusk": return .dawn
            case "lavender", "prism": return .cosmos
            case "graphite": return .clean
            default: return .clean
            }
        }
        if raw.hasPrefix("/") { return nil }
        switch raw {
        case "teal": return .earth
        case "green": return .meadow
        case "orange": return .dawn
        case "pink": return .silk
        case "indigo", "purple": return .cosmos
        default: return .clean
        }
    }

    private static let fullCache = NSCache<NSString, NSImage>()
    private static let thumbCache = NSCache<NSString, NSImage>()

    private static func resourceURL(named name: String) -> URL? {
        if let url = Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "Wallpapers") {
            return url
        }
        if let url = Bundle.main.url(forResource: name, withExtension: "jpg") {
            return url
        }
        #if DEBUG
        let devURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "Resources/Wallpapers/\(name).jpg")
        if FileManager.default.fileExists(atPath: devURL.path) {
            return devURL
        }
        #endif
        return nil
    }

    static func fullImage(named name: String) -> NSImage? {
        let key = name as NSString
        if let cached = fullCache.object(forKey: key) { return cached }
        guard let url = resourceURL(named: name), let image = NSImage(contentsOf: url) else { return nil }
        fullCache.setObject(image, forKey: key)
        return image
    }

    static func thumbnail(named name: String) -> NSImage? {
        let key = name as NSString
        if let cached = thumbCache.object(forKey: key) { return cached }
        guard let url = resourceURL(named: name),
              let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 280
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else {
            return fullImage(named: name)
        }
        let image = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        thumbCache.setObject(image, forKey: key)
        return image
    }
}

/// Atmospheric & Space wallpaper canvas. Set `rasterize: false` for swatch previews (uses downsampled thumbnails).
struct OrbitWallpaperCanvas: View {
    let scene: OrbitWallpaper
    var theme: OrbitTheme = .mint
    var isPrivate: Bool = false
    var rasterize: Bool = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width, 1)
            let h = max(geo.size.height, 1)
            let content = ZStack {
                if !isPrivate, let imageName = scene.imageName,
                   let img = rasterize ? OrbitWallpaper.fullImage(named: imageName) : OrbitWallpaper.thumbnail(named: imageName) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: w, height: h)
                        .clipped()
                    if scene == .lunar && scheme == .dark {
                        Color(red: 0.06, green: 0.08, blue: 0.13).opacity(0.66)
                    }
                } else if scene == .clean && !isPrivate {
                    theme.cleanStartWash(scheme: scheme)
                    RadialGradient(
                        colors: [theme.accent.opacity(scheme == .dark ? 0.10 : 0.055), .clear],
                        center: .topLeading,
                        startRadius: 0,
                        endRadius: max(w, h) * 0.72
                    )
                } else {
                    baseGradient
                    orb(color: orbColors().0, size: max(w, h) * 1.05, x: w * 0.22, y: h * 0.20, radius: max(w, h) * 0.55)
                    orb(color: orbColors().1, size: max(w, h) * 1.10, x: w * 0.80, y: h * 0.78, radius: max(w, h) * 0.58)
                    orb(color: orbColors().2, size: max(w, h) * 0.84, x: w * 0.68, y: h * 0.16, radius: max(w, h) * 0.42)
                    LinearGradient(
                        colors: [Color.white.opacity(scheme == .dark ? 0.03 : 0.20), Color.clear],
                        startPoint: .top,
                        endPoint: .center
                    )
                }
            }
            .frame(width: w, height: h)
            .clipped()

            if rasterize && scene.imageName == nil {
                content.drawingGroup()
            } else {
                content
            }
        }
        .allowsHitTesting(false)
    }

    private func orb(color: Color, size: CGFloat, x: CGFloat, y: CGFloat, radius: CGFloat) -> some View {
        RadialGradient(colors: [color, color.opacity(0.22), .clear], center: .center, startRadius: 0, endRadius: radius)
            .frame(width: size, height: size)
            .position(x: x, y: y)
    }

    private var baseGradient: LinearGradient {
        if isPrivate {
            return LinearGradient(
                colors: scheme == .dark
                    ? [Color(red: 0.055, green: 0.065, blue: 0.11), Color(red: 0.08, green: 0.09, blue: 0.145), Color(red: 0.045, green: 0.055, blue: 0.09)]
                    : [Color(red: 0.90, green: 0.91, blue: 0.96), Color(red: 0.85, green: 0.87, blue: 0.94)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
        switch (scene, scheme) {
        case (.earth, _):
            return LinearGradient(colors: [Color(red: 0.02, green: 0.04, blue: 0.09), Color(red: 0.04, green: 0.13, blue: 0.24)], startPoint: .top, endPoint: .bottom)
        case (.dawn, _):
            return LinearGradient(colors: [Color(red: 0.02, green: 0.04, blue: 0.08), Color(red: 0.18, green: 0.14, blue: 0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case (.cosmos, _):
            return LinearGradient(colors: [Color(red: 0.015, green: 0.02, blue: 0.045), Color(red: 0.04, green: 0.08, blue: 0.12)], startPoint: .top, endPoint: .bottom)
        case (.lunar, .light):
            return LinearGradient(colors: [Color(red: 0.97, green: 0.98, blue: 0.995), Color(red: 0.90, green: 0.93, blue: 0.97)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case (.lunar, .dark):
            return LinearGradient(colors: [Color(red: 0.08, green: 0.10, blue: 0.15), Color(red: 0.12, green: 0.15, blue: 0.22)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case (.aurora, .light):
            return LinearGradient(colors: [Color(red: 0.92, green: 0.96, blue: 1.0), Color(red: 0.83, green: 0.91, blue: 0.995)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case (.aurora, .dark):
            return LinearGradient(colors: [Color(red: 0.04, green: 0.08, blue: 0.16), Color(red: 0.03, green: 0.05, blue: 0.11)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case (.silk, .light):
            return LinearGradient(colors: [Color(red: 0.99, green: 0.96, blue: 0.92), Color(red: 0.95, green: 0.89, blue: 0.82)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case (.silk, .dark):
            return LinearGradient(colors: [Color(red: 0.13, green: 0.10, blue: 0.08), Color(red: 0.09, green: 0.07, blue: 0.06)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case (.meadow, .light):
            return LinearGradient(colors: [Color(red: 0.88, green: 0.96, blue: 0.92), Color(red: 0.79, green: 0.91, blue: 0.86)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case (.meadow, .dark):
            return LinearGradient(colors: [Color(red: 0.05, green: 0.12, blue: 0.10), Color(red: 0.04, green: 0.08, blue: 0.07)], startPoint: .topLeading, endPoint: .bottomTrailing)
        default:
            return theme.cleanStartWash(scheme: scheme)
        }
    }

    private func orbColors() -> (Color, Color, Color) {
        if isPrivate {
            return scheme == .dark
                ? (Color(red: 0.24, green: 0.30, blue: 0.58).opacity(0.28), Color(red: 0.14, green: 0.22, blue: 0.44).opacity(0.22), Color(red: 0.26, green: 0.26, blue: 0.50).opacity(0.16))
                : (Color(red: 0.62, green: 0.66, blue: 0.85).opacity(0.28), Color(red: 0.72, green: 0.75, blue: 0.88).opacity(0.24), Color.white.opacity(0.45))
        }
        switch (scene, scheme) {
        case (.aurora, .light): return (Color(red: 0.28, green: 0.64, blue: 1.0).opacity(0.28), Color(red: 0.50, green: 0.80, blue: 1.0).opacity(0.28), Color.white.opacity(0.65))
        case (.aurora, .dark): return (Color(red: 0.14, green: 0.44, blue: 0.92).opacity(0.34), Color(red: 0.10, green: 0.62, blue: 0.86).opacity(0.24), Color(red: 0.18, green: 0.28, blue: 0.66).opacity(0.20))
        case (.silk, .light): return (Color(red: 0.95, green: 0.70, blue: 0.46).opacity(0.34), Color(red: 0.98, green: 0.82, blue: 0.66).opacity(0.34), Color.white.opacity(0.62))
        case (.silk, .dark): return (Color(red: 0.70, green: 0.42, blue: 0.20).opacity(0.32), Color(red: 0.54, green: 0.28, blue: 0.16).opacity(0.24), Color(red: 0.80, green: 0.56, blue: 0.32).opacity(0.15))
        case (.meadow, .light): return (Color(red: 0.24, green: 0.74, blue: 0.56).opacity(0.30), Color(red: 0.54, green: 0.84, blue: 0.70).opacity(0.30), Color.white.opacity(0.58))
        case (.meadow, .dark): return (Color(red: 0.14, green: 0.56, blue: 0.42).opacity(0.32), Color(red: 0.18, green: 0.44, blue: 0.40).opacity(0.24), Color(red: 0.28, green: 0.64, blue: 0.48).opacity(0.16))
        default: return (.clear, .clear, .clear)
        }
    }
}

/// Click-transparent NSVisualEffectView so behind-window vibrancy NEVER intercepts mouse events.
final class PassthroughVisualEffectView: NSVisualEffectView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

struct VisualEffectBackdrop: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .underWindowBackground
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var emphasized: Bool = false

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = PassthroughVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        view.isEmphasized = emphasized
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.isEmphasized = emphasized
    }
}

/// Refined Liquid Glass surface:
/// - For `panel: true` (Palette, Library, Find, Dropdowns): uses native SwiftUI `.regularMaterial` + opaque hit-absorbing `.contentShape(shape)` so clicks never bleed through to scrims or WKWebView.
/// - For floating controls (`panel: false`): uses native macOS 26 `.glassEffect` strictly in a click-transparent background layer with uniform optical shading (no mid-card banding, neutral white in light mode, clean contact shadow).
struct OrbitGlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    var tint: Color? = nil
    var elevated: Bool = false
    var prominent: Bool = false
    var panel: Bool = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .background {
                if panel {
                    panelBackground
                        .contentShape(shape)
                } else {
                    glassBackground
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                shape.strokeBorder(specularRim, lineWidth: prominent || panel ? 0.85 : 0.7)
                    .allowsHitTesting(false)
            }
            .shadow(
                color: shadowColor,
                radius: elevated ? (panel ? 20 : 10) : 4,
                y: elevated ? (panel ? 8 : 4) : 1.5
            )
    }

    @ViewBuilder
    private var panelBackground: some View {
        if reduceTransparency {
            ZStack {
                shape.fill(solidFill)
                if let tint { shape.fill(tint.opacity(0.6)) }
            }
        } else {
            ZStack {
                shape.fill(.regularMaterial)
                shape.fill(panelVeil)
                if let tint { shape.fill(tint) }
            }
        }
    }

    @ViewBuilder
    private var glassBackground: some View {
        if reduceTransparency {
            ZStack {
                shape.fill(solidFill)
                if let tint { shape.fill(tint.opacity(0.6)) }
            }
        } else if #available(macOS 26.0, *) {
            ZStack {
                shape.fill(.clear)
                    .glassEffect(.regular, in: shape)
                shape.fill(liquidOpticalFill)
                if let tint { shape.fill(tint) }
            }
        } else {
            ZStack {
                shape.fill(prominent ? .regularMaterial : .ultraThinMaterial)
                shape.fill(liquidOpticalFill)
                if let tint { shape.fill(tint) }
            }
        }
    }

    private var liquidOpticalFill: LinearGradient {
        if scheme == .dark {
            return LinearGradient(
                colors: [
                    Color(white: 0.145).opacity(prominent ? 0.82 : 0.68),
                    Color(white: 0.115).opacity(prominent ? 0.78 : 0.64)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            return LinearGradient(
                colors: [
                    Color.white.opacity(prominent ? 0.96 : 0.84),
                    Color.white.opacity(prominent ? 0.90 : 0.74)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var panelVeil: LinearGradient {
        if scheme == .dark {
            return LinearGradient(
                colors: [
                    Color(white: 0.135).opacity(0.92),
                    Color(white: 0.105).opacity(0.94)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            return LinearGradient(
                colors: [
                    Color.white.opacity(0.94),
                    Color(white: 0.985).opacity(0.92)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var specularRim: LinearGradient {
        if reduceTransparency {
            return LinearGradient(colors: [OrbitKit.separator.opacity(0.65)], startPoint: .top, endPoint: .bottom)
        }
        if scheme == .dark {
            return LinearGradient(
                colors: [Color.white.opacity(prominent || panel ? 0.18 : 0.13), Color.white.opacity(0.05)],
                startPoint: .top,
                endPoint: .bottom
            )
        } else {
            return LinearGradient(
                colors: [Color.white, Color.black.opacity(0.06), Color.black.opacity(0.09)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var shadowColor: Color {
        if reduceTransparency {
            return elevated ? Color.black.opacity(scheme == .dark ? 0.34 : 0.08) : .clear
        }
        return elevated
            ? Color.black.opacity(scheme == .dark ? 0.34 : 0.065)
            : Color.black.opacity(scheme == .dark ? 0.18 : 0.04)
    }

    private var solidFill: Color {
        scheme == .dark
            ? Color(nsColor: .controlBackgroundColor).opacity(prominent || panel ? 1 : 0.94)
            : Color(nsColor: .textBackgroundColor).opacity(prominent || panel ? 1 : 0.96)
    }
}

extension View {
    func orbitGlass<S: InsettableShape>(
        in shape: S,
        tint: Color? = nil,
        elevated: Bool = false,
        prominent: Bool = false,
        panel: Bool = false
    ) -> some View {
        modifier(OrbitGlassSurface(shape: shape, tint: tint, elevated: elevated, prominent: prominent, panel: panel))
    }
}

/// Custom monochrome frosted segmented control (replaces loud Apple-blue system segmented pickers).
struct OrbitSegmentedControl<Value: Hashable>: View {
    let options: [(title: String, value: Value)]
    @Binding var selection: Value
    @Namespace private var thumbNS
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                let active = selection == option.value
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.86)) {
                        selection = option.value
                    }
                } label: {
                    Text(option.title)
                        .font(.system(size: 12.5, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? Color.primary : Color.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: 26)
                        .background {
                            if active {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(scheme == .dark ? Color.white.opacity(0.16) : Color.white)
                                    .shadow(color: Color.black.opacity(scheme == .dark ? 0.26 : 0.08), radius: 3, y: 1)
                                    .matchedGeometryEffect(id: "seg-thumb", in: thumbNS)
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(scheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06))
        )
    }
}
