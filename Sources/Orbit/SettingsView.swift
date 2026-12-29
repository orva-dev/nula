import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var b: Browser
    @State private var section: Section = .general
    @State private var history: [Section] = [.general]
    @State private var historyIndex: Int = 0
    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue
    @AppStorage("language") private var language: String = "auto"
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var theme: OrbitTheme { OrbitTheme.resolve(themeRaw) }

    enum Section: String, CaseIterable, Identifiable {
        case general, appearance, tabs, extensions, privacy, spaces, shortcuts, about
        var id: String { rawValue }
        var title: String {
            switch self {
            case .general: return tr("General", "Основные")
            case .appearance: return tr("Appearance", "Оформление")
            case .tabs: return tr("Tabs", "Вкладки")
            case .extensions: return tr("Extensions", "Расширения")
            case .privacy: return tr("Privacy", "Приватность")
            case .spaces: return tr("Workspaces", "Пространства")
            case .shortcuts: return tr("Shortcuts", "Клавиши")
            case .about: return tr("About", "О браузере")
            }
        }
        var symbol: String {
            switch self {
            case .general: return "gearshape"
            case .appearance: return "paintbrush"
            case .tabs: return "square.on.square"
            case .extensions: return "puzzlepiece.extension"
            case .privacy: return "shield"
            case .spaces: return "square.3.layers.3d"
            case .shortcuts: return "keyboard"
            case .about: return "info.circle"
            }
        }
    }

    private let primaryGroup: [Section] = [.general, .appearance, .tabs, .extensions, .privacy, .spaces]
    private let secondaryGroup: [Section] = [.shortcuts, .about]

    var body: some View {
        let _ = language
        HStack(spacing: 0) {
            // Left Dia-style sidebar with clean traffic-light clearance
            VStack(alignment: .leading, spacing: 18) {
                VStack(spacing: 2) {
                    ForEach(primaryGroup) { item in
                        SettingsSidebarRow(item: item, active: section == item, accent: theme.accent) {
                            select(item)
                        }
                    }
                }

                VStack(spacing: 2) {
                    ForEach(secondaryGroup) { item in
                        SettingsSidebarRow(item: item, active: section == item, accent: theme.accent) {
                            select(item)
                        }
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.top, 46)
            .padding(.bottom, 14)
            .frame(width: 214)
            .background(scheme == .dark ? Color(red: 0.10, green: 0.105, blue: 0.12) : Color(red: 0.955, green: 0.96, blue: 0.97))

            Divider().opacity(0.45)

            // Right clean detail canvas with back/forward pill header & drag grip
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    HStack(spacing: 2) {
                        Button { goBack() } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 12, weight: .semibold))
                                .frame(width: 26, height: 26)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(historyIndex <= 0)
                        .opacity(historyIndex <= 0 ? 0.3 : 0.85)

                        Button { goForward() } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .frame(width: 26, height: 26)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(historyIndex >= history.count - 1)
                        .opacity(historyIndex >= history.count - 1 ? 0.3 : 0.85)
                    }
                    .padding(.horizontal, 4)
                    .frame(height: 30)
                    .background(Color.primary.opacity(scheme == .dark ? 0.08 : 0.045), in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.6).allowsHitTesting(false))

                    Text(section.title)
                        .font(.system(size: 16, weight: .semibold))
                        .tracking(-0.2)

                    WindowGrip().frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 24)
                .frame(height: OrbitKit.titleHeight)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 22) {
                        content
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 620, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .background(scheme == .dark ? Color(red: 0.075, green: 0.08, blue: 0.095) : Color.white)
        }
        .ignoresSafeArea()
        .tint(theme.accent)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: section)
    }

    private func select(_ next: Section) {
        guard next != section else { return }
        if historyIndex < history.count - 1 {
            history.removeSubrange((historyIndex + 1)...)
        }
        history.append(next)
        historyIndex = history.count - 1
        section = next
    }

    private func goBack() {
        guard historyIndex > 0 else { return }
        historyIndex -= 1
        section = history[historyIndex]
    }

    private func goForward() {
        guard historyIndex < history.count - 1 else { return }
        historyIndex += 1
        section = history[historyIndex]
    }

    @ViewBuilder private var content: some View {
        switch section {
        case .general: GeneralSettings(b: b, theme: theme)
        case .appearance: AppearanceSettings(b: b, theme: theme)
        case .tabs: TabsSettings(b: b, theme: theme)
        case .extensions: ExtensionsSettings(b: b)
        case .privacy: PrivacySettings(b: b, theme: theme)
        case .spaces: SpacesSettings(b: b, theme: theme)
        case .shortcuts: ShortcutsSettings()
        case .about: AboutSettings(theme: theme)
        }
    }
}

