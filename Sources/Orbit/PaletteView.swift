import SwiftUI
import AppKit

struct PaletteView: View {
    @ObservedObject var b: Browser
    @State private var query = ""
    @State private var index = 0
    @FocusState private var focused: Bool
    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue
    @Environment(\.colorScheme) private var scheme

    private var theme: OrbitTheme { OrbitTheme.resolve(themeRaw) }

    private struct Item: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let symbol: String
        let shortcut: String
        let accent: Bool
        let run: () -> Void
    }

    private static let everydayCommandIDs: Set<String> = [
        "new", "private", "sidebar", "split", "focus", "library", "history", "downloads", "bookmark", "settings"
    ]

    private var items: [Item] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var list = [Item]()

        if !q.isEmpty {
            var calc = Calculator(q)
            if let value = calc.result() {
                list.append(Item(
                    id: "calc-\(value)",
                    title: "= \(value)",
                    subtitle: tr("Copy result", "Скопировать результат"),
                    symbol: "equal.circle.fill",
                    shortcut: "↩",
                    accent: true
                ) {
                    copyText(value)
                    b.notice = tr("Copied ", "Скопировано: ") + value
                })
            }
        }

        // Workspaces
        for space in b.spaces where space.id != b.space.id {
            if q.isEmpty || space.name.localizedCaseInsensitiveContains(q) {
                list.append(Item(
                    id: "space-\(space.id)",
                    title: space.name,
                    subtitle: tr("Workspace", "Пространство"),
                    symbol: space.icon,
                    shortcut: "",
                    accent: false
                ) { b.switchSpace(space.id) })
            }
        }

        // Open tabs in current workspace
        for tab in b.space.tabs where tab.id != b.tab.id {
            if q.isEmpty || tab.name.localizedCaseInsensitiveContains(q) || tab.url.localizedCaseInsensitiveContains(q) {
                let host = OrbitKit.cleanHost(tab.url)
                list.append(Item(
                    id: "tab-\(tab.id)",
                    title: tab.name,
                    subtitle: host.isEmpty ? tr("Open tab", "Открытая вкладка") : host,
                    symbol: "rectangle.on.rectangle",
                    shortcut: "",
                    accent: false
                ) { b.select(tab.id) })
            }
        }

        // Commands: keep default empty state clean & human, show full catalog when searching.
        for (groupName, actions) in Action.groups {
            for action in actions {
                if q.isEmpty && !Self.everydayCommandIDs.contains(action.id) { continue }
                if q.isEmpty || action.title.localizedCaseInsensitiveContains(q) || groupName.localizedCaseInsensitiveContains(q) || action.id.localizedCaseInsensitiveContains(q) {
                    list.append(Item(
                        id: "cmd-\(action.id)",
                        title: action.title,
                        subtitle: "",
                        symbol: symbol(for: action.id),
                        shortcut: shortcutLabel(action),
                        accent: false
                    ) {
                        b.app?.performCommand(action.id)
                    })
                }
            }
        }

        if !q.isEmpty {
            var seen = Set<String>()
            for bm in b.profile.bookmarks where bm.title.localizedCaseInsensitiveContains(q) || bm.url.localizedCaseInsensitiveContains(q) {
                guard seen.insert(bm.url).inserted else { continue }
                list.append(Item(
                    id: "bm-\(bm.id)",
                    title: bm.title,
                    subtitle: OrbitKit.cleanHost(bm.url),
                    symbol: "star",
                    shortcut: "",
                    accent: false
                ) { b.navigate(bm.url) })
                if list.count > 20 { break }
            }
            for h in b.profile.history.prefix(400) where h.title.localizedCaseInsensitiveContains(q) || h.url.localizedCaseInsensitiveContains(q) {
                guard seen.insert(h.url).inserted else { continue }
                list.append(Item(
                    id: "hist-\(h.id)",
                    title: h.title,
                    subtitle: OrbitKit.cleanHost(h.url),
                    symbol: "clock",
                    shortcut: "",
                    accent: false
                ) { b.navigate(h.url) })
                if list.count > 26 { break }
            }
            if b.searchURL(q) != nil {
                list.append(Item(
                    id: "nav-\(q)",
                    title: tr("Search or open ", "Найти или открыть ") + "«\(q)»",
                    subtitle: "",
                    symbol: "magnifyingglass",
                    shortcut: "↩",
                    accent: true
                ) { b.navigate(q) })
            }
        }

        return Array(list.prefix(10))
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(scheme == .dark ? 0.36 : 0.16)
                .ignoresSafeArea()
                .onTapGesture { close() }

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                        .font(.system(size: 15, weight: .medium))
                    TextField(tr("Search tabs, bookmarks, or commands", "Поиск вкладок, закладок и команд"), text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                        .focused($focused)
                        .disableAutocorrection(true)
                        .onSubmit { executeSelected() }
                        .onExitCommand { close() }
                        .onKeyPress(.downArrow) { move(1) }
                        .onKeyPress(.upArrow) { move(-1) }
                    if !query.isEmpty {
                        OrbitButton("xmark.circle.fill", tr("Clear", "Очистить"), size: 22) { query = "" }
                            .foregroundStyle(.secondary)
                    }
                    OrbitButton("xmark", tr("Close", "Закрыть"), size: 24) { close() }
                        .keyboardShortcut(.cancelAction)
                }
                .padding(.horizontal, 16)
                .frame(height: 50)

                Divider().opacity(0.35)

                let visible = items
                if visible.isEmpty {
                    Text(tr("Nothing found", "Ничего не найдено"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(visible.enumerated()), id: \.element.id) { i, item in
                                Button {
                                    close()
                                    item.run()
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: item.symbol)
                                            .font(.system(size: 13.5, weight: .medium))
                                            .foregroundStyle(item.accent ? theme.accent : .secondary)
                                            .frame(width: 22)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(item.title)
                                                .font(.system(size: 13.5, weight: .medium))
                                                .lineLimit(1)
                                            if !item.subtitle.isEmpty {
                                                Text(item.subtitle)
                                                    .font(.system(size: 11.5))
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                                    .truncationMode(.middle)
                                            }
                                        }
                                        Spacer(minLength: 0)
                                        if !item.shortcut.isEmpty {
                                            Text(item.shortcut)
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundStyle(.secondary)
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 3)
                                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                                        }
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(OrbitButtonStyle(active: i == index, pressScale: 0.988))
                            }
                        }
                        .padding(7)
                    }
                    .frame(maxHeight: 372)
                }
            }
            .frame(maxWidth: 540)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .orbitGlass(in: RoundedRectangle(cornerRadius: 18, style: .continuous), elevated: true, panel: true)
            .onTapGesture {}
            .padding(.top, 76)
            .padding(.horizontal, 24)
        }
        .onAppear {
            index = 0
            DispatchQueue.main.async { focused = true }
        }
        .onChange(of: query) { index = 0 }
    }

    private func close() { b.palette = false }

    private func move(_ delta: Int) -> KeyPress.Result {
        let count = items.count
        guard count > 0 else { return .ignored }
        index = (index + count + delta) % count
        return .handled
    }

    private func executeSelected() {
        let visible = items
        if visible.indices.contains(index) {
            let action = visible[index].run
            close()
            action()
        } else if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let text = query
            close()
            b.navigate(text)
        }
    }

    private func shortcutLabel(_ action: Action) -> String {
        guard !action.effective.isEmpty else { return "" }
        var out = ""
        if action.flags.contains(.control) { out += "⌃" }
        if action.flags.contains(.option) { out += "⌥" }
        if action.flags.contains(.shift) { out += "⇧" }
        if action.flags.contains(.command) { out += "⌘" }
        return out + action.effective.uppercased()
    }

    private func symbol(for id: String) -> String {
        switch id {
        case "new": return "plus.square"
        case "window": return "macwindow.badge.plus"
        case "private": return "eyeglasses"
        case "reopen", "restore": return "arrow.uturn.backward"
        case "close", "closeWindow": return "xmark.square"
        case "sidebar": return "sidebar.left"
        case "focus": return "arrow.up.left.and.arrow.down.right"
        case "split": return "rectangle.split.2x1"
        case "find": return "magnifyingglass"
        case "bookmark", "library": return "star"
        case "history": return "clock"
        case "downloads": return "arrow.down.circle"
        case "settings": return "gearshape"
        case "inspect", "source": return "chevron.left.forwardslash.chevron.right"
        case "clear": return "trash"
        case "resources": return "memorychip"
        default: return "command"
        }
    }
}
