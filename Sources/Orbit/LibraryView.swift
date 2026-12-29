import SwiftUI
import WebKit

private extension Panel {
    var label: String {
        switch self {
        case .bookmarks: tr("Bookmarks", "Закладки")
        case .history: tr("History", "История")
        case .closed: tr("Closed Tabs", "Закрытые")
        case .downloads: tr("Downloads", "Загрузки")
        case .reading: tr("Reading List", "Чтение")
        case .groups: tr("Tab Groups", "Группы")
        case .data: tr("Site Data", "Данные сайтов")
        case .resources: tr("Memory", "Память")
        case .integrations: "ORVA"
        }
    }
    var symbol: String {
        switch self {
        case .bookmarks: "star"
        case .history: "clock"
        case .closed: "arrow.uturn.backward"
        case .downloads: "arrow.down.circle"
        case .reading: "book"
        case .groups: "rectangle.stack"
        case .data: "externaldrive"
        case .resources: "memorychip"
        case .integrations: "square.grid.2x2"
        }
    }
}

struct LibraryView: View {
    @ObservedObject var b: Browser
    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue
    private var theme: OrbitTheme { OrbitTheme.resolve(themeRaw) }
    private var section: Panel { b.panel ?? .bookmarks }

    private let primaryTabs: [Panel] = [.bookmarks, .history, .downloads, .reading]
    private let extraTabs: [Panel] = [.closed, .groups, .data, .resources]

    var body: some View {
        VStack(spacing: 0) {
            // Top bar: quick tabs + overflow + close
            HStack(spacing: 4) {
                HStack(spacing: 2) {
                    ForEach(primaryTabs) { item in
                        Button {
                            b.panel = item
                        } label: {
                            Image(systemName: item.symbol)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(section == item ? theme.accent : .secondary)
                                .frame(width: 30, height: 28)
                        }
                        .buttonStyle(OrbitButtonStyle(active: section == item))
                        .help(item.label)
                        .accessibilityLabel(item.label)
                    }

                    Menu {
                        ForEach(extraTabs) { item in
                            Button { b.panel = item } label: { Label(item.label, systemImage: item.symbol) }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(extraTabs.contains(section) ? theme.accent : .secondary)
                            .frame(width: 28, height: 28)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help(tr("More sections", "Ещё разделы"))
                }

                Spacer(minLength: 4)

                Text(section.label)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)

                Spacer(minLength: 4)

                OrbitButton("xmark", tr("Close", "Закрыть"), size: 26) { b.panel = nil }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 8)

            Group {
                switch section {
                case .resources: ResourceList(b: b)
                case .data: StoredData(b: b)
                default: CollectionList(b: b, section: section)
                }
            }
            .id(section.rawValue + b.profile.id.uuidString)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct LibrarySearch: View {
    @Binding var text: String
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            TextField(tr("Filter", "Поиск"), text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
            if !text.isEmpty {
                OrbitButton("xmark.circle.fill", tr("Clear", "Очистить"), size: 20) { text = "" }
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 32)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }
}

private struct CollectionList: View {
    @ObservedObject var b: Browser
    let section: Panel
    @State private var query = ""
    @State private var selected = Set<UUID>()
    @State private var editing = false
    @State private var order = 0

    private var field: WritableKeyPath<Profile, [Entry]> {
        switch section {
        case .history: \.history
        case .closed: \.closed
        case .downloads: \.downloads
        case .reading: \.reading
        case .groups: \.groups
        default: \.bookmarks
        }
    }
    private var entries: [Entry] {
        get { b.profile[keyPath: field] }
        nonmutating set { b.profile[keyPath: field] = newValue }
    }
    private var grouped: Bool { section == .groups || section == .bookmarks }
    private var visible: [Entry] {
        let result = entries.filter {
            query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) ||
            $0.url.localizedCaseInsensitiveContains(query) || (grouped && $0.folder.localizedCaseInsensitiveContains(query))
        }
        if order == 1 { return result.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending } }
        if order == 2 { return result.sorted { $0.date < $1.date } }
        return section == .bookmarks ? result : result.sorted { $0.date > $1.date }
    }

    private static let relativeDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.doesRelativeDateFormatting = true
        return f
    }()

    private struct Bucket: Identifiable { var id: String; var items: [Entry] }
    private var buckets: [Bucket] {
        var byID = [String: Int]()
        var result = [Bucket]()
        for entry in visible {
            let title = grouped ? entry.folder : (section == .history && order != 1 ? Self.relativeDateFormatter.string(from: entry.date) : "")
            if let existing = byID[title] { result[existing].items.append(entry) }
            else {
                byID[title] = result.count
                result.append(Bucket(id: title, items: [entry]))
            }
        }
        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                LibrarySearch(text: $query)
                Menu { actions } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel(tr("List actions", "Действия"))
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            if editing { selectionBar }
            Divider().opacity(0.35)

            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if section == .downloads { DownloadList(b: b, downloads: b.downloads) }
                    let sections = buckets
                    if sections.isEmpty && (section != .downloads || !b.downloads.jobs.contains { $0.profileID == b.profile.id }) {
                        empty
                    }
                    ForEach(sections) { group in
                        if !group.id.isEmpty { header(group) }
                        ForEach(group.items) { item in row(item) }
                    }
                }
                .padding(8)
            }
            .dropDestination(for: URL.self) { urls, _ in
                guard section == .bookmarks || section == .reading else { return false }
                var known = Set(entries.map(\.url))
                let additions = urls.compactMap { url -> Entry? in
                    guard let u = safeURL(url.absoluteString), known.insert(u.absoluteString).inserted else { return nil }
                    return Entry(title: u.host ?? u.absoluteString, url: u.absoluteString)
                }
                entries += additions
                return !additions.isEmpty
            }

