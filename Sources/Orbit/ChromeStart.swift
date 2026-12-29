import SwiftUI
import AppKit

struct ChromeStart: View {
    @ObservedObject var b: Browser
    let id: UUID
    @State private var query = ""
    @State private var suggestionIndex = -1
    @State private var wallpaper: NSImage?
    @State private var dictatingPulse = false
    @FocusState private var focused: Bool

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue

    private var theme: OrbitTheme { OrbitTheme.resolve(themeRaw) }
    private var path: String { b.space.wallpaper }
    private var currentScene: OrbitWallpaper { OrbitWallpaper.from(wallpaperValue: path) ?? .clean }
    private var isDarkCanvas: Bool {
        if b.isPrivate { return scheme == .dark }
        if wallpaper != nil { return true }
        if path == "none" { return scheme == .dark }
        if currentScene.isDarkPhoto { return true }
        return scheme == .dark
    }
    private var hasQuery: Bool { !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private struct StartSuggestion: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let symbol: String
        let url: String?
        let tabID: UUID?
        let calcValue: String?
    }

    private var suggestions: [StartSuggestion] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        var out = [StartSuggestion]()
        var seen = Set<String>()

        var calc = Calculator(q)
        if let value = calc.result() {
            out.append(StartSuggestion(
                id: "calc-\(value)",
                title: "= \(value)",
                subtitle: tr("Copy result", "Скопировать результат"),
                symbol: "equal.circle.fill",
                url: nil,
                tabID: nil,
                calcValue: value
            ))
        }

