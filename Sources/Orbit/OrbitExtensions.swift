import AppKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers
import WebKit

/// URL match pattern evaluator supporting Chrome WebExtension match patterns (`*://*.example.com/*`, `<all_urls>`)
/// and userscript `@match` / `@include` globs.
enum OrbitExtensionMatcher {
    static func matches(pattern: String, url: String) -> Bool {
        let p = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        if p.isEmpty { return false }
        if p == "<all_urls>" || p == "*" || p == "*://*/*" || p == "http://*/*" || p == "https://*/*" {
            if p == "http://*/*" { return url.hasPrefix("http://") }
            if p == "https://*/*" { return url.hasPrefix("https://") }
            return url.hasPrefix("http://") || url.hasPrefix("https://")
        }
        // Convert wildcard pattern to safe anchored regex
        var regex = "^"
        for ch in p {
            switch ch {
            case "*": regex += ".*"
            case "?": regex += "."
            case ".", "+", "(", ")", "[", "]", "{", "}", "^", "$", "|", "\\":
                regex += "\\\(ch)"
            default:
                regex.append(ch)
            }
        }
        regex += "$"
        return (try? NSRegularExpression(pattern: regex, options: [.caseInsensitive]))?
            .firstMatch(in: url, range: NSRange(url.startIndex..., in: url)) != nil
    }
}

struct OrbitExtensionItem: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        case builtIn
        case webExtension
        case userScript
    }

    var id: String
    var name: String
    var version: String
    var description: String
    var enabled: Bool
    var kind: Kind
    var folderName: String
    var iconSymbol: String
    var iconColor: String

    var builtIn: Bool { kind == .builtIn }
}

enum OrbitExtensionError: LocalizedError {
    case unsupportedFormat
    case missingManifest
    case invalidManifest

    var errorDescription: String? {
        switch self {
        case .unsupportedFormat:
            return tr("Choose an unpacked extension folder (with manifest.json) or a .user.js script.",
                      "Выберите папку расширения (с manifest.json) или файл скрипта .user.js.")
        case .missingManifest:
            return tr("manifest.json was not found in the selected folder.",
                      "В выбранной папке не найден файл manifest.json.")
        case .invalidManifest:
            return tr("Could not read manifest.json.", "Не удалось прочитать manifest.json.")
        }
    }
}

/// Native extension & userscript runtime for Orbit:
/// - Built-in zero-bloat extensions (Ad/Cookie Shield, Dark Mode, Video Speed & PiP, Clean Reader)
/// - Unpacked Chrome/WebExtension Manifest V2/V3 folders (content scripts + native WKWebExtensionController on macOS 15.4+)
/// - Userscripts (.user.js)
@MainActor
final class OrbitExtensionManager: ObservableObject {
    static let shared = OrbitExtensionManager()
    static let didChangeNotification = Notification.Name("dev.orva.orbit.extensionsDidChange")

    @Published private(set) var items: [OrbitExtensionItem] = []

    private let rootDir: URL
    private let registryURL: URL
    private var nativeControllerStorage: AnyObject?

