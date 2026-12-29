import SwiftUI
import WebKit
import AppKit

struct DownloadList: View {
    @ObservedObject var b: Browser
    @ObservedObject var downloads: Downloads

    private var activeJobs: [Downloads.Job] {
        downloads.jobs.filter { $0.profileID == b.profile.id }
    }

    var body: some View {
        if !activeJobs.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(tr("Active", "Идут загрузки"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.top, 4)
                ForEach(activeJobs) { job in
                    DownloadJobRow(job: job, downloads: downloads)
                }
                Divider().opacity(0.35).padding(.vertical, 4)
            }
        }
    }
}

private struct DownloadJobRow: View {
    let job: Downloads.Job
    @ObservedObject var downloads: Downloads

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: job.failure != nil ? "exclamationmark.triangle" : "arrow.down.circle.fill")
                .font(.system(size: 16))
                .foregroundStyle(job.failure != nil ? Color.orange : Color.accentColor)
            VStack(alignment: .leading, spacing: 3) {
                Text(job.file?.lastPathComponent ?? tr("Downloading…", "Загрузка…"))
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let failure = job.failure {
                    Text(failure)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                } else if job.resumeData != nil {
                    Text(tr("Paused", "На паузе"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView(job.download.progress)
                        .progressViewStyle(.linear)
                }
            }
            Spacer(minLength: 4)
            if job.running {
                OrbitButton("pause", tr("Pause", "Пауза"), size: 24) { downloads.pause(job.id) }
            } else if job.resumeData != nil {
                OrbitButton("play", tr("Resume", "Продолжить"), size: 24) { downloads.resume(job.id) }
            } else if !job.source.isEmpty {
                OrbitButton("arrow.clockwise", tr("Retry", "Повторить"), size: 24) {
                    let source = job.source
                    downloads.cancel(job.id)
                    downloads.retry(source)
                }
            }
            OrbitButton("xmark", tr("Cancel", "Отменить"), size: 24) { downloads.cancel(job.id) }
        }
        .padding(10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct StoredData: View {
    @ObservedObject var b: Browser
    @State private var records = [WKWebsiteDataRecord]()
    @State private var query = ""
    @State private var loading = false

    private var filtered: [WKWebsiteDataRecord] {
        if query.isEmpty { return records }
        return records.filter { $0.displayName.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(.secondary)
                    TextField(tr("Filter sites", "Найти сайт"), text: $query).textFieldStyle(.plain).font(.system(size: 13))
                    if !query.isEmpty {
                        OrbitButton("xmark.circle.fill", tr("Clear", "Очистить"), size: 20) { query = "" }
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 11).frame(height: 32)
                .background(Color.primary.opacity(0.06), in: Capsule())
                OrbitButton("arrow.clockwise", tr("Refresh", "Обновить"), size: 28) { load() }
            }
            .padding(.horizontal, 12).padding(.bottom, 10)
            Divider().opacity(0.35)
            if loading {
                ProgressView().controlSize(.small)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filtered.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "externaldrive").font(.system(size: 24, weight: .light))
                    Text(query.isEmpty ? tr("No stored site data", "Нет сохранённых данных") : tr("Nothing found", "Ничего не найдено"))
                        .font(.system(size: 13))
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 2) {
                        ForEach(filtered, id: \.displayName) { record in
                            HStack(spacing: 8) {
                                Text(record.displayName)
                                    .font(.system(size: 13, weight: .medium))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                                OrbitButton("trash", tr("Delete", "Удалить"), size: 24) {
                                    remove(record)
                                }
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                        }
                    }
                    .padding(8)
                }
            }
            Divider().opacity(0.35)
            HStack {
                Spacer()
                Button(tr("Clear All Data…", "Очистить всё…")) { b.clearAll() }
            }
            .controlSize(.small)
            .padding(.horizontal, 12).frame(height: 40)
        }
        .onAppear { load() }
    }

    private func load() {
        loading = true
        b.dataStore.fetchDataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes()) { list in
            records = list.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
            loading = false
        }
    }

    private func remove(_ record: WKWebsiteDataRecord) {
        b.dataStore.removeData(ofTypes: record.dataTypes, for: [record]) {
            records.removeAll { $0.displayName == record.displayName }
        }
    }
}