            if hasFooterActions {
                Divider().opacity(0.35)
                HStack(spacing: 8) {
                    if section == .bookmarks {
                        Button(tr("Import", "Импорт")) { BookmarkHTML.importInto(b) }
                        Button(tr("Export", "Экспорт")) { BookmarkHTML.export(b) }.disabled(entries.isEmpty)
                    }
                    Spacer()
                    if section == .reading || section == .bookmarks {
                        Button(tr("Add Page", "Добавить страницу")) { add() }
                            .disabled(safeURL(b.tab.url) == nil || entries.contains { $0.url == b.tab.url })
                    }
                    if section == .groups {
                        Button(tr("Save Open Tabs", "Сохранить вкладки")) { saveGroup() }
                            .disabled(!b.space.tabs.contains { safeURL($0.url) != nil })
                    }
                    if section == .closed {
                        Button(tr("Reopen Last", "Вернуть последнюю")) { b.reopen() }.disabled(entries.isEmpty)
                    }
                }
                .controlSize(.small)
                .padding(.horizontal, 12)
                .frame(height: 40)
            }
        }
    }

    private var hasFooterActions: Bool {
        section == .bookmarks || section == .reading || section == .groups || section == .closed
    }

    private var empty: some View {
        VStack(spacing: 8) {
            Image(systemName: query.isEmpty ? section.symbol : "magnifyingglass")
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(.secondary.opacity(0.7))
            Text(emptyTitle)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(.secondary)
            if let hint = emptyHint {
                Text(hint)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary.opacity(0.8))
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity)
        .padding(.top, 56)
    }

    private var emptyTitle: String {
        if !query.isEmpty { return tr("Nothing matches", "Ничего не найдено") }
        switch section {
        case .bookmarks: return tr("No bookmarks yet", "Закладок пока нет")
        case .history: return tr("History is empty", "История пуста")
        case .downloads: return tr("No downloads yet", "Загрузок пока нет")
        case .reading: return tr("Reading list is empty", "Список чтения пуст")
        case .closed: return tr("No recently closed tabs", "Нет закрытых вкладок")
        case .groups: return tr("No saved tab groups", "Нет сохранённых групп")
        default: return tr("Empty", "Пусто")
        }
    }

    private var emptyHint: String? {
        guard query.isEmpty else { return nil }
        if section == .history && b.isPrivate {
            return tr("Visits are not saved in Private mode.", "В приватном окне история не записывается.")
        }
        if section == .bookmarks {
            return tr("Save sites you return to often.", "Сохраняйте сайты, к которым часто возвращаетесь.")
        }
        return nil
    }

    @ViewBuilder private var actions: some View {
        Picker(tr("Sort", "Сортировка"), selection: $order) {
            Text(section == .bookmarks ? tr("Manual", "Вручную") : tr("Newest", "Сначала новые")).tag(0)
            Text(tr("Name", "По названию")).tag(1)
            Text(tr("Oldest", "Сначала старые")).tag(2)
        }
        Divider()
        Button(editing ? tr("Done", "Готово") : tr("Select", "Выбрать")) { editing.toggle(); selected.removeAll() }
        if section == .history {
            Menu(tr("Clear History", "Очистить историю")) {
                Button(tr("Past Hour", "За час")) { clear(since: Date().addingTimeInterval(-3600)) }
                Button(tr("Today", "За сегодня")) { clear(since: Calendar.current.startOfDay(for: Date())) }
                Button(tr("Past 7 Days", "За 7 дней")) { clear(since: Date().addingTimeInterval(-604800)) }
                Button(tr("All Time", "За всё время")) { clear(since: .distantPast) }
            }
        } else if section == .downloads || section == .closed {
            Button(tr("Clear List", "Очистить список")) { clear(since: .distantPast) }.disabled(entries.isEmpty)
        }
    }

    private var selectionBar: some View {
        HStack {
            Button(tr("All", "Все")) { selected = Set(visible.map(\.id)) }
            Text("\(selected.count)").foregroundStyle(.secondary).monospacedDigit()
            Spacer()
            if grouped {
                OrbitButton("folder", tr("Move", "Переместить"), size: 24) { move(selected) }.disabled(selected.isEmpty)
            }
            OrbitButton("trash", tr("Delete", "Удалить"), size: 24) { remove(selected) }.disabled(selected.isEmpty)
            Button(tr("Done", "Готово")) { editing = false; selected.removeAll() }
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func header(_ group: Bucket) -> some View {
        HStack {
            Text(group.id)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            if grouped {
                Button(tr("Open All", "Открыть все")) {
                    if group.items.count <= 8 || confirm(tr("Open all tabs?", "Открыть все вкладки?"), "\(group.items.count)") {
                        for (i, item) in group.items.enumerated() where safeURL(item.url) != nil {
                            b.newTab(item.url, background: i > 0)
                        }
                    }
                }
                .controlSize(.mini)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 3)
    }

    @ViewBuilder private func row(_ item: Entry) -> some View {
        let content = HStack(spacing: 4) {
            Button { activate(item) } label: {
                HStack(spacing: 10) {
                    if editing {
                        Image(systemName: selected.contains(item.id) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(Color.accentColor)
                    } else if section == .downloads {
                        Image(systemName: "doc.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                            .frame(width: 18)
                    } else {
                        SiteGlyph(icon: nil, url: item.url, size: 17)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title.isEmpty ? OrbitKit.cleanHost(item.url) : item.title)
                            .font(.system(size: 13, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        HStack(spacing: 6) {
                            Text(OrbitKit.cleanHost(item.url).isEmpty ? item.url : OrbitKit.cleanHost(item.url))
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if section == .history { Text(item.date, style: .time).monospacedDigit() }
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .frame(height: 44)
            }
            .buttonStyle(OrbitButtonStyle(pressScale: 0.988))
            .help(section == .downloads ? item.path : item.url)

            if section == .downloads && !editing {
                OrbitButton("folder", tr("Show in Finder", "Показать в Finder"), size: 24) {
                    Downloads.show(item, in: b, launch: false)
                }
            }
        }
        .contextMenu { options(item) }

        if section == .bookmarks && order == 0 && !editing {
            content.draggable(item.id.uuidString).dropDestination(for: String.self) { values, _ in
                guard let value = values.first, let id = UUID(uuidString: value), id != item.id,
                      let old = entries.firstIndex(where: { $0.id == id }) else { return false }
                var copy = entries
                var moved = copy.remove(at: old)
                moved.folder = item.folder
                guard let at = copy.firstIndex(where: { $0.id == item.id }) else { return false }
                copy.insert(moved, at: at)
                entries = copy
                return true
            }
        } else { content }
    }

    @ViewBuilder private func options(_ item: Entry) -> some View {
        if section == .downloads {
            Button(tr("Open File", "Открыть файл")) { Downloads.show(item, in: b, launch: true) }
            Button(tr("Show in Finder", "Показать в Finder")) { Downloads.show(item, in: b, launch: false) }
            if safeURL(item.url) != nil {
                Button(tr("Download Again", "Скачать снова")) { b.downloads.retry(item.url) }
            }
        } else {
            Button(tr("Open in New Tab", "Открыть в новой вкладке")) { if safeURL(item.url) != nil { b.newTab(item.url) } }
        }
        if safeURL(item.url) != nil {
            Button(tr("Copy Link", "Скопировать ссылку")) { copyText(item.url) }
        }
        if grouped {
            Button(section == .groups ? tr("Move to Group…", "Перенести в группу…") : tr("Move to Folder…", "В папку…")) { move([item.id]) }
            Button(tr("Rename…", "Переименовать…")) {
                if let title = prompt(tr("Name", "Название"), value: item.title), !title.isEmpty,
                   let i = entries.firstIndex(where: { $0.id == item.id }) { entries[i].title = title }
            }
        }
        Divider()
        Button(tr("Remove", "Удалить"), role: .destructive) { remove([item.id]) }
    }

    private func activate(_ item: Entry) {
        if editing {
            if !selected.insert(item.id).inserted { selected.remove(item.id) }
        } else if section == .downloads { Downloads.show(item, in: b, launch: false) }
        else if safeURL(item.url) != nil {
            if section == .closed { entries.removeAll { $0.id == item.id }; b.newTab(item.url) }
            else { b.navigate(item.url) }
        }
    }

    private func clear(since: Date) {
        let ids = Set(entries.filter { $0.date >= since }.map(\.id))
        if !ids.isEmpty { remove(ids, force: true) }
    }

    private func remove(_ ids: Set<UUID>, force: Bool = false) {
        if force || ids.count > 1 {
            guard confirm(tr("Remove \(ids.count) items?", "Удалить (\(ids.count))?"),
                          section == .downloads ? tr("Downloaded files remain on disk.", "Скачанные файлы останутся на диске.") : section.label) else { return }
        }
        entries.removeAll { ids.contains($0.id) }
        selected.subtract(ids)
    }

    private func move(_ ids: Set<UUID>) {
        let initial = entries.first(where: { ids.contains($0.id) })?.folder ?? ""
        guard let folder = prompt(section == .groups ? tr("Group", "Группа") : tr("Folder", "Папка"), value: initial),
              section != .groups || !folder.isEmpty else { return }
        entries = entries.map { entry in
            var copy = entry
            if ids.contains(copy.id) { copy.folder = folder }
            return copy
        }
    }

    private func add() {
        if section == .bookmarks { b.bookmark() }
        else if safeURL(b.tab.url) != nil && !entries.contains(where: { $0.url == b.tab.url }) {
            entries.insert(Entry(title: b.tab.name, url: b.tab.url), at: 0)
        }
    }

    private func saveGroup() {
        guard let name = prompt(tr("Group name", "Название группы"), value: b.space.name), !name.isEmpty else { return }
        var known = Set(entries.filter { $0.folder == name }.map(\.url))
        let now = Date()
        entries += b.space.tabs.compactMap { tab in
            guard safeURL(tab.url) != nil, known.insert(tab.url).inserted else { return nil }
            return Entry(title: tab.name, url: tab.url, date: now, folder: name)
        }
    }
}
