import SwiftUI
import UniformTypeIdentifiers

struct ChromeToolbar: View {
    @ObservedObject var b: Browser
    var width: CGFloat
    @State private var showAppearance = false
    @State private var showExtensions = false
    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue
    @Environment(\.colorScheme) private var scheme

    private var theme: OrbitTheme { OrbitTheme.resolve(themeRaw) }
    private var focus: Bool { b.space.layout == .focus }

    /// Show the clean Dia empty toolbar ONLY when the Start Page search card is actually mounted and idle.
    private var isStartTab: Bool {
        guard b.tab.url.isEmpty, !b.space.blank else { return false }
        if let page = b.current, page.loading || page.error != nil || page.web.url != nil {
            return false
        }
        return true
    }

    var body: some View {
        HStack(spacing: 6) {
            // Exact clearance for macOS .unifiedCompact traffic lights (closeX=12, zoomMaxX=72 -> 82pt gives symmetric 10pt gap)
            WindowGrip().frame(width: 82)

            if focus {
                OrbitButton("arrow.down.right.and.arrow.up.left", tr("Leave Focus", "Выйти из фокуса"), size: 26) { b.run("focus") }
                WindowGrip().frame(maxWidth: .infinity)
                Button {
                    b.palette = true
                } label: {
                    HStack(spacing: 6) {
                        if b.isPrivate { Image(systemName: "eyeglasses").font(.system(size: 11)) }
                        Text(b.tab.url.isEmpty ? b.tab.name : OrbitKit.cleanHost(b.tab.url))
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 26)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .orbitGlass(in: Capsule())
                WindowGrip().frame(maxWidth: .infinity)
                WindowGrip().frame(width: 104)
            } else {
                // Dia-style clean left navigation controls centered on exact 20.0pt axis with traffic lights
                HStack(spacing: 3) {
                    OrbitButton(
                        b.space.right ? "sidebar.right" : "sidebar.left",
                        b.space.layout == .compact ? tr("Pin sidebar", "Закрепить панель") : tr("Hide sidebar", "Скрыть панель"),
                        active: b.space.layout == .standard,
                        size: 28
                    ) { b.run("sidebar") }
                    .foregroundStyle(Color.primary.opacity(0.84))

                    OrbitButton("chevron.left", tr("Back", "Назад"), size: 28, weight: .regular) { b.run("back") }
                        .foregroundStyle(Color.primary.opacity(0.76))
                        .disabled(b.current?.canBack != true)

                    OrbitButton("chevron.right", tr("Forward", "Вперёд"), size: 28, weight: .regular) { b.run("forward") }
                        .foregroundStyle(Color.primary.opacity(0.76))
                        .disabled(b.current?.canForward != true)

                    OrbitButton(
                        b.current?.loading == true ? "xmark" : "arrow.clockwise",
                        b.current?.loading == true ? tr("Stop", "Остановить") : tr("Reload", "Обновить"),
                        size: 28,
                        weight: .regular
                    ) {
                        if b.current?.loading == true { b.current?.stop() }
                        else { b.run("reload") }
                    }
                    .foregroundStyle(Color.primary.opacity(0.76))
                    .disabled(isStartTab && b.current?.loading != true)
                }

                WindowGrip().frame(minWidth: 8, maxWidth: .infinity)

                if !isStartTab {
                    ChromeAddress(b: b, theme: theme)
                        .frame(minWidth: 160, idealWidth: min(560, max(200, width - 460)), maxWidth: 560)
                        .layoutPriority(1)
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    WindowGrip().frame(minWidth: 8, maxWidth: .infinity)
                }

                // Quiet neutral right-side controls
                HStack(spacing: 4) {
                    if b.isPrivate {
                        HStack(spacing: 5) {
                            Image(systemName: "eyeglasses").font(.system(size: 11, weight: .semibold))
                            Text(tr("Private", "Приватно")).font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(Color.primary.opacity(0.84))
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .orbitGlass(in: Capsule(), tint: Color.indigo.opacity(0.18))
                    }

                    if b.space.split != nil {
                        OrbitButton("rectangle.split.2x1", tr("Exit split view", "Выйти из разделения"), active: true, size: 28) {
                            b.toggleSplit()
                        }
                    }

                    OrbitButton("puzzlepiece.extension", tr("Extensions", "Расширения"), active: showExtensions, size: 28, weight: .regular) {
                        showExtensions.toggle()
                    }
                    .foregroundStyle(Color.primary.opacity(0.74))
                    .popover(isPresented: $showExtensions, arrowEdge: .bottom) {
                        OrbitExtensionsPopover(b: b)
                    }

                    if !b.isPrivate {
                        OrbitButton("paintbrush", tr("Appearance", "Оформление"), active: showAppearance, size: 28, weight: .regular) {
                            showAppearance.toggle()
                        }
                        .foregroundStyle(Color.primary.opacity(0.74))
                        .popover(isPresented: $showAppearance, arrowEdge: .bottom) {
                            OrbitAppearancePopover(b: b)
                        }
                    }

                    OrbitButton(
                        "books.vertical",
                        tr("Library", "Закладки и история"),
                        active: b.panel != nil,
                        size: 28,
                        weight: .regular
                    ) {
                        b.panel = b.panel == nil ? .bookmarks : nil
                    }
                    .foregroundStyle(Color.primary.opacity(0.74))

                    actions
                }

                Color.clear.frame(width: 8)
            }
        }
        .frame(height: OrbitKit.titleHeight)
        .zIndex(4)
    }

    var actions: some View {
        Menu {
            Button(tr("New Tab", "Новая вкладка")) {
                if let app = b.app { app.performCommand("new") }
                else { b.newTab(); DispatchQueue.main.async { b.focusAddress() } }
            }
            Button(tr("New Window", "Новое окно")) { b.newWindow(privateMode: false) }
            Button(tr("New Private Window", "Приватное окно")) { b.newWindow(privateMode: true) }
            Divider()
            Button(b.space.split == nil ? tr("Split View", "Разделить экран") : tr("Exit Split View", "Выйти из разделения")) {
                b.toggleSplit()
            }
            Button(tr("Focus Mode", "Режим фокуса")) { b.run("focus") }
            Button(tr("Switch Sidebar Side", "Перенести панель")) { b.space.right.toggle() }
            Divider()
            if !b.tab.url.isEmpty {
                Button(b.space.favorites.contains(where: { $0.url == b.tab.url }) ? tr("Unpin from Favorites", "Убрать из избранного") : tr("Pin to Favorites", "Закрепить в избранном")) {
                    b.favorite()
                }
                Button(tr("Copy Link", "Скопировать ссылку")) { b.run("copy") }
                Button(tr("Find on Page", "Найти на странице")) { b.run("find") }
                Button(tr("Print…", "Печать…")) { b.run("print") }
                Divider()
            }
            Button(tr("Bookmarks", "Закладки")) { b.panel = .bookmarks }
            Button(tr("History", "История")) { b.panel = .history }
            Button(tr("Downloads", "Загрузки")) { b.panel = .downloads }
            Button(tr("Commands…", "Команды…")) { b.palette = true }
            Divider()
            Button(tr("Settings…", "Настройки…")) { b.settings() }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.primary.opacity(0.74))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .tint(Color.primary.opacity(0.74))
        .fixedSize()
        .help(tr("More", "Меню"))
        .accessibilityLabel(tr("Browser actions", "Меню браузера"))
    }
}

/// Minimal appearance popover: strictly Mode + Color Theme + Wallpapers (zero bloat, full-width alignment).
struct OrbitAppearancePopover: View {
    @ObservedObject var b: Browser
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue

    private var theme: OrbitTheme { OrbitTheme.resolve(themeRaw) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("Appearance", "Оформление"))
                .font(.system(size: 15, weight: .semibold))

            // Custom monochrome frosted segmented control (flush full width, zero loud Apple-blue pill)
            OrbitSegmentedControl(
                options: [
                    (tr("System", "Система"), "system"),
                    (tr("Light", "Светлая"), "light"),
                    (tr("Dark", "Тёмная"), "dark")
                ],
                selection: $appearance
            )
            .onChange(of: appearance) { b.app?.appearance() }

            // Color themes distributed evenly across full width
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("Color", "Цвет"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                HStack(spacing: 0) {
                    ForEach(OrbitTheme.allCases) { item in
                        Button {
                            withAnimation(.easeOut(duration: 0.2)) {
                                themeRaw = item.rawValue
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(LinearGradient(colors: item.swatch, startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 26, height: 26)
                                    .overlay(Circle().strokeBorder(Color.white.opacity(0.75), lineWidth: 1))
                                if theme == item {
                                    Circle()
                                        .strokeBorder(item.accent, lineWidth: 2)
                                        .frame(width: 32, height: 32)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 34)
                            .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help(item.title)
                        .accessibilityLabel(item.title)
                    }
                }
            }

            // Wallpapers (rasterize: false for lightweight swatch previews)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(tr("Wallpaper", "Обои"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        pickPhoto()
                    } label: {
                        Text(tr("Photo…", "Своё фото…"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 10)
                            .frame(height: 24)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(scheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.06))
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(TilePressStyle())
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(OrbitWallpaper.allCases) { wp in
                        let active = (OrbitWallpaper.from(wallpaperValue: b.space.wallpaper) == wp) && !b.space.wallpaper.hasPrefix("/")
                        Button {
                            b.space.wallpaper = wp.storageValue
                            b.space.blank = false
                        } label: {
                            VStack(spacing: 4) {
                                OrbitWallpaperCanvas(scene: wp, theme: theme, rasterize: false)
                                    .frame(height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(active ? theme.accent : Color.primary.opacity(0.11), lineWidth: active ? 1.8 : 0.6)
                                    }
                                Text(wp.title)
                                    .font(.system(size: 10.5, weight: active ? .semibold : .medium))
                                    .foregroundStyle(active ? Color.primary : Color.secondary)
                                    .lineLimit(1)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(18)
        .frame(width: 312)
    }

    private func pickPhoto() {
        dismiss()
        DispatchQueue.main.async {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.image]
            panel.allowsMultipleSelection = false
            panel.canChooseDirectories = false
            if panel.runModal() == .OK, let url = panel.url {
                b.space.wallpaper = url.path
                b.space.blank = false
            }
        }
    }
}

private struct ChromeSuggestion: Identifiable {
    let id: String
    var entry: Entry
    var symbol: String
    var tab: UUID?
    var calcValue: String?
}

private struct ChromeAddress: View {
    @ObservedObject var b: Browser
    let theme: OrbitTheme
    @State private var draft = ""
    @State private var index: Int = -1
    @State private var hovered = false
    @State private var showSuggestions = false
    @FocusState private var focused: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var url: URL? { URL(string: b.tab.url) }
    private var bookmarked: Bool { b.profile.bookmarks.contains { $0.url == b.tab.url } }
    private var placeholder: String { tr("Search or enter website", "Поиск или адрес сайта") }
    private var isInsecureHTTP: Bool {
        guard let url, url.scheme == "http", let host = url.host else { return false }
        return !["localhost", "127.0.0.1", "::1"].contains(host)
    }

    private var suggestions: [ChromeSuggestion] {
        let query = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (focused || showSuggestions) && !query.isEmpty && query != b.tab.url else { return [] }
        var result = [ChromeSuggestion]()
        var seen = Set<String>()

        var calc = Calculator(query)
        if let value = calc.result() {
            result.append(ChromeSuggestion(
                id: "calc-\(value)",
                entry: Entry(title: "= \(value)", url: tr("Press Return to copy", "Enter - скопировать")),
                symbol: "equal.circle",
                calcValue: value
            ))
        }

        func add(_ id: String, _ entry: Entry, _ symbol: String, tab: UUID? = nil) {
            guard !entry.url.isEmpty,
                  entry.url.localizedCaseInsensitiveContains(query) || entry.title.localizedCaseInsensitiveContains(query),
                  seen.insert(entry.url).inserted else { return }
            result.append(ChromeSuggestion(id: id, entry: entry, symbol: symbol, tab: tab))
        }

        for t in b.space.tabs where t.id != b.tab.id {
            add("tab-\(t.id)", Entry(id: t.id, title: t.name, url: t.url), "rectangle.on.rectangle", tab: t.id)
            if result.count == 6 { return result }
        }
        for entry in b.profile.bookmarks {
            add("bm-\(entry.id)", entry, "bookmark")
            if result.count == 6 { return result }
        }
        for entry in b.profile.history.prefix(500) {
            add("hist-\(entry.id)", entry, "clock")
            if result.count == 6 { return result }
        }
        return result
    }

    var body: some View {
        HStack(spacing: 8) {
            if isInsecureHTTP {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.orange)
                    .help(tr("Not secure (HTTP)", "Незащищённое соединение"))
            } else {
                Image(systemName: focused ? "magnifyingglass" : "lock.fill")
                    .font(.system(size: focused ? 12 : 10, weight: .medium))
                    .foregroundStyle(.secondary.opacity(0.8))
            }

            TextField("", text: $draft, prompt: Text(placeholder).foregroundStyle(.secondary.opacity(0.75)))
                .textFieldStyle(.plain)
                .focused($focused)
                .disableAutocorrection(true)
                .font(.system(size: 13))
                .opacity(focused ? 1 : 0)
                .allowsHitTesting(focused)
                .overlay(alignment: .leading) {
                    if !focused {
                        addressLabel
                    }
                }
                .onSubmit { submit(index) }
                .onExitCommand { focused = false; showSuggestions = false }
                .onKeyPress(.downArrow) { moveSelection(1) }
                .onKeyPress(.upArrow) { moveSelection(-1) }

            if !focused {
                OrbitButton(
                    bookmarked ? "star.fill" : "star",
                    bookmarked ? tr("Remove bookmark", "Удалить закладку") : tr("Bookmark", "В закладки"),
                    size: 24
                ) { b.bookmark() }
                .foregroundStyle(bookmarked ? theme.accent : .secondary)
            } else if !draft.isEmpty {
                OrbitButton("xmark.circle.fill", tr("Clear", "Очистить"), size: 22) { draft = "" }
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 5)
        .frame(height: 30)
        .contentShape(Capsule())
        .onTapGesture {
            if !focused { begin() }
        }
        .orbitGlass(in: Capsule(), prominent: focused || hovered)
        .overlay {
            if focused {
                Capsule()
                    .strokeBorder(theme.accent.opacity(0.75), lineWidth: 1.4)
                    .allowsHitTesting(false)
            } else if contrast == .increased {
                Capsule()
                    .strokeBorder(OrbitKit.separator, lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
        .onHover { hovered = $0 }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: focused)
        .overlay(alignment: .top) {
            let options = suggestions
            if !options.isEmpty {
                VStack(spacing: 2) {
                    ForEach(Array(options.enumerated()), id: \.element.id) { i, item in
                        Button { submit(i) } label: {
                            HStack(spacing: 10) {
                                Image(systemName: item.symbol)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(item.calcValue != nil ? theme.accent : .secondary)
                                    .frame(width: 20)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.entry.title)
                                        .font(.system(size: 13, weight: .medium))
                                        .lineLimit(1)
                                    Text(item.entry.url)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                        }
                        .buttonStyle(OrbitButtonStyle(active: i == index, pressScale: 0.988))
                    }
                }
                .padding(6)
                .orbitGlass(in: RoundedRectangle(cornerRadius: 14, style: .continuous), elevated: true, panel: true)
                .fixedSize(horizontal: false, vertical: true)
                .offset(y: 36)
            }
        }
        .onChange(of: b.addressFocus) { begin() }
        .onChange(of: b.tab.id) { focused = false; showSuggestions = false; draft = b.tab.url }
        .onChange(of: b.tab.url, initial: true) { if !focused { draft = b.tab.url } }
        .onChange(of: b.palette) { if b.palette { focused = false; showSuggestions = false } }
        .onChange(of: draft) { index = -1 }
        .onChange(of: focused) {
            if focused {
                showSuggestions = true
            } else {
                // Defer teardown so any click on a suggestion row completes before the dropdown unmounts
                DispatchQueue.main.async {
                    if !focused {
                        showSuggestions = false
                        draft = b.tab.url
                        index = -1
                    }
                }
            }
        }
    }

    private var addressLabel: some View {
        let host = OrbitKit.cleanHost(b.tab.url)
        let origin = OrbitKit.origin(url)
        let path = b.tab.url.hasPrefix(origin) ? String(b.tab.url.dropFirst(origin.count)) : ""
        return HStack(spacing: 0) {
            Text(host.isEmpty ? b.tab.url : host)
                .fontWeight(.medium)
                .truncationMode(.middle)
                .layoutPriority(1)
            if !path.isEmpty && path != "/" {
                Text(path).foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .font(.system(size: 13))
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(b.tab.url)
    }

    private func begin() {
        draft = b.tab.url
        showSuggestions = true
        focused = true
        DispatchQueue.main.async {
            if let editor = b.window?.firstResponder as? NSTextView, editor.isFieldEditor, editor.string == draft {
                editor.selectAll(nil)
            }
        }
    }

    private func moveSelection(_ delta: Int) -> KeyPress.Result {
        let count = suggestions.count
        guard count > 0 else { return .ignored }
        index = max(-1, min(count - 1, index + delta))
        return .handled
    }

    private func submit(_ index: Int) {
        let options = suggestions
        let text = draft
        focused = false
        showSuggestions = false
        if options.indices.contains(index) {
            let item = options[index]
            if let val = item.calcValue {
                copyText(val)
                b.notice = tr("Copied ", "Скопировано: ") + val
            } else if let tab = item.tab {
                b.select(tab)
            } else {
                b.navigate(item.entry.url)
            }
        } else {
            b.navigate(text)
        }
    }
}