private struct SettingsSidebarRow: View {
    let item: SettingsView.Section
    let active: Bool
    let accent: Color
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: item.symbol)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(active ? Color.white : Color.secondary)
                    .frame(width: 20)
                Text(item.title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(active ? Color.white : Color.primary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(active ? accent : (hovered ? Color.primary.opacity(0.055) : Color.clear))
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

// MARK: - Dia-style Soft Settings Primitives

private struct SettingsSection<Content: View>: View {
    let title: String
    var footer: String? = nil
    @ViewBuilder var content: () -> Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .padding(.leading, 4)

            VStack(spacing: 0) {
                content()
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(scheme == .dark ? Color.white.opacity(0.055) : Color.black.opacity(0.036))
            )

            if let footer {
                Text(footer)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
                    .padding(.top, 2)
            }
        }
    }
}

private struct SettingsRow<Control: View>: View {
    var icon: String? = nil
    var iconColor: Color = .blue
    let title: String
    var divider: Bool = false
    @ViewBuilder var control: () -> Control

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                if let icon {
                    ZStack {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(iconColor)
                            .frame(width: 26, height: 26)
                        Image(systemName: icon)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
                Text(title)
                    .font(.system(size: 13.5))
                    .foregroundStyle(.primary)
                Spacer(minLength: 12)
                control()
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 46)

            if divider {
                Divider()
                    .opacity(0.28)
                    .padding(.leading, icon != nil ? 52 : 14)
            }
        }
    }
}

private struct SoftPillButton: View {
    let title: String
    var role: ButtonRole? = nil
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(role: role, action: action) {
            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(role == .destructive ? Color.red : Color.primary)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(scheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.06))
                )
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(TilePressStyle(scale: 0.96))
    }
}

/// Calm monochrome dropdown pill matching Dia's settings controls (no loud blue Apple tint).
private struct SoftMenuPicker<Value: Hashable>: View {
    let options: [(title: String, value: Value)]
    @Binding var selection: Value
    var onSelect: ((Value) -> Void)? = nil
    @Environment(\.colorScheme) private var scheme

    private var currentTitle: String {
        options.first(where: { $0.value == selection })?.title ?? ""
    }

    var body: some View {
        Menu {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                Button {
                    selection = option.value
                    onSelect?(option.value)
                } label: {
                    Text(option.title + (selection == option.value ? "  ✓" : ""))
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(currentTitle)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.primary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 11)
            .frame(height: 28)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .tint(.primary)
        .fixedSize()
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(scheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.06))
        )
    }
}

private struct SoftTextField: View {
    let placeholder: String
    @Binding var text: String
    var width: CGFloat = 200
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(.tertiary))
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .padding(.horizontal, 10)
            .frame(width: width, height: 28)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(scheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
            )
    }
}

// MARK: - Sections

private struct GeneralSettings: View {
    @ObservedObject var b: Browser
    let theme: OrbitTheme
    @AppStorage("language") private var language = "auto"
    @AppStorage("freshStart") private var freshStart = false

    private let presets: [(String, String)] = [
        ("Google", "https://www.google.com/search?q=%s"),
        ("Yandex", "https://ya.ru/search/?text=%s"),
        ("DuckDuckGo", "https://duckduckgo.com/?q=%s"),
        ("Kagi", "https://kagi.com/search?q=%s"),
        ("Startpage", "https://www.startpage.com/sp/search?query=%s")
    ]