    init(directory: URL? = nil) {
        if let directory {
            self.rootDir = directory
        } else {
            let nulaExt = URL.applicationSupportDirectory.appending(path: "Nula/Extensions", directoryHint: .isDirectory)
            let legacyExt = URL.applicationSupportDirectory.appending(path: "Orbit/Extensions", directoryHint: .isDirectory)
            if !FileManager.default.fileExists(atPath: nulaExt.path),
               FileManager.default.fileExists(atPath: legacyExt.path) {
                try? FileManager.default.createDirectory(at: nulaExt.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? FileManager.default.copyItem(at: legacyExt, to: nulaExt)
            }
            self.rootDir = nulaExt
        }
        self.registryURL = rootDir.appending(path: "registry.json")
        try? FileManager.default.createDirectory(at: rootDir, withIntermediateDirectories: true)
        loadRegistry()
        syncNativeWebExtensions()
    }

    var enabledCount: Int { items.filter(\.enabled).count }

    private static var defaultBuiltIns: [OrbitExtensionItem] {
        [
            OrbitExtensionItem(
                id: "orbit.adshield",
                name: tr("Cookie & Ad Shield", "Щит от рекламы и cookie"),
                version: "1.0",
                description: tr("Hides cookie banners and ads",
                                "Скрывает баннеры и рекламу"),
                enabled: true,
                kind: .builtIn,
                folderName: "",
                iconSymbol: "shield.lefthalf.filled",
                iconColor: "green"
            ),
            OrbitExtensionItem(
                id: "orbit.video",
                name: tr("Video Speed & PiP", "Видео-контроль (PiP)"),
                version: "1.0",
                description: tr("Alt+[ / ] speed, Alt+P for PiP",
                                "Alt+[ / ] скорость, Alt+P - PiP"),
                enabled: true,
                kind: .builtIn,
                folderName: "",
                iconSymbol: "pip.enter",
                iconColor: "blue"
            ),
            OrbitExtensionItem(
                id: "orbit.darkmode",
                name: tr("Smart Dark Mode", "Тёмная тема сайтов"),
                version: "1.0",
                description: tr("Dark theme for bright pages",
                                "Тёмный фон светлых сайтов"),
                enabled: false,
                kind: .builtIn,
                folderName: "",
                iconSymbol: "moon.stars.fill",
                iconColor: "indigo"
            ),
            OrbitExtensionItem(
                id: "orbit.reader",
                name: tr("Clean Reader", "Чистое чтение"),
                version: "1.0",
                description: tr("Removes popups & scroll locks",
                                "Убирает попапы и оверлеи"),
                enabled: false,
                kind: .builtIn,
                folderName: "",
                iconSymbol: "doc.plaintext",
                iconColor: "orange"
            )
        ]
    }

    private func loadRegistry() {
        var loaded = [OrbitExtensionItem]()
        if let data = try? Data(contentsOf: registryURL),
           let decoded = try? JSONDecoder().decode([OrbitExtensionItem].self, from: data) {
            loaded = decoded
        }
        // Ensure all built-ins exist and keep localized titles fresh while preserving user enabled toggle
        let enabledByID = Dictionary(uniqueKeysWithValues: loaded.map { ($0.id, $0.enabled) })
        var merged = Self.defaultBuiltIns.map { item -> OrbitExtensionItem in
            var copy = item
            if let saved = enabledByID[item.id] { copy.enabled = saved }
            return copy
        }
        let customs = loaded.filter { !$0.builtIn }
        merged.append(contentsOf: customs)
        items = merged
    }

    private func saveRegistry() {
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: registryURL, options: .atomic)
        }
    }

    func toggle(_ id: String) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].enabled.toggle()
        saveRegistry()
        syncNativeWebExtensions()
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
    }

    func setEnabled(_ id: String, _ enabled: Bool) {
        guard let i = items.firstIndex(where: { $0.id == id }), items[i].enabled != enabled else { return }
        items[i].enabled = enabled
        saveRegistry()
        syncNativeWebExtensions()
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
    }

    func remove(_ id: String) {
        guard let i = items.firstIndex(where: { $0.id == id }), !items[i].builtIn else { return }
        let folder = items[i].folderName
        items.remove(at: i)
        if !folder.isEmpty {
            try? FileManager.default.removeItem(at: rootDir.appending(path: folder))
        }
        saveRegistry()
        syncNativeWebExtensions()
        NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
    }

    /// Installs either an unpacked WebExtension folder (containing manifest.json) or a `.user.js` userscript.
    @discardableResult
    func install(from sourceURL: URL) throws -> OrbitExtensionItem {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: sourceURL.path, isDirectory: &isDir) else {
            throw OrbitExtensionError.unsupportedFormat
        }

        if isDir.boolValue || sourceURL.lastPathComponent == "manifest.json" {
            let folderURL = isDir.boolValue ? sourceURL : sourceURL.deletingLastPathComponent()
            let manifestURL = folderURL.appending(path: "manifest.json")
            guard fm.fileExists(atPath: manifestURL.path) else { throw OrbitExtensionError.missingManifest }
            guard let data = try? Data(contentsOf: manifestURL),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let rawName = json["name"] as? String else {
                throw OrbitExtensionError.invalidManifest
            }
            let cleanName = rawName.hasPrefix("__MSG_") ? folderURL.lastPathComponent : rawName
            let version = (json["version"] as? String) ?? "1.0"
            let rawDesc = (json["description"] as? String) ?? ""
            let desc = rawDesc.hasPrefix("__MSG_") ? tr("Installed WebExtension", "Установленное расширение") : rawDesc

            let extID = "ext.\(UUID().uuidString.lowercased())"
            let destDir = rootDir.appending(path: extID, directoryHint: .isDirectory)
            try fm.copyItem(at: folderURL, to: destDir)

            let item = OrbitExtensionItem(
                id: extID,
                name: cleanName,
                version: version,
                description: desc.isEmpty ? tr("WebExtension", "Веб-расширение") : desc,
                enabled: true,
                kind: .webExtension,
                folderName: extID,
                iconSymbol: "puzzlepiece.extension.fill",
                iconColor: "purple"
            )
            items.append(item)
            saveRegistry()
            syncNativeWebExtensions()
            NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
            return item
        } else if sourceURL.pathExtension.lowercased() == "js" {
            guard let text = try? String(contentsOf: sourceURL, encoding: .utf8) else {
                throw OrbitExtensionError.unsupportedFormat
            }
            let meta = Self.parseUserScriptMetadata(text)
            let extID = "us.\(UUID().uuidString.lowercased())"
            let destDir = rootDir.appending(path: extID, directoryHint: .isDirectory)
            try fm.createDirectory(at: destDir, withIntermediateDirectories: true)
            try text.write(to: destDir.appending(path: "script.user.js"), atomically: true, encoding: .utf8)

            let item = OrbitExtensionItem(
                id: extID,
                name: meta.name ?? sourceURL.deletingPathExtension().lastPathComponent,
                version: meta.version ?? "1.0",
                description: meta.description ?? tr("Custom userscript", "Пользовательский скрипт"),
                enabled: true,
                kind: .userScript,
                folderName: extID,
                iconSymbol: "chevron.left.forwardslash.chevron.right",
                iconColor: "teal"
            )
            items.append(item)
            saveRegistry()
            NotificationCenter.default.post(name: Self.didChangeNotification, object: self)
            return item
        }

        throw OrbitExtensionError.unsupportedFormat
    }

    /// Attaches macOS 15.4+ native `WKWebExtensionController` to a WKWebViewConfiguration when custom WebExtensions are enabled.
    func attachNativeController(to config: WKWebViewConfiguration) {
        if #available(macOS 15.4, *) {
            if let ctrl = nativeControllerStorage as? WKWebExtensionController, !ctrl.extensions.isEmpty {
                config.webExtensionController = ctrl
            }
        }
    }

    private func syncNativeWebExtensions() {
        guard #available(macOS 15.4, *) else { return }
        let enabledWebExts = items.filter { $0.enabled && $0.kind == .webExtension && !$0.folderName.isEmpty }
        guard !enabledWebExts.isEmpty else {
            nativeControllerStorage = nil
            return
        }
        let controller = (nativeControllerStorage as? WKWebExtensionController) ?? WKWebExtensionController()
        nativeControllerStorage = controller
        for ctx in controller.extensionContexts {
            try? controller.unload(ctx)
        }
        for item in enabledWebExts {
            let folder = rootDir.appending(path: item.folderName, directoryHint: .isDirectory)
            Task { @MainActor in
                if let ext = try? await WKWebExtension(resourceBaseURL: folder) {
                    let ctx = WKWebExtensionContext(for: ext)
                    try? controller.load(ctx)
                }
            }
        }
    }

    /// Compiles all enabled extension scripts for injection into a WKUserContentController.
    func compiledUserScripts() -> [WKUserScript] {
        var scripts = [WKUserScript]()
        for item in items where item.enabled {
            switch item.kind {
            case .builtIn:
                if let script = builtInScript(for: item.id) {
                    scripts.append(script)
                }
            case .webExtension:
                scripts.append(contentsOf: loadWebExtensionScripts(item))
            case .userScript:
                if let script = loadUserScript(item) {
                    scripts.append(script)
                }
            }
        }
        return scripts
    }

    private func builtInScript(for id: String) -> WKUserScript? {
        switch id {
        case "orbit.adshield":
            // Cosmetic hiding & ad/tracker network blocking run natively in WebKit's C++ WKContentRuleList (0ms JS/CSS cost).
            // Here we only expose a minimal no-op marker / extra cookie-overlay closer using exact IDs (zero [class*=] Bloom-filter penalty).
            let js = """
            (() => {
              if (window.__orbitAdShield) return; window.__orbitAdShield = 1;
              const style = document.createElement('style');
              style.id = 'orbit-adshield-css';
              style.textContent = '#CybotCookiebotDialog,#truste-consent-track,.didomi-popup-container{display:none!important}';
              (document.head || document.documentElement).appendChild(style);
            })();
            """
            return WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient)

        case "orbit.darkmode":
            let js = """
            (() => {
              if (window.__orbitDarkMode) return; window.__orbitDarkMode = 1;
              const meta = document.querySelector('meta[name="color-scheme"]');
              if (meta && /dark/i.test(meta.content)) return;
              const bg = getComputedStyle(document.documentElement).backgroundColor || getComputedStyle(document.body || document.documentElement).backgroundColor;
              const m = bg && bg.match(/rgba?\\((\\d+),\\s*(\\d+),\\s*(\\d+)/);
              if (m && (+m[1] + +m[2] + +m[3]) / 3 < 90) return;
              const style = document.createElement('style');
              style.id = 'orbit-darkmode-css';
              style.textContent = `
                html { filter: invert(0.92) hue-rotate(180deg) !important; background: #111 !important; }
                img, video, picture, canvas, iframe, [style*="background-image"] {
                  filter: invert(1) hue-rotate(180deg) !important;
                }
              `;
              (document.head || document.documentElement).appendChild(style);
            })();
            """
            return WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient)

        case "orbit.video":
            let js = """
            (() => {
              if (window.__orbitVideoCtrl) return; window.__orbitVideoCtrl = 1;
              let toast;
              function show(msg) {
                if (!toast) {
                  toast = document.createElement('div');
                  Object.assign(toast.style, {
                    position: 'fixed', top: '18px', right: '18px', zIndex: 2147483647,
                    padding: '6px 12px', borderRadius: '10px', background: 'rgba(18,18,22,0.82)',
                    color: '#fff', font: '600 13px -apple-system, sans-serif',
                    backdropFilter: 'blur(12px)', pointerEvents: 'none', transition: 'opacity .2s'
                  });
                  document.documentElement.appendChild(toast);
                }
                toast.textContent = msg; toast.style.opacity = '1';
                clearTimeout(toast._t);
                toast._t = setTimeout(() => { toast.style.opacity = '0'; }, 1200);
              }
              document.addEventListener('keydown', e => {
                if (!e.altKey || e.metaKey || e.ctrlKey) return;
                const v = [...document.querySelectorAll('video')].find(x => !x.paused) || document.querySelector('video');
                if (!v) return;
                if (e.code === 'BracketRight') {
                  e.preventDefault(); v.playbackRate = Math.min(4, +(v.playbackRate + 0.25).toFixed(2));
                  show(v.playbackRate + 'x');
                } else if (e.code === 'BracketLeft') {
                  e.preventDefault(); v.playbackRate = Math.max(0.25, +(v.playbackRate - 0.25).toFixed(2));
                  show(v.playbackRate + 'x');
                } else if (e.code === 'Digit0') {
                  e.preventDefault(); v.playbackRate = 1; show('1x');
                } else if (e.code === 'KeyP' && document.pictureInPictureEnabled) {
                  e.preventDefault();
                  if (document.pictureInPictureElement) document.exitPictureInPicture();
                  else v.requestPictureInPicture().catch(() => {});
                }
              }, true);
            })();
            """
            return WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient)

        case "orbit.reader":
            let js = """
            (() => {
              if (window.__orbitReader) return; window.__orbitReader = 1;
              const style = document.createElement('style');
              style.id = 'orbit-reader-css';
              style.textContent = `
                html, body { overflow: auto !important; }
                [class*="paywall" i], [id*="paywall" i], [class*="newsletter-popup" i] { display: none !important; }
              `;
              (document.head || document.documentElement).appendChild(style);
            })();
            """
            return WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient)

        default:
            return nil
        }
    }

    private func loadWebExtensionScripts(_ item: OrbitExtensionItem) -> [WKUserScript] {
        let dir = rootDir.appending(path: item.folderName, directoryHint: .isDirectory)
        let manifestURL = dir.appending(path: "manifest.json")
        guard let data = try? Data(contentsOf: manifestURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let contentScripts = json["content_scripts"] as? [[String: Any]] else { return [] }

        var out = [WKUserScript]()
        for entry in contentScripts {
            let matches = (entry["matches"] as? [String]) ?? ["<all_urls>"]
            let excludes = (entry["exclude_matches"] as? [String]) ?? []
            let runAt = (entry["run_at"] as? String) ?? "document_idle"
            let allFrames = (entry["all_frames"] as? Bool) ?? false
            let cssFiles = (entry["css"] as? [String]) ?? []
            let jsFiles = (entry["js"] as? [String]) ?? []

            var body = ""
            for rel in cssFiles {
                if let css = try? String(contentsOf: dir.appending(path: rel), encoding: .utf8),
                   let encoded = try? JSONEncoder().encode(css),
                   let literal = String(data: encoded, encoding: .utf8) {
                    body += "\n(() => { const s = document.createElement('style'); s.textContent = \(literal); (document.head || document.documentElement).appendChild(s); })();\n"
                }
            }
            for rel in jsFiles {
                if let js = try? String(contentsOf: dir.appending(path: rel), encoding: .utf8) {
                    body += "\n" + js + "\n"
                }
            }
            guard !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            let wrapped = Self.wrapWithURLMatcher(body: body, matches: matches, excludes: excludes)
            let time: WKUserScriptInjectionTime = runAt == "document_start" ? .atDocumentStart : .atDocumentEnd
            out.append(WKUserScript(source: wrapped, injectionTime: time, forMainFrameOnly: !allFrames, in: .defaultClient))
        }
        return out
    }

    private func loadUserScript(_ item: OrbitExtensionItem) -> WKUserScript? {
        let file = rootDir.appending(path: item.folderName).appending(path: "script.user.js")
        guard let source = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        let meta = Self.parseUserScriptMetadata(source)
        let matches = meta.matches.isEmpty ? ["<all_urls>"] : meta.matches
        let wrapped = Self.wrapWithURLMatcher(body: source, matches: matches, excludes: meta.excludes)
        let time: WKUserScriptInjectionTime = meta.runAt == "document-start" ? .atDocumentStart : .atDocumentEnd
        return WKUserScript(source: wrapped, injectionTime: time, forMainFrameOnly: true, in: .defaultClient)
    }

    struct UserScriptMeta {
        var name: String?
        var version: String?
        var description: String?
        var runAt: String?
        var matches: [String] = []
        var excludes: [String] = []
    }

    static func parseUserScriptMetadata(_ source: String) -> UserScriptMeta {
        var meta = UserScriptMeta()
        var inside = false
        for rawLine in source.components(separatedBy: .newlines).prefix(120) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.contains("==UserScript==") { inside = true; continue }
            if line.contains("==/UserScript==") { break }
            guard inside, line.hasPrefix("//") else { continue }
            let trimmed = line.dropFirst(2).trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("@") else { continue }
            let parts = trimmed.split(maxSplits: 1, whereSeparator: { $0.isWhitespace })
            guard parts.count == 2 else { continue }
            let key = String(parts[0]).lowercased()
            let val = String(parts[1]).trimmingCharacters(in: .whitespaces)
            switch key {
            case "@name": meta.name = val
            case "@version": meta.version = val
            case "@description": meta.description = val
            case "@run-at": meta.runAt = val
            case "@match", "@include": meta.matches.append(val)
            case "@exclude": meta.excludes.append(val)
            default: break
            }
        }
        return meta
    }

    private static func wrapWithURLMatcher(body: String, matches: [String], excludes: [String]) -> String {
        let mJSON = (try? JSONSerialization.data(withJSONObject: matches)).flatMap { String(data: $0, encoding: .utf8) } ?? "[\"<all_urls>\"]"
        let eJSON = (try? JSONSerialization.data(withJSONObject: excludes)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
        return """
        (() => {
          const __u = location.href;
          const __match = p => {
            if (p === '<all_urls>' || p === '*' || p === '*://*/*') return /^https?:\\/\\//.test(__u);
            const rx = '^' + p.replace(/[.+?^${}()|[\\]\\\\]/g, '\\\\$&').replace(/\\\\\\*/g, '.*').replace(/\\*/g, '.*') + '$';
            try { return new RegExp(rx, 'i').test(__u); } catch { return false; }
          };
          const __inc = \(mJSON), __exc = \(eJSON);
          if (!__inc.some(__match) || __exc.some(__match)) return;
          \(body)
        })();
        """
    }
}

