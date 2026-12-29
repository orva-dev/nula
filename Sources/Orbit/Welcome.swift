import SwiftUI
import AppKit

/// Editorial split Welcome sheet inspired by Dia's organic feathered artwork & tactile onboarding.
struct Welcome: View {
    @ObservedObject var b: Browser
    let done: () -> Void
    @State private var step = 0
    @State private var imported = false
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var theme: OrbitTheme { OrbitTheme.resolve(themeRaw) }

    private let engines: [(String, String)] = [
        ("Google", "https://www.google.com/search?q=%s"),
        ("Yandex", "https://ya.ru/search/?text=%s"),
        ("DuckDuckGo", "https://duckduckgo.com/?q=%s"),
        ("Kagi", "https://kagi.com/search?q=%s")
    ]

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // Base sheet surface
            (scheme == .dark ? Color(red: 0.085, green: 0.09, blue: 0.11) : Color.white)
                .allowsHitTesting(false)

            // Right atmospheric artwork dissolving organically into the base surface (no harsh vertical seam)
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                ZStack {
                    OrbitWallpaperCanvas(scene: .aurora, theme: theme)
                        .overlay(
                            LinearGradient(
                                colors: [theme.swatch[1].opacity(scheme == .dark ? 0.34 : 0.30), .clear, theme.accent.opacity(0.16)],
                                startPoint: .bottomTrailing,
                                endPoint: .topLeading
                            )
                            .allowsHitTesting(false)
                        )
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: .black.opacity(0.55), location: 0.22),
                                    .init(color: .black, location: 0.45),
                                    .init(color: .black, location: 1.0)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )

                    // Soft layered frosted orbital ripples (instead of harsh 1pt wireframes)
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(scheme == .dark ? 0.05 : 0.22))
                            .frame(width: 174, height: 174)
                        Circle()
                            .fill(Color.white.opacity(scheme == .dark ? 0.06 : 0.26))
                            .frame(width: 126, height: 126)
                        Circle()
                            .fill(Color.white.opacity(scheme == .dark ? 0.08 : 0.32))
                            .frame(width: 84, height: 84)

                        OrbitEmblem(size: 62, accent: theme.accent)

                        floatingBubble("bookmark.fill", x: 76, y: -88, size: 42)
                        floatingBubble("shield.fill", x: -58, y: -58, size: 34)
                        floatingBubble("clock.fill", x: 84, y: 24, size: 32)
                        floatingBubble("folder.fill", x: -28, y: 88, size: 38)
                    }
                    .offset(x: 24)
                }
                .frame(width: 340)
                .frame(maxHeight: .infinity)
            }
            .allowsHitTesting(false)

            // Left editorial column (balanced width, flush card & CTA alignment)
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    if step == 0 {
                        Text(tr("Make Nula\nyours", "Настройте\nNula под себя"))
                            .font(.system(size: 27, weight: .semibold, design: .serif))
                            .lineSpacing(2)
                            .tracking(-0.5)

                        Text(tr("Pick a color and appearance mode. You can change it anytime.",
                                "Выберите цвет и режим оформления. Поменять можно в любой момент."))
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        VStack(alignment: .leading, spacing: 14) {
                            OrbitSegmentedControl(
                                options: [
                                    (tr("System", "Система"), "system"),
                                    (tr("Light", "Светлая"), "light"),
                                    (tr("Dark", "Тёмная"), "dark")
                                ],
                                selection: $appearance
                            )
                            .onChange(of: appearance) { b.app?.appearance() }

                            HStack(spacing: 0) {
                                ForEach(OrbitTheme.allCases) { item in
                                    Button {
                                        withAnimation(.easeOut(duration: 0.2)) { themeRaw = item.rawValue }
                                    } label: {
                                        ZStack {
                                            Circle()
                                                .fill(LinearGradient(colors: item.swatch, startPoint: .topLeading, endPoint: .bottomTrailing))
                                                .frame(width: 24, height: 24)
                                                .overlay(Circle().strokeBorder(Color.white.opacity(0.85), lineWidth: 1))
                                            if theme == item {
                                                Circle().strokeBorder(item.accent, lineWidth: 2).frame(width: 30, height: 30)
                                            }
                                        }
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 32)
                                        .contentShape(Circle())
                                    }
                                    .buttonStyle(.plain)
                                    .help(item.title)
                                }
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity)
                        .background(cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.7).allowsHitTesting(false))
                        .shadow(color: Color.black.opacity(scheme == .dark ? 0.26 : 0.06), radius: 12, y: 4)

                    } else {
                        Text(tr("Bring your\nstuff with you", "Перенесите\nсвои закладки"))
                            .font(.system(size: 27, weight: .semibold, design: .serif))
                            .lineSpacing(2)
                            .tracking(-0.5)

                        Text(tr("Choose a search engine and import bookmarks in one step.",
                                "Выберите поисковик и импортируйте закладки за один шаг."))
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)

                        VStack(spacing: 10) {
                            HStack(spacing: 10) {
                                Image(systemName: "magnifyingglass")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(theme.accent)
                                    .frame(width: 22)
                                Picker("", selection: Binding(get: { b.profile.search }, set: { b.profile.search = $0 })) {
                                    ForEach(engines, id: \.1) { name, url in Text(name).tag(url) }
                                }
                                .labelsHidden()
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .background(cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.7).allowsHitTesting(false))

                            Button {
                                let before = b.profile.bookmarks.count
                                BookmarkHTML.importInto(b)
                                if b.profile.bookmarks.count > before { imported = true }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "safari")
                                        .font(.system(size: 17, weight: .medium))
                                        .foregroundStyle(Color(red: 0.14, green: 0.52, blue: 0.96))
                                    Text(tr("Import HTML Bookmarks", "Импорт закладок (HTML)"))
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: imported ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(imported ? theme.accent : .secondary.opacity(0.45))
                                }
                                .padding(.horizontal, 14)
                                .frame(height: 46)
                                .background(cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.7).allowsHitTesting(false))
                                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(TilePressStyle(scale: 0.985))
                        }
                        .shadow(color: Color.black.opacity(scheme == .dark ? 0.24 : 0.05), radius: 12, y: 4)
                    }

                    Spacer(minLength: 10)

                    // Confident Dia-style full-width dark CTA with crisp SF return glyph
                    Button {
                        if step == 0 {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.88)) { step = 1 }
                        } else {
                            done()
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Text(step == 0 ? tr("Continue", "Продолжить") : tr("Start Browsing", "Начать"))
                                .font(.system(size: 13.5, weight: .semibold))
                            Image(systemName: "return")
                                .font(.system(size: 11, weight: .semibold))
                                .opacity(0.65)
                        }
                        .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(scheme == .dark ? Color.white : Color(red: 0.14, green: 0.15, blue: 0.17))
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(TilePressStyle(scale: 0.985))
                    .keyboardShortcut(.defaultAction)
                }
                .padding(.horizontal, 30)
                .padding(.vertical, 30)
                .frame(width: 344)
                .frame(maxHeight: .infinity)

                Spacer(minLength: 0)
            }

            // Quiet close / skip button in top-right (also handles Escape)
            OrbitButton("xmark", tr("Skip", "Пропустить"), size: 28, weight: .regular) { done() }
                .foregroundStyle(.secondary)
                .keyboardShortcut(.cancelAction)
                .padding(12)
        }
        .ignoresSafeArea()
        .tint(theme.accent)
    }

    private var cardBackground: Color {
        scheme == .dark ? Color.white.opacity(0.075) : Color.white
    }

    private func floatingBubble(_ symbol: String, x: CGFloat, y: CGFloat, size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(scheme == .dark ? Color.white.opacity(0.14) : Color.white.opacity(0.92))
                .frame(width: size, height: size)
                .overlay(Circle().strokeBorder(Color.white.opacity(scheme == .dark ? 0.22 : 1.0), lineWidth: 1))
                .shadow(color: Color.black.opacity(scheme == .dark ? 0.28 : 0.08), radius: 10, y: 4)
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .medium))
                .foregroundStyle(theme.accent.opacity(scheme == .dark ? 0.85 : 0.56))
        }
        .offset(x: x, y: y)
        .allowsHitTesting(false)
    }
}

#if DEBUG
extension OrbitApp {
    func startReview() {
        let temp = FileManager.default.temporaryDirectory.appending(path: "OrbitReview-\(UUID().uuidString).sqlite")
        if let db = try? Database(url: temp), let hub = try? Hub(db: db) {
            normal = hub
            menus()
            appearance()
            present(hub.state.windows[0], hub)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
#endif