        for t in b.space.tabs where t.id != id && !t.url.isEmpty {
            if (t.name.localizedCaseInsensitiveContains(q) || t.url.localizedCaseInsensitiveContains(q)), seen.insert(t.url).inserted {
                out.append(StartSuggestion(
                    id: "tab-\(t.id)", title: t.name, subtitle: OrbitKit.cleanHost(t.url),
                    symbol: "rectangle.on.rectangle", url: t.url, tabID: t.id, calcValue: nil
                ))
                if out.count >= 5 { return out }
            }
        }
        for bm in b.profile.bookmarks {
            if (bm.title.localizedCaseInsensitiveContains(q) || bm.url.localizedCaseInsensitiveContains(q)), seen.insert(bm.url).inserted {
                out.append(StartSuggestion(
                    id: "bm-\(bm.id)", title: bm.title, subtitle: OrbitKit.cleanHost(bm.url),
                    symbol: "star", url: bm.url, tabID: nil, calcValue: nil
                ))
                if out.count >= 5 { return out }
            }
        }
        for h in b.profile.history.prefix(300) {
            if (h.title.localizedCaseInsensitiveContains(q) || h.url.localizedCaseInsensitiveContains(q)), seen.insert(h.url).inserted {
                out.append(StartSuggestion(
                    id: "hist-\(h.id)", title: h.title, subtitle: OrbitKit.cleanHost(h.url),
                    symbol: "clock", url: h.url, tabID: nil, calcValue: nil
                ))
                if out.count >= 5 { return out }
            }
        }
        return out
    }

    var body: some View {
        let opts = suggestions
        ZStack(alignment: .topLeading) {
            startBackdrop

            if !b.space.blank {
                if !b.isPrivate && !b.profile.bookmarks.isEmpty {
                    bookmarksStrip
                        .padding(.top, 12)
                        .padding(.leading, 16)
                        .zIndex(2)
                }

                GeometryReader { size in
                    let markSize: CGFloat = size.size.height < 320 ? 52 : 68
                    let gap: CGFloat = size.size.height < 320 ? 14 : 24
                    let heroHeight = markSize + gap + 58
                    let topPad = max(20, round((size.size.height - heroHeight) * 0.5))

                    VStack(spacing: 0) {
                        Spacer().frame(height: topPad)

                        VStack(spacing: 0) {
                            DebossedOrbitMark(size: markSize, darkSurface: isDarkCanvas)
                                .padding(.bottom, gap)

                            diaSearchBar

                            if !opts.isEmpty {
                                suggestionsCard(opts)
                                    .padding(.top, 10)
                                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                            } else if b.isPrivate {
                                Text(tr("History and cookies are not saved after this window closes.",
                                        "История и cookie не сохраняются после закрытия окна."))
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(
                                        isDarkCanvas
                                            ? Color.white.opacity(0.82)
                                            : Color.secondary
                                    )
                                    .multilineTextAlignment(.center)
                                    .padding(.top, 14)
                            }
                        }
                        .frame(maxWidth: 580)
                        .padding(.horizontal, min(36, size.size.width * 0.08))

                        Spacer(minLength: 16)
                    }
                    .frame(width: size.size.width, height: size.size.height, alignment: .top)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.88), value: opts.count)
        .onChange(of: path, initial: true) { loadWallpaper(path) }
        .onAppear {
            if b.tab.id == id && !b.palette && b.preview == nil && b.window?.attachedSheet == nil {
                DispatchQueue.main.async { focused = true }
            }
        }
        .onChange(of: b.addressFocus) {
            if b.tab.id == id && b.tab.url.isEmpty {
                DispatchQueue.main.async {
                    focused = true
                    if let editor = b.window?.firstResponder as? NSTextView, editor.isFieldEditor {
                        editor.selectAll(nil)
                    }
                }
            }
        }
        .onChange(of: b.palette) { if b.palette { focused = false } }
        .onChange(of: query) { suggestionIndex = -1 }
    }

    // MARK: - Backdrop

    @ViewBuilder
    private var startBackdrop: some View {
        if let wallpaper {
            GeometryReader { size in
                Image(nsImage: wallpaper)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.size.width, height: size.size.height)
                    .clipped()
            }
            .allowsHitTesting(false)
            if !b.space.blank {
                LinearGradient(
                    colors: [Color.black.opacity(0.24), Color.black.opacity(0.38)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
            }
        } else if path == "none" && !b.isPrivate {
            OrbitKit.canvas.allowsHitTesting(false)
        } else {
            let scene = OrbitWallpaper.from(wallpaperValue: path) ?? .clean
            OrbitWallpaperCanvas(scene: scene, theme: theme, isPrivate: b.isPrivate)
        }
    }

    // MARK: - Quiet Neutral Dia Bookmarks Strip (never polluted by accent tint)

    private var bookmarksStrip: some View {
        let ink = isDarkCanvas ? Color.white.opacity(0.88) : Color.primary.opacity(0.68)
        return Menu {
            ForEach(b.profile.bookmarks.prefix(24)) { item in
                Button {
                    if b.tab.id != id { b.select(id) }
                    b.navigate(item.url)
                } label: {
                    Text(item.title.isEmpty ? OrbitKit.cleanHost(item.url) : item.title)
                }
            }
            Divider()
            Button(tr("All Bookmarks…", "Все закладки…")) { b.panel = .bookmarks }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "folder")
                    .font(.system(size: 12, weight: .regular))
                Text(tr("Bookmarks", "Закладки"))
                    .font(.system(size: 12.5, weight: .medium))
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .semibold))
                    .opacity(0.65)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 8)
            .frame(height: 26)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .tint(ink)
        .fixedSize()
    }

    // MARK: - Balanced Single-Row Dimensional Dia Search Bar (100% clickable, soft prompt, Voice + Round ↑)

    private var diaSearchBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(.secondary.opacity(0.75))

            TextField("", text: $query, prompt: Text(tr("Search or enter address…", "Поиск или адрес…")).foregroundStyle(.secondary.opacity(0.72)))
                .focused($focused)
                .disableAutocorrection(true)
                .textFieldStyle(.plain)
                .font(.system(size: 15.5))
                .onSubmit { submitSelected() }
                .onExitCommand { focused = false; query = "" }
                .onKeyPress(.downArrow) { moveSelection(1) }
                .onKeyPress(.upArrow) { moveSelection(-1) }

            HStack(spacing: 6) {
                Button {
                    triggerVoiceInput()
                } label: {
                    Image(systemName: "mic")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(dictatingPulse ? theme.accent : .secondary)
                        .frame(width: 32, height: 32)
                        .background(
                            Circle()
                                .fill(dictatingPulse ? theme.accent.opacity(0.14) : Color.clear)
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(TilePressStyle())
                .help(tr("Voice input (Dictation)", "Голосовой ввод"))
                .accessibilityLabel(tr("Voice input", "Голосовой ввод"))

                Button {
                    submitSelected()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(hasQuery ? Color.white : Color.secondary.opacity(0.72))
                        .frame(width: 32, height: 32)
                        .background(
                            Circle()
                                .fill(hasQuery ? theme.accent : Color.primary.opacity(scheme == .dark ? 0.12 : 0.075))
                        )
                        .scaleEffect(!reduceMotion && hasQuery ? 1.04 : 1.0)
                        .contentShape(Circle())
                }
                .buttonStyle(TilePressStyle())
                .disabled(!hasQuery)
                .help(tr("Go", "Перейти"))
                .accessibilityLabel(tr("Go", "Перейти"))
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, 12)
        .frame(height: 58)
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onTapGesture {
            focused = true
        }
        .orbitGlass(
            in: RoundedRectangle(cornerRadius: 20, style: .continuous),
            elevated: true,
            prominent: true
        )
        .overlay {
            if focused {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(theme.accent.opacity(scheme == .dark ? 0.34 : 0.24), lineWidth: 1.0)
                    .allowsHitTesting(false)
            }
        }
        .scaleEffect(!reduceMotion && focused ? 1.005 : 1.0)
        .animation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.86), value: focused)
        .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.82), value: hasQuery)
    }

    private func suggestionsCard(_ list: [StartSuggestion]) -> some View {
        VStack(spacing: 2) {
            ForEach(Array(list.enumerated()), id: \.element.id) { i, item in
                Button {
                    runSuggestion(item)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(item.calcValue != nil ? theme.accent : .secondary)
                            .frame(width: 20)
                        Text(item.title)
                            .font(.system(size: 13.5, weight: .medium))
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Text(item.subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(OrbitButtonStyle(active: i == suggestionIndex, pressScale: 0.988))
            }
        }
        .padding(6)
        .orbitGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous), elevated: true, panel: true)
    }

    // MARK: - Actions

    private func triggerVoiceInput() {
        focused = true
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.20)) {
            dictatingPulse = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            let started = NSApp.sendAction(Selector(("startDictation:")), to: nil, from: nil)
            if !started {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                    let retry = NSApp.sendAction(Selector(("startDictation:")), to: nil, from: nil)
                    if !retry {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { dictatingPulse = false }
                        b.notice = tr("Enable Dictation in System Settings → Keyboard.", "Включите диктовку в Системных настройках → Клавиатура.")
                    }
                }
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { dictatingPulse = false }
                }
            }
        }
    }

    private func moveSelection(_ delta: Int) -> KeyPress.Result {
        let count = suggestions.count
        guard count > 0 else { return .ignored }
        suggestionIndex = max(-1, min(count - 1, suggestionIndex + delta))
        return .handled
    }

    private func submitSelected() {
        let opts = suggestions
        if opts.indices.contains(suggestionIndex) {
            runSuggestion(opts[suggestionIndex])
        } else {
            submit(query)
        }
    }

    private func runSuggestion(_ item: StartSuggestion) {
        if let val = item.calcValue {
            copyText(val)
            b.notice = tr("Copied ", "Скопировано: ") + val
        } else if let tabID = item.tabID {
            b.select(tabID)
        } else if let url = item.url {
            submit(url)
        }
    }

    private func submit(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if b.tab.id != id { b.select(id) }
        b.navigate(text)
    }

    private func loadWallpaper(_ raw: String) {
        guard raw.hasPrefix("/") else { wallpaper = nil; return }
        DispatchQueue.global(qos: .userInitiated).async {
            let img = NSImage(contentsOfFile: raw)
            DispatchQueue.main.async {
                if self.path == raw { self.wallpaper = img }
            }
        }
    }
}