/// Minimal Dia-style Extensions Popover from the toolbar puzzle icon.
struct OrbitExtensionsPopover: View {
    @ObservedObject var b: Browser
    @ObservedObject var manager = OrbitExtensionManager.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(tr("Extensions", "Расширения"))
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Button {
                    installExtension()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .semibold))
                        Text(tr("Add…", "Добавить…"))
                            .font(.system(size: 11.5, weight: .medium))
                    }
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

            VStack(spacing: 4) {
                ForEach(manager.items) { ext in
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(OrbitKit.accent(ext.iconColor))
                                .frame(width: 26, height: 26)
                            Image(systemName: ext.iconSymbol)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: 1) {
                            Text(ext.name)
                                .font(.system(size: 13, weight: .medium))
                                .lineLimit(1)
                            Text(ext.description)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 6)

                        Toggle("", isOn: Binding(
                            get: { ext.enabled },
                            set: { manager.setEnabled(ext.id, $0) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(scheme == .dark ? Color.white.opacity(0.04) : Color.black.opacity(0.025))
                    )
                }
            }

            HStack {
                Text(tr("Reload open tab to apply", "Обновите вкладку для применения"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(tr("Manage…", "Настроить…")) {
                    dismiss()
                    b.settings()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
            }
            .padding(.top, 2)
        }
        .padding(16)
        .frame(width: 326)
    }

    private func installExtension() {
        dismiss()
        DispatchQueue.main.async {
            let panel = NSOpenPanel()
            panel.message = tr("Select an unpacked WebExtension folder (manifest.json) or a .user.js file",
                               "Выберите папку расширения (с manifest.json) или файл .user.js")
            panel.canChooseDirectories = true
            panel.canChooseFiles = true
            panel.allowsMultipleSelection = false
            panel.allowedContentTypes = [.folder, .javaScript, .json]
            guard panel.runModal() == .OK, let url = panel.url else { return }
            do {
                let installed = try OrbitExtensionManager.shared.install(from: url)
                b.notice = tr("Installed extension: ", "Установлено расширение: ") + installed.name
            } catch {
                b.showError(error.localizedDescription)
            }
        }
    }
}