struct ResourceList: View {
    @ObservedObject var b: Browser

    private var loadedCount: Int { b.pages.count }
    private var totalTabs: Int { b.spaces.reduce(0) { $0 + $1.tabs.count } }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Active tabs in memory", "Вкладок в памяти")).font(.caption).foregroundStyle(.secondary)
                        Text("\(loadedCount) / \(totalTabs)")
                            .font(.system(size: 17, weight: .semibold))
                            .monospacedDigit()
                    }
                    Spacer()
                    Button(tr("Unload Idle", "Выгрузить фон")) { b.trim(pressure: true) }
                        .controlSize(.small)
                }
                Picker(tr("Auto-unload", "Автовыгрузка"), selection: Binding(
                    get: { b.profile.memory },
                    set: { b.profile.memory = $0 }
                )) {
                    Text(tr("Off", "Выкл")).tag(0)
                    Text(tr("30 min", "30 мин")).tag(1)
                    Text(tr("5 min", "5 мин")).tag(2)
                    Text(tr("Custom", "Свой")).tag(3)
                }
                .pickerStyle(.menu)
                .controlSize(.small)
            }
            .padding(12)
            Divider().opacity(0.35)
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 2) {
                    ForEach(b.space.tabs) { tab in
                        let page = b.page(tab.id)
                        let isActive = tab.id == b.tab.id || tab.id == b.space.split
                        HStack(spacing: 8) {
                            SiteGlyph(icon: page?.icon, url: tab.url, size: 15)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tab.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                                Text(stateLabel(tab: tab, page: page, active: isActive))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            if let page, !isActive && !tab.protected && !tab.pinned && page.canDiscard {
                                Button(tr("Unload", "Выгрузить")) { b.discard(tab.id) }
                                    .controlSize(.mini)
                            }
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                    }
                }
                .padding(8)
            }
        }
    }

    private func stateLabel(tab: Tab, page: Page?, active: Bool) -> String {
        if active { return tr("Active", "Активна") }
        guard let page else { return tab.url.isEmpty ? tr("New Tab", "Новая вкладка") : tr("Sleeping", "Спит") }
        if page.playing { return tr("Playing audio", "Играет звук") }
        if page.dirty { return tr("Unsaved input", "Несохранённый ввод") }
        if tab.protected || tab.pinned { return tr("Protected", "Защищена") }
        return tr("Loaded", "В памяти")
    }
}

struct IntegrationView: View {
    @ObservedObject var b: Browser

    private struct Companion: Identifiable {
        let id: String
        let name: String
        let url: URL
    }

    @State private var installedCompanions: [Companion] = []

    private static func discoverCompanions() -> [Companion] {
        [
            ("dev.orva.bimpy", "Bimpy"),
            ("dev.orva.verge", "Verge"),
            ("dev.orva.drop", "Drop")
        ].compactMap { bundleID, name in
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
            return Companion(id: bundleID, name: name, url: url)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("ORVA").font(.system(size: 13.5, weight: .semibold))
                Spacer()
                OrbitButton("xmark", tr("Close", "Закрыть"), size: 26) { b.panel = nil }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            Divider().opacity(0.35)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    if !installedCompanions.isEmpty {
                        ForEach(installedCompanions) { app in
                            HStack {
                                Text(app.name).font(.system(size: 13, weight: .medium))
                                Spacer()
                                Button(tr("Open", "Открыть")) {
                                    NSWorkspace.shared.openApplication(at: app.url, configuration: NSWorkspace.OpenConfiguration())
                                }
                                .controlSize(.small)
                            }
                            .padding(10)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }

                    if let url = safeURL(b.tab.url) {
                        Button {
                            b.openExternal(url)
                        } label: {
                            Label(tr("Open Page in Safari", "Открыть страницу в Safari"), systemImage: "safari")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else if installedCompanions.isEmpty {
                        Text(tr("Open a website to hand it off to Safari.", "Откройте страницу, чтобы передать её в Safari."))
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(14)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear {
            if installedCompanions.isEmpty {
                installedCompanions = Self.discoverCompanions()
            }
        }
    }
}