/// 3-column Dia-style pinned square tiles in the expanded sidebar (zero double-box nesting).
struct ChromeFavorites: View {
    @ObservedObject var b: Browser
    let sidebar: Bool
    var target: UUID?
    var lightText = false

    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue
    private var theme: OrbitTheme { OrbitTheme.resolve(themeRaw) }

    var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(minimum: 12), spacing: 8), count: sidebar ? 3 : max(1, min(6, b.space.columns)))
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(b.space.favorites) { item in
                SidebarFavoriteTile(
                    b: b,
                    item: item,
                    target: target,
                    icon: favicon(item),
                    theme: theme
                )
            }
        }
    }

    func favicon(_ item: Entry) -> NSImage? {
        guard let host = URL(string: item.url)?.host else { return nil }
        for tab in b.space.tabs where URL(string: tab.url)?.host == host {
            if let icon = b.page(tab.id)?.icon { return icon }
        }
        return nil
    }
}

private struct SidebarFavoriteTile: View {
    @ObservedObject var b: Browser
    let item: Entry
    let target: UUID?
    let icon: NSImage?
    let theme: OrbitTheme
    @State private var hovered = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var active: Bool { !item.url.isEmpty && b.tab.url == item.url }

    var body: some View {
        Button {
            if let target, target != b.tab.id { b.select(target) }
            if NSEvent.modifierFlags.contains(.command) { b.newTab(item.url, background: true) }
            else { b.navigate(item.url) }
        } label: {
            SiteGlyph(icon: icon, url: item.url, size: 22, title: item.title, bare: true, allowNetwork: !b.isPrivate)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(theme.tileFill(scheme: scheme, active: active, hovered: hovered))
                        .overlay {
                            if active {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(Color.white.opacity(scheme == .dark ? 0.18 : 0.96), lineWidth: 0.85)
                                    .allowsHitTesting(false)
                            }
                        }
                        .shadow(color: active ? Color.black.opacity(scheme == .dark ? 0.25 : 0.07) : .clear, radius: 4, y: 1.5)
                )
                .scaleEffect(!reduceMotion && hovered ? 1.03 : 1)
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(TilePressStyle())
        .onHover { hovered = $0 }
        .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.80), value: hovered)
        .accessibilityLabel(item.title)
        .help(item.title + "\n" + OrbitKit.cleanHost(item.url))
        .contextMenu {
            Button(tr("Open in New Tab", "Открыть в новой вкладке")) { b.newTab(item.url) }
            Button(tr("Rename…", "Переименовать…")) {
                if let name = prompt(tr("Name", "Название"), value: item.title), !name.isEmpty,
                   let index = b.space.favorites.firstIndex(where: { $0.id == item.id }) {
                    b.space.favorites[index].title = name
                }
            }
            Button(tr("Remove", "Убрать")) { b.space.favorites.removeAll { $0.id == item.id } }
        }
        .draggable(item.id.uuidString)
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first, let id = UUID(uuidString: raw),
                  let i = b.space.favorites.firstIndex(where: { $0.id == id }),
                  let j = b.space.favorites.firstIndex(where: { $0.id == item.id }) else { return false }
            var list = b.space.favorites
            let moving = list.remove(at: i)
            list.insert(moving, at: j)
            b.space.favorites = list
            return true
        }
    }
}
