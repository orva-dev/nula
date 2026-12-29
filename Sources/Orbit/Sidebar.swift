import SwiftUI

struct ChromeSidebar: View {
    @ObservedObject var b: Browser
    var floating: Bool = false
    @State private var collapsed = Set<String>()
    @AppStorage("dense") private var dense = false
    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var theme: OrbitTheme { OrbitTheme.resolve(themeRaw) }
    var regular: [Tab] { b.space.tabs.filter { !$0.pinned } }
    private var pinnedTabs: [Tab] { b.space.tabs.filter(\.pinned) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { scroll in
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 3) {
                        if !b.space.favorites.isEmpty {
                            ChromeFavorites(b: b, sidebar: true)
                                .padding(.bottom, 8)
                            Divider().opacity(0.24).padding(.bottom, 6)
                        }

                        if !pinnedTabs.isEmpty {
                            rows(pinnedTabs)
                            Divider().opacity(0.24).padding(.vertical, 5)
                        }

                        ForEach(b.space.folders, id: \.self) { folder in
                            folderHeader(folder)
                            if !collapsed.contains(folder) {
                                rows(regular.filter { $0.folder == folder }, indent: true)
                            }
                        }

                        rows(regular.filter { !b.space.folders.contains($0.folder) })

                        // Subtle "+ New" row directly beneath tabs
                        Button {
                            openNewTab()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "plus")
                                    .font(.system(size: 13.5, weight: .medium))
                                    .frame(width: 19)
                                Text(tr("New", "Новая"))
                                    .font(.system(size: 13.5, weight: .medium))
                                Spacer(minLength: 0)
                            }
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 11)
                            .frame(maxWidth: .infinity)
                            .frame(height: dense ? 34 : 38)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(OrbitButtonStyle(pressScale: 0.985))
                        .padding(.top, 2)
                        .help(tr("New Tab", "Новая вкладка"))
                        .accessibilityLabel(tr("New Tab", "Новая вкладка"))
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, floating ? 10 : 2)
                    .padding(.bottom, 8)
                }
                .onChange(of: b.tab.id, initial: true) {
                    collapsed.remove(b.tab.folder)
                    let target = b.tab.id
                    DispatchQueue.main.async { scroll.scrollTo(target) }
                }
            }

            // Quiet Dia footer: clean 17pt download circle aligned strictly with tab icon rail
            HStack(spacing: 6) {
                Button {
                    b.panel = b.panel == .downloads ? nil : .downloads
                } label: {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(b.panel == .downloads ? theme.accent : .secondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(OrbitButtonStyle(active: b.panel == .downloads))
                .help(tr("Downloads", "Загрузки"))
                .accessibilityLabel(tr("Downloads", "Загрузки"))

                Spacer(minLength: 0)

                if b.spaces.count > 1 {
                    workspaceSwitcher
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 10)
            .padding(.bottom, 8)
            .padding(.top, 4)
        }
        .frame(maxHeight: .infinity)
    }

    private func openNewTab() {
        if let app = b.app {
            app.performCommand("new")
        } else {
            b.newTab()
            DispatchQueue.main.async { b.focusAddress() }
        }
    }

    private var workspaceSwitcher: some View {
        Menu {
            ForEach(b.spaces) { space in
                Button { b.switchSpace(space.id) } label: {
                    Label(space.name + (space.id == b.space.id ? "  ✓" : ""), systemImage: space.icon)
                }
            }
            Divider()
            Button(tr("New Workspace…", "Новое пространство…")) {
                if let name = prompt(tr("Workspace name", "Название пространства")), !name.isEmpty {
                    b.addSpace(name, profileID: b.space.profileID)
                }
            }
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(OrbitKit.accent(b.space.color))
                    .frame(width: 7, height: 7)
                Text(b.space.name)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .frame(height: 26)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .tint(.secondary)
        .fixedSize()
        .help(tr("Switch workspace", "Сменить пространство"))
    }

    func rows(_ tabs: [Tab], indent: Bool = false) -> some View {
        ForEach(tabs) { tab in
            ChromeTabRow(b: b, tab: tab, dense: dense, theme: theme)
                .padding(.leading, indent ? 12 : 0)
                .id(tab.id)
        }
    }

    func folderHeader(_ folder: String) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.85)) {
                if !collapsed.insert(folder).inserted { collapsed.remove(folder) }
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: collapsed.contains(folder) ? "chevron.right" : "chevron.down")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 10)
                Image(systemName: "folder")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(folder)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(OrbitButtonStyle(pressScale: 0.985))
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first, let id = UUID(uuidString: raw), b.space.tabs.contains(where: { $0.id == id }) else { return false }
            b.update(id) { $0.folder = folder; $0.pinned = false }
            collapsed.remove(folder)
            return true
        }
        .contextMenu {
            Button(tr("Rename Folder…", "Переименовать папку…")) {
                guard let name = prompt(tr("Folder name", "Название папки"), value: folder)?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !name.isEmpty, !b.space.folders.contains(name) else { return }
                b.space.folders = b.space.folders.map { $0 == folder ? name : $0 }
                for t in b.space.tabs where t.folder == folder { b.update(t.id) { $0.folder = name } }
            }
            Button(tr("Ungroup", "Убрать папку")) {
                for t in b.space.tabs where t.folder == folder { b.update(t.id) { $0.folder = "" } }
                b.space.folders.removeAll { $0 == folder }
            }
        }
    }
}

