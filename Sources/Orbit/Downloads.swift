import AppKit
import CoreServices
import WebKit

@MainActor
final class Downloads: NSObject, ObservableObject, WKDownloadDelegate {
    struct Job: Identifiable {
        let id = UUID()
        let profileID: UUID
        let source: String
        var download: WKDownload
        var file: URL?
        var scope: URL?
        var resumeData: Data?
        var failure: String?
        var waiting = false
        var running: Bool { failure == nil && resumeData == nil && !waiting }
    }

    weak var browser: Browser?
    @Published private(set) var jobs = [Job]()
    var busy: Bool { jobs.contains { $0.running || $0.waiting || $0.resumeData != nil } }

    static func chooseFolder(_ b: Browser) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        do {
            let data = try folder.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
            b.profile.downloadFolder = data.base64EncodedString()
        } catch { b.showError(error.localizedDescription) }
    }

    private static func resolve(_ value: String) -> URL? {
        if value.isEmpty { return FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first }
        guard let data = Data(base64Encoded: value) else { return nil }
        var stale = false
        let url = try? URL(resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI], relativeTo: nil, bookmarkDataIsStale: &stale)
        return stale ? nil : url
    }

    static func folderName(_ value: String) -> String {
        resolve(value)?.lastPathComponent ?? tr("Choose again", "Выберите заново")
    }

    nonisolated static func safeName(_ raw: String) -> String {
        let cleaned = raw.unicodeScalars.filter {
            !CharacterSet.controlCharacters.contains($0) && $0.properties.generalCategory != .format &&
                !"/\\:".unicodeScalars.contains($0)
        }
        let name = String(cleaned).trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        if name.isEmpty { return "Download" }
        if name.utf8.count <= 220 { return name }
        let ext = (name as NSString).pathExtension
        return "Download-" + UUID().uuidString + (ext.isEmpty || ext.utf8.count > 24 ? "" : "." + ext)
    }

    private func unused(_ url: URL) -> URL? {
        let ext = url.pathExtension
        let base = url.deletingPathExtension().lastPathComponent
        for i in 0...9999 {
            let suffix = ext.isEmpty ? "" : "." + ext
            let candidate = i == 0 ? url : url.deletingLastPathComponent().appendingPathComponent("\(base) (\(i))\(suffix)")
            if !FileManager.default.fileExists(atPath: candidate.path) && !jobs.contains(where: { $0.file == candidate }) {
                return candidate
            }
        }
        return nil
    }

    func accept(_ download: WKDownload) {
        guard let b = browser else { download.cancel(nil); return }
        let store = download.webView?.configuration.websiteDataStore
        let profileID = store?.identifier ?? b.profile.id
        guard store?.isPersistent != b.isPrivate, b.profiles.contains(where: { $0.id == profileID }) || profileID == b.profile.id else {
            download.cancel(nil); return
        }
        let original = download.originalRequest?.url?.absoluteString ?? ""
        let source = safeURL(original)?.absoluteString ?? ""
        let job = Job(profileID: profileID, source: source, download: download)
        jobs.append(job)
        download.delegate = self
        if profileID == b.profile.id { b.panel = .downloads }
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename raw: String, completionHandler: @escaping (URL?) -> Void) {
        guard let b = browser, let i = jobs.firstIndex(where: { $0.download === download }),
              let profile = b.profiles.first(where: { $0.id == jobs[i].profileID }) ?? (b.profile.id == jobs[i].profileID ? b.profile : nil)
        else { completionHandler(nil); return }
        let id = jobs[i].id
        let folder = Self.resolve(profile.downloadFolder)
        if let folder, !profile.downloadFolder.isEmpty, folder.startAccessingSecurityScopedResource() {
            jobs[i].scope = folder
        }
        var destination = folder.flatMap { unused($0.appendingPathComponent(Self.safeName(raw))) }
        var ask = profile.askDownload || destination == nil || b.isPrivate
        if #available(macOS 15.2, *) { ask = ask || !download.isUserInitiated }
        if ask {
            let panel = NSSavePanel()
            panel.directoryURL = folder
            panel.nameFieldStringValue = destination?.lastPathComponent ?? Self.safeName(raw)
            panel.canCreateDirectories = true
            panel.isExtensionHidden = false
            panel.message = response.url?.host ?? tr("Save download", "Сохранить файл")
            guard panel.runModal() == .OK, let file = panel.url else {
                completionHandler(nil); remove(id); return
            }
            guard unused(file) == file else {
                completionHandler(nil); remove(id)
                b.showError(tr("Choose a new file name. Nula keeps existing files.", "Выберите другое имя. Nula сохраняет существующие файлы."))
                return
            }
            destination = file
        }
        guard let url = destination, let current = jobs.firstIndex(where: { $0.id == id }) else { completionHandler(nil); return }
        if response.expectedContentLength > 0,
           let free = try? url.deletingLastPathComponent().resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage,
           free < response.expectedContentLength {
            completionHandler(nil); remove(id); b.showError(tr("Not enough disk space.", "Недостаточно места на диске.")); return
        }
        jobs[current].file = url
        completionHandler(url)
    }

    func download(_ download: WKDownload, willPerformHTTPRedirection response: HTTPURLResponse,
                  newRequest request: URLRequest, decisionHandler: @escaping (WKDownload.RedirectPolicy) -> Void) {
        let downgrade = response.url?.scheme == "https" && request.url?.scheme == "http"
        decisionHandler(!downgrade && safeURL(request.url?.absoluteString ?? "") != nil ? .allow : .cancel)
    }

    func download(_ download: WKDownload, didReceive challenge: URLAuthenticationChallenge,
                  completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        completionHandler(.performDefaultHandling, nil)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let b = browser, let job = jobs.first(where: { $0.download === download }),
              let file = job.file else { return }
        defer { remove(job.id) }
        do {
            try Self.ensureQuarantine(file)
            var entry = Entry(title: file.lastPathComponent, url: job.source, path: file.path)
            // Store a scoped reference to a user-picked destination for Finder actions after restart.
            if !b.isPrivate, let data = try? file.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) {
                entry.folder = data.base64EncodedString()
            }
            b.recordDownload(entry, profileID: job.profileID)
            if b.profile.id == job.profileID {
                b.notice = tr("Downloaded ", "Загружено: ") + file.lastPathComponent
            }
        } catch {
            b.showError(tr("Could not verify quarantine. Do not open this file: ", "Не удалось проверить карантин. Не открывайте файл: ") + file.lastPathComponent)
        }
    }

    private static func ensureQuarantine(_ file: URL) throws {
        let url = file as NSURL
        if try url.resourceValues(forKeys: [.quarantinePropertiesKey])[.quarantinePropertiesKey] is NSDictionary { return }
        let info: NSDictionary = [kLSQuarantineTypeKey as String: kLSQuarantineTypeWebDownload,
                                  kLSQuarantineAgentNameKey as String: "Nula",
                                  kLSQuarantineTimeStampKey as String: Date()]
        try url.setResourceValue(info, forKey: .quarantinePropertiesKey)
        url.removeCachedResourceValue(forKey: .quarantinePropertiesKey)
        guard try url.resourceValues(forKeys: [.quarantinePropertiesKey])[.quarantinePropertiesKey] is NSDictionary else {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    static func show(_ entry: Entry, in b: Browser, launch: Bool) {
        guard !entry.path.isEmpty else { return }
        let resolved = entry.folder.isEmpty ? nil : resolve(entry.folder)
        let file = resolved ?? URL(fileURLWithPath: entry.path)
        let scoped = resolved?.startAccessingSecurityScopedResource() == true
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        if !launch { NSWorkspace.shared.activateFileViewerSelecting([file]); return }
        guard confirm(tr("Open downloaded file?", "Открыть загруженный файл?"), file.path) else { return }
        do {
            let flags = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard flags.isRegularFile == true, flags.isSymbolicLink != true else { throw CocoaError(.fileReadNoPermission) }
            try ensureQuarantine(file)
            if !NSWorkspace.shared.open(file) { throw CocoaError(.fileReadUnknown) }
        } catch { b.showError(error.localizedDescription) }
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        guard let index = jobs.firstIndex(where: { $0.download === download }), !jobs[index].waiting else { return }
        jobs[index].failure = error.localizedDescription
        jobs[index].resumeData = resumeData
    }

    func pause(_ id: UUID) {
        guard let i = jobs.firstIndex(where: { $0.id == id }), jobs[i].running else { return }
        jobs[i].waiting = true
        jobs[i].download.cancel { [weak self] data in
            guard let self, let j = self.jobs.firstIndex(where: { $0.id == id }) else { return }
            self.jobs[j].waiting = false
            self.jobs[j].resumeData = data
            if data == nil { self.jobs[j].failure = tr("Resume unavailable. Retry from the start.", "Сервер не поддерживает продолжение. Начните заново.") }
        }
    }

    func resume(_ id: UUID) {
        guard let b = browser, let i = jobs.firstIndex(where: { $0.id == id }),
              let data = jobs[i].resumeData, jobs[i].profileID == b.profile.id, !jobs[i].waiting else { return }
        jobs[i].waiting = true
        let view = jobs[i].download.webView ?? b.ensure(b.tab.id).web
        view.resumeDownload(fromResumeData: data) { [weak self] d in
            guard let self, let j = self.jobs.firstIndex(where: { $0.id == id }) else { d.cancel(nil); return }
            self.jobs[j].download = d
            self.jobs[j].failure = nil
            self.jobs[j].resumeData = nil
            self.jobs[j].waiting = false
            d.delegate = self
        }
    }

    func retry(_ source: String) {
        guard let b = browser, let url = safeURL(source) else { return }
        b.ensure(b.tab.id).web.startDownload(using: URLRequest(url: url)) { [weak self] d in
            guard let self else { d.cancel(nil); return }
            self.accept(d)
        }
    }

    private func remove(_ id: UUID) {
        guard let i = jobs.firstIndex(where: { $0.id == id }) else { return }
        let job = jobs.remove(at: i)
        job.download.delegate = nil
        job.scope?.stopAccessingSecurityScopedResource()
    }

    func cancel(_ id: UUID) {
        if let job = jobs.first(where: { $0.id == id }), job.running { job.download.cancel(nil) }
        remove(id)
    }

    func cancelAll() { for id in jobs.map(\.id) { cancel(id) } }
}