    var body: some View {
        SettingsSection(title: tr("Search & Language", "Поиск и язык")) {
            SettingsRow(icon: "magnifyingglass", iconColor: Color(red: 0.16, green: 0.52, blue: 0.96), title: tr("Search engine", "Поисковая система"), divider: true) {
                SoftMenuPicker(
                    options: presets.map { ($0.0, $0.1) },
                    selection: Binding(get: { b.profile.search }, set: { b.profile.search = $0 })
                )
            }

            SettingsRow(icon: "globe", iconColor: Color(red: 0.36, green: 0.44, blue: 0.92), title: tr("Interface language", "Язык интерфейса")) {
                SoftMenuPicker(
                    options: [
                        (tr("System", "Системный"), "auto"),
                        ("English", "en"),
                        ("Русский", "ru")
                    ],
                    selection: $language
                ) { _ in b.app?.menus() }
            }
        }

        SettingsSection(title: tr("Startup", "Запуск")) {
            SettingsRow(icon: "sun.max.fill", iconColor: Color(red: 0.94, green: 0.62, blue: 0.18), title: tr("Start with a clean window", "Открывать чистое окно при запуске"), divider: true) {
                Toggle("", isOn: $freshStart).labelsHidden().toggleStyle(.switch).controlSize(.small)
            }

            SettingsRow(icon: "house.fill", iconColor: Color(red: 0.14, green: 0.66, blue: 0.52), title: tr("Home page", "Домашняя страница")) {
                SoftTextField(
                    placeholder: "https://",
                    text: Binding(get: { b.profile.homepage }, set: { b.profile.homepage = $0 })
                )
            }
        }

        SettingsSection(title: tr("Downloads", "Загрузки")) {
            SettingsRow(icon: "arrow.down.circle.fill", iconColor: Color(red: 0.12, green: 0.56, blue: 0.88), title: tr("Ask where to save each file", "Спрашивать папку перед сохранением"), divider: true) {
                Toggle("", isOn: Binding(get: { b.profile.askDownload }, set: { b.profile.askDownload = $0 }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            SettingsRow(icon: "folder.fill", iconColor: Color(red: 0.34, green: 0.58, blue: 0.88), title: tr("Download folder", "Папка загрузок")) {
                HStack(spacing: 10) {
                    Text(Downloads.folderName(b.profile.downloadFolder))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    SoftPillButton(title: tr("Choose…", "Выбрать…")) { Downloads.chooseFolder(b) }
                }
            }
        }

        SettingsSection(title: tr("Migration", "Перенос данных")) {
            SettingsRow(icon: "square.and.arrow.down.fill", iconColor: Color(red: 0.52, green: 0.36, blue: 0.92), title: tr("Import bookmarks from HTML", "Импорт закладок из HTML"), divider: true) {
                SoftPillButton(title: tr("Import…", "Импорт…")) { BookmarkHTML.importInto(b) }
            }
            SettingsRow(icon: "hand.wave.fill", iconColor: Color(red: 0.24, green: 0.62, blue: 0.84), title: tr("Welcome assistant", "Экран приветствия")) {
                SoftPillButton(title: tr("Open", "Открыть")) {
                    UserDefaults.standard.set(false, forKey: "setup")
                    if b.window?.attachedSheet == nil {
                        b.window?.makeKeyAndOrderFront(nil)
                        b.app?.welcome(b)
                    }
                }
            }
        }
    }
}

private struct AppearanceSettings: View {
    @ObservedObject var b: Browser
    let theme: OrbitTheme
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue

    var body: some View {
        SettingsSection(title: tr("Mode", "Режим")) {
            SettingsRow(icon: "circle.lefthalf.filled", iconColor: Color(red: 0.34, green: 0.38, blue: 0.48), title: tr("Theme", "Тема")) {
                OrbitSegmentedControl(
                    options: [
                        (tr("System", "Система"), "system"),
                        (tr("Light", "Светлая"), "light"),
                        (tr("Dark", "Тёмная"), "dark")
                    ],
                    selection: $appearance
                )
                .frame(width: 240)
                .onChange(of: appearance) { b.app?.appearance() }
            }
        }

        SettingsSection(title: tr("Color", "Цветовая тема")) {
            HStack(spacing: 10) {
                ForEach(OrbitTheme.allCases) { item in
                    let active = theme == item
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { themeRaw = item.rawValue }
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle()
                                    .fill(LinearGradient(colors: item.swatch, startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 30, height: 30)
                                    .overlay(Circle().strokeBorder(Color.white.opacity(0.75), lineWidth: 1))
                                if active {
                                    Circle()
                                        .strokeBorder(item.accent, lineWidth: 2)
                                        .frame(width: 37, height: 37)
                                }
                            }
                            .frame(width: 38, height: 38)
                            Text(item.title)
                                .font(.system(size: 11, weight: active ? .semibold : .regular))
                                .foregroundStyle(active ? .primary : .secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
        }

        SettingsSection(title: tr("Wallpaper", "Обои")) {
            VStack(alignment: .leading, spacing: 12) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(OrbitWallpaper.allCases) { wp in
                        let active = (OrbitWallpaper.from(wallpaperValue: b.space.wallpaper) == wp) && !b.space.wallpaper.hasPrefix("/")
                        Button {
                            b.space.wallpaper = wp.storageValue
                            b.space.blank = false
                        } label: {
                            VStack(spacing: 5) {
                                OrbitWallpaperCanvas(scene: wp, theme: theme, rasterize: false)
                                    .frame(height: 54)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(active ? theme.accent : Color.primary.opacity(0.10), lineWidth: active ? 1.8 : 0.6)
                                    )
                                Text(wp.title)
                                    .font(.system(size: 11, weight: active ? .semibold : .medium))
                                    .foregroundStyle(active ? Color.primary : Color.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack(spacing: 8) {
                    SoftPillButton(title: tr("Choose Photo…", "Выбрать фото…")) { pickPhoto() }
                    SoftPillButton(title: tr("Plain", "Без обоев")) { b.space.wallpaper = "none" }
                    Spacer()
                }
            }
            .padding(14)
        }
    }

    private func pickPhoto() {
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

private struct TabsSettings: View {
    @ObservedObject var b: Browser
    let theme: OrbitTheme
    @AppStorage("dense") private var dense = false

    var body: some View {
        SettingsSection(title: tr("Sidebar", "Боковая панель")) {
            SettingsRow(icon: "sidebar.left", iconColor: theme.accent, title: tr("Sidebar state", "Состояние панели"), divider: true) {
                SoftMenuPicker(
                    options: [
                        (tr("Pinned", "Закреплена"), Layout.standard),
                        (tr("Auto-hide on hover", "Скрывать (по наведению)"), Layout.compact),
                        (tr("Focus", "Фокус"), Layout.focus)
                    ],
                    selection: Binding(get: { b.space.layout }, set: { b.space.layout = $0 })
                )
            }

            SettingsRow(icon: "arrow.left.arrow.right", iconColor: Color(red: 0.42, green: 0.48, blue: 0.62), title: tr("Place sidebar on the right", "Расположить панель справа"), divider: true) {
                Toggle("", isOn: Binding(get: { b.space.right }, set: { b.space.right = $0 }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            SettingsRow(icon: "rectangle.compress.vertical", iconColor: Color(red: 0.56, green: 0.42, blue: 0.88), title: tr("Compact density", "Компактная плотность")) {
                Toggle("", isOn: $dense)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
        }

        SettingsSection(
            title: tr("Memory Saver", "Экономия памяти"),
            footer: tr("Pinned tabs, active audio, downloads and unsaved forms stay active.",
                       "Закреплённые вкладки, звук, загрузки и несохранённые формы не выгружаются.")
        ) {
            SettingsRow(icon: "leaf.fill", iconColor: Color(red: 0.16, green: 0.68, blue: 0.44), title: tr("Sleep inactive tabs", "Усыплять неактивные вкладки")) {
                SoftMenuPicker(
                    options: [
                        (tr("Off", "Выкл"), 0),
                        (tr("30 minutes", "30 минут"), 1),
                        (tr("5 minutes", "5 минут"), 2),
                        (tr("Custom", "Свой"), 3)
                    ],
                    selection: Binding(get: { b.profile.memory }, set: { b.profile.memory = $0 })
                )
            }
            if b.profile.memory == 3 {
                Divider().opacity(0.28).padding(.leading, 52)
                SettingsRow(title: tr("Sleep after \(b.profile.minutes) min", "Усыплять через \(b.profile.minutes) мин")) {
                    Stepper("", value: Binding(get: { b.profile.minutes }, set: { b.profile.minutes = $0 }), in: 1...240)
                        .labelsHidden()
                }
            }
        }
    }
}

private struct PrivacySettings: View {
    @ObservedObject var b: Browser
    let theme: OrbitTheme
    @State private var newException = ""
    @State private var showAdvanced = false

    var body: some View {
        SettingsSection(title: tr("Protection", "Защита")) {
            SettingsRow(icon: "shield.lefthalf.filled", iconColor: Color(red: 0.16, green: 0.66, blue: 0.50), title: tr("Block trackers", "Блокировать трекеры"), divider: true) {
                Toggle("", isOn: Binding(get: { b.profile.blocking }, set: { b.profile.blocking = $0; b.reloadRules() }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            SettingsRow(icon: "flame.fill", iconColor: Color(red: 0.90, green: 0.42, blue: 0.28), title: tr("Clear data on quit", "Очищать историю и cookie при выходе"), divider: true) {
                Toggle("", isOn: Binding(get: { b.profile.clearOnExit }, set: { b.profile.clearOnExit = $0 }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            SettingsRow(icon: "trash.fill", iconColor: Color(red: 0.86, green: 0.28, blue: 0.30), title: tr("Browsing data", "Данные сайтов и история")) {
                SoftPillButton(title: tr("Clear Data…", "Очистить…"), role: .destructive) { b.clearAll() }
            }
        }

        SettingsSection(title: tr("Advanced", "Дополнительно")) {
            VStack(alignment: .leading, spacing: 10) {
                DisclosureGroup(tr("Filters, popups & developer tools", "Правила, всплывающие окна и инспектор"), isExpanded: $showAdvanced) {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(tr("Allow popup windows", "Разрешать всплывающие окна"), isOn: Binding(get: { b.profile.popups }, set: { b.profile.popups = $0 }))
                        Toggle(tr("Enable Web Inspector", "Веб-инспектор для разработчиков"), isOn: Binding(get: { b.profile.inspect }, set: { b.profile.inspect = $0 }))

                        VStack(alignment: .leading, spacing: 6) {
                            Text(tr("Site exceptions", "Исключения для сайтов")).font(.caption).foregroundStyle(.secondary)
                            HStack {
                                SoftTextField(placeholder: "example.com", text: $newException, width: 220)
                                SoftPillButton(title: tr("Add", "Добавить")) {
                                    if let host = OrbitFilter.domain(newException), !b.profile.exceptions.contains(host) {
                                        b.profile.exceptions.append(host)
                                        newException = ""
                                        b.reloadRules()
                                    }
                                }
                            }
                            ForEach(b.profile.exceptions, id: \.self) { host in
                                HStack {
                                    Text(host).font(.system(.callout, design: .monospaced))
                                    Spacer()
                                    Button(tr("Remove", "Удалить")) {
                                        b.profile.exceptions.removeAll { $0 == host }
                                        b.reloadRules()
                                    }.controlSize(.mini)
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text(tr("Custom blocked domains", "Свои домены для блокировки")).font(.caption).foregroundStyle(.secondary)
                            TextEditor(text: Binding(get: { b.profile.rules }, set: { b.profile.rules = $0 }))
                                .font(.system(size: 12, design: .monospaced))
                                .frame(height: 70)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(OrbitKit.separator, lineWidth: 0.5))
                            SoftPillButton(title: tr("Apply Rules", "Применить")) { b.reloadRules() }
                        }
                    }
                    .padding(.top, 10)
                }
                .font(.system(size: 13))
            }
            .padding(14)
        }
    }
}

private struct SpacesSettings: View {
    @ObservedObject var b: Browser
    let theme: OrbitTheme

    var body: some View {
        SettingsSection(title: tr("Active Workspace", "Текущее пространство")) {
            SettingsRow(title: tr("Name", "Название"), divider: !b.isPrivate) {
                SoftTextField(
                    placeholder: tr("Workspace", "Пространство"),
                    text: Binding(get: { b.space.name }, set: { b.space.name = $0 })
                )
            }
            if !b.isPrivate {
                SettingsRow(title: tr("Profile", "Профиль")) {
                    SoftMenuPicker(
                        options: b.profiles.map { ($0.name, $0.id) },
                        selection: Binding(get: { b.space.profileID }, set: { b.space.profileID = $0 })
                    )
                }
            }
        }

        if !b.isPrivate {
            SettingsSection(
                title: tr("Profiles", "Профили"),
                footer: tr("Each profile keeps its own cookies, bookmarks and history.",
                           "Каждый профиль хранит свои cookie, закладки и историю отдельно.")
            ) {
                ForEach(Array(b.profiles.enumerated()), id: \.element.id) { idx, profile in
                    SettingsRow(title: profile.name, divider: idx < b.profiles.count - 1) {
                        if profile.id == b.profile.id {
                            Text(tr("Active", "Активный"))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(theme.accent)
                        }
                    }
                }
                Divider().opacity(0.28).padding(.leading, 14)
                SettingsRow(title: tr("Create profile", "Новый профиль")) {
                    SoftPillButton(title: tr("Add…", "Создать…")) {
                        if let name = prompt(tr("Profile name", "Имя профиля")), !name.isEmpty {
                            b.addProfile(name)
                        }
                    }
                }
            }
        }
    }
}

private struct ShortcutsSettings: View {
    var body: some View {
        ForEach(Action.groups, id: \.0) { title, actions in
            let active = actions.filter { !$0.effective.isEmpty }
            if !active.isEmpty {
                SettingsSection(title: title) {
                    ForEach(Array(active.enumerated()), id: \.element.id) { idx, action in
                        SettingsRow(title: action.title, divider: idx < active.count - 1) {
                            Text(format(action))
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private func format(_ a: Action) -> String {
        var out = ""
        if a.flags.contains(.control) { out += "⌃" }
        if a.flags.contains(.option) { out += "⌥" }
        if a.flags.contains(.shift) { out += "⇧" }
        if a.flags.contains(.command) { out += "⌘" }
        return out + a.effective.uppercased()
    }
}

private struct ExtensionsSettings: View {
    @ObservedObject var b: Browser
    @ObservedObject private var manager = OrbitExtensionManager.shared

    var body: some View {
        SettingsSection(
            title: tr("Built-in Extensions", "Встроенные расширения"),
            footer: tr("Changes apply to new pages and when reloading open tabs.",
                       "Изменения применяются к новым страницам и после обновления открытых вкладок.")
        ) {
            let builtIns = manager.items.filter(\.builtIn)
            ForEach(Array(builtIns.enumerated()), id: \.element.id) { idx, item in
                SettingsRow(icon: item.iconSymbol, iconColor: OrbitKit.accent(item.iconColor), title: item.name, divider: idx < builtIns.count - 1) {
                    Toggle("", isOn: Binding(
                        get: { item.enabled },
                        set: { manager.setEnabled(item.id, $0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
            }
        }

        SettingsSection(
            title: tr("Custom Extensions & Userscripts", "Свои расширения и скрипты"),
            footer: tr("Supports unpacked WebExtension folders (manifest.json) and .user.js scripts.",
                       "Поддерживаются распакованные папки расширений (manifest.json) и скрипты .user.js.")
        ) {
            let customs = manager.items.filter { !$0.builtIn }
            ForEach(Array(customs.enumerated()), id: \.element.id) { idx, item in
                SettingsRow(icon: item.iconSymbol, iconColor: OrbitKit.accent(item.iconColor), title: "\(item.name) (\(item.version))", divider: true) {
                    HStack(spacing: 10) {
                        Toggle("", isOn: Binding(
                            get: { item.enabled },
                            set: { manager.setEnabled(item.id, $0) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        SoftPillButton(title: tr("Remove", "Удалить"), role: .destructive) {
                            manager.remove(item.id)
                        }
                    }
                }
            }

            SettingsRow(icon: "plus.circle.fill", iconColor: Color(red: 0.44, green: 0.42, blue: 0.90), title: tr("Install extension or script", "Установить расширение или скрипт")) {
                SoftPillButton(title: tr("Choose…", "Выбрать…")) {
                    let panel = NSOpenPanel()
                    panel.canChooseDirectories = true
                    panel.canChooseFiles = true
                    panel.allowsMultipleSelection = false
                    panel.allowedContentTypes = [.folder, .javaScript, .json]
                    guard panel.runModal() == .OK, let url = panel.url else { return }
                    do {
                        let installed = try OrbitExtensionManager.shared.install(from: url)
                        b.notice = tr("Installed: ", "Установлено: ") + installed.name
                    } catch {
                        b.showError(error.localizedDescription)
                    }
                }
            }
        }
    }
}

private struct AboutSettings: View {
    let theme: OrbitTheme

    var body: some View {
        SettingsSection(title: "Nula") {
            HStack(spacing: 16) {
                OrbitEmblem(size: 56, accent: theme.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Nula")
                        .font(.system(size: 18, weight: .semibold))
                        .tracking(-0.3)
                    Text(tr("Version 1.0 • Native browser for macOS", "Версия 1.0 • Браузер для macOS"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(16)
        }
    }
}