/// Smooth tactile scale-on-press button style (default 0.93 for compact tiles, configurable for wide CTAs).
struct TilePressStyle: ButtonStyle {
    var scale: CGFloat = 0.93
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(!reduceMotion && configuration.isPressed ? scale : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.16, dampingFraction: 0.74), value: configuration.isPressed)
    }
}

private struct ChromeTabRow: View {
    @ObservedObject var b: Browser
    var tab: Tab
    var dense: Bool
    var theme: OrbitTheme
    @State private var hovered = false
    @State private var targeted = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var active: Bool { b.tab.id == tab.id }
    var selected: Bool { b.selection.contains(tab.id) || b.space.split == tab.id }
    var page: Page? { b.page(tab.id) }
    var chosen: Set<UUID> { b.selection.contains(tab.id) ? b.selection : [tab.id] }

    var body: some View {
        HStack(spacing: 4) {
            Button(action: activate) {
                HStack(spacing: 10) {
                    ZStack {
                        if page?.loading == true {
                            ProgressView().controlSize(.mini)
                        } else {
                            SiteGlyph(icon: page?.icon, url: tab.url, size: 17, title: tab.name, allowNetwork: !b.isPrivate)
                        }
                    }
                    .frame(width: 19, height: 19)

                    // Smooth Dia right-edge alpha fade WITHOUT "..." and WITHOUT pushing the favicon left
                    Color.clear
                        .frame(height: 20)
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: .leading) {
                            Text(tab.name)
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(active ? Color.primary : Color.primary.opacity(hovered ? 0.90 : 0.76))
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .clipped()
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .black, location: 0),
                                    .init(color: .black, location: 0.84),
                                    .init(color: .clear, location: 1.0)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                }
                .padding(.leading, 11)
                .padding(.trailing, hovered ? 2 : 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tab.name)
            .accessibilityAddTraits(active ? .isSelected : [])

            if let page, page.playing || page.muted {
                OrbitButton(
                    page.muted ? "speaker.slash" : "speaker.wave.2",
                    page.muted ? tr("Unmute", "Включить звук") : tr("Mute", "Выключить звук"),
                    size: 22
                ) { page.mute() }
            }

            if hovered {
                OrbitButton("xmark", tr("Close tab", "Закрыть вкладку"), size: 22) { b.close(tab.id) }
                    .padding(.trailing, 6)
                    .transition(.scale(scale: 0.82).combined(with: .opacity))
            }
        }
        .frame(height: dense ? 34 : 38)
        .background { rowBackground }
        .overlay(alignment: .top) {
            if targeted {
                Capsule().fill(theme.accent).frame(height: 2).padding(.horizontal, 6)
                    .allowsHitTesting(false)
            }
        }
        .onHover { hovered = $0 }
        .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.84), value: hovered)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: active)
        .help(tab.url.isEmpty ? tab.name : tab.name + "\n" + OrbitKit.cleanHost(tab.url))
        .contextMenu { menu }
        .draggable(tab.id.uuidString)
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first, let id = UUID(uuidString: raw), id != tab.id,
                  b.space.tabs.contains(where: { $0.id == id }) else { return false }
            b.update(id) { $0.folder = tab.folder; $0.pinned = tab.pinned }
            b.reorder(id, before: tab.id)
            return true
        } isTargeted: { targeted = $0 }
    }

    @ViewBuilder
    private var rowBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        if active {
            shape
                .fill(
                    LinearGradient(
                        colors: scheme == .dark
                            ? [Color.white.opacity(0.16), Color.white.opacity(0.11)]
                            : [Color.white.opacity(0.96), Color.white.opacity(0.86)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: scheme == .dark
                                ? [Color.white.opacity(0.16), Color.white.opacity(0.04)]
                                : [Color.white, Color.black.opacity(0.07)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.8
                    )
                )
                .shadow(color: Color.black.opacity(scheme == .dark ? 0.26 : 0.075), radius: 5, y: 2)
                .allowsHitTesting(false)
        } else if selected {
            shape
                .fill(theme.accent.opacity(scheme == .dark ? 0.22 : 0.14))
                .overlay(shape.strokeBorder(theme.accent.opacity(0.30), lineWidth: 0.7))
                .allowsHitTesting(false)
        } else if hovered {
            shape
                .fill(scheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.45))
                .allowsHitTesting(false)
        }
    }

    private func activate() {
        let flags = NSEvent.modifierFlags
        if flags.contains(.command) {
            if b.selection.isEmpty { b.selection.insert(b.tab.id) }
            if !b.selection.insert(tab.id).inserted { b.selection.remove(tab.id) }
        } else if flags.contains(.shift),
                  let start = b.space.tabs.firstIndex(where: { $0.id == b.tab.id }),
                  let end = b.space.tabs.firstIndex(where: { $0.id == tab.id }) {
            b.selection = Set(b.space.tabs[min(start, end)...max(start, end)].map(\.id))
        } else {
            b.selection = []
            b.select(tab.id)
        }
    }

    @ViewBuilder var menu: some View {
        if !tab.url.isEmpty {
            Button(b.space.favorites.contains(where: { $0.url == tab.url }) ? tr("Unpin from Favorites", "Убрать из избранного") : tr("Pin to Favorites", "Закрепить в избранном")) {
                if b.space.favorites.contains(where: { $0.url == tab.url }) {
                    b.space.favorites.removeAll { $0.url == tab.url }
                } else {
                    b.space.favorites.append(Entry(title: tab.name, url: tab.url))
                }
            }
        }
        Button(tab.pinned ? tr("Unpin", "Открепить") : tr("Pin", "Закрепить")) { b.update(tab.id) { $0.pinned.toggle() } }
        Button(tr("Rename…", "Переименовать…")) {
            if let alias = prompt(tr("Tab name", "Название вкладки"), value: tab.name) { b.update(tab.id) { $0.alias = alias } }
        }
        Button(tr("Duplicate", "Дублировать")) { b.duplicate(tab.id) }
        if !tab.url.isEmpty {
            Button(tr("Copy Link", "Скопировать ссылку")) { copyText(tab.url) }
            if !active {
                Button(tr("Open in Split View", "Открыть рядом")) { b.toggleSplit(tab.id) }
            }
            Button(tab.protected ? tr("Allow Unloading", "Разрешить выгрузку") : tr("Keep in Memory", "Не выгружать")) {
                b.update(tab.id) { $0.protected.toggle() }
            }
            if !active && !selected && !tab.protected && page?.canDiscard == true {
                Button(tr("Unload Tab", "Выгрузить вкладку")) { b.discard(tab.id) }
            }
        }
        Divider()
        Menu(tr("Move to Folder", "В папку")) {
            if !tab.folder.isEmpty { Button(tr("Remove from Folder", "Убрать из папки")) { place(in: "") } }
            ForEach(b.space.folders, id: \.self) { name in
                Button(name) { place(in: name) }
            }
            Button(tr("New Folder…", "Новая папка…")) {
                if let name = prompt(tr("Folder name", "Название папки")), !name.isEmpty {
                    if !b.space.folders.contains(name) { b.space.folders.append(name) }
                    place(in: name)
                }
            }
        }
        if b.spaces.count > 1 {
            Menu(tr("Move to Workspace", "В пространство")) {
                ForEach(b.spaces.filter { $0.id != b.space.id }) { space in
                    Button(space.name) { b.move(chosen, to: space.id) }
                }
            }
        }
        Button(tr("Move to New Window", "В новое окно")) { b.detach(chosen) }
        Divider()
        Button(chosen.count > 1 ? tr("Close Selected Tabs", "Закрыть выбранные") : tr("Close Tab", "Закрыть вкладку")) {
            for id in chosen { b.close(id) }
        }
        Button(tr("Close Other Tabs", "Закрыть остальные")) {
            let keep = chosen
            for t in b.space.tabs where !keep.contains(t.id) && !t.pinned { b.close(t.id) }
        }
        Button(tr("Reopen Closed Tab", "Вернуть закрытую")) { b.reopen() }.disabled(b.profile.closed.isEmpty)
    }

    func place(in folder: String) {
        for id in chosen { b.update(id) { $0.folder = folder; $0.pinned = false } }
    }
}
