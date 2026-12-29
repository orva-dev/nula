import AppKit
import WebKit
import SecurityInterface
import UniformTypeIdentifiers
import Combine

@MainActor private final class OrbitWebView: WKWebView {
    weak var owner: Page?
    override func willOpenMenu(_ menu: NSMenu, with event: NSEvent) {
        super.willOpenMenu(menu, with: event)
        owner?.appendActions(to: menu)
    }
}

/// WebKit retains its message handlers. Only the tab owner retains Page.
@MainActor private final class PageEvents: NSObject, WKScriptMessageHandler {
    weak var owner: Page?
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let owner, message.webView === owner.web,
              let data = message.body as? String, data.utf8.count <= 8192 else { return }
        owner.receive(data)
    }
}

@MainActor final class Page: NSObject, ObservableObject {
    let web: WKWebView
    let id: UUID
    /// Fires ONLY for chrome-visible state changes (loading, nav buttons, icon, media, error) — NEVER on estimatedProgress ticks!
    let chromeDidChange = PassthroughSubject<Void, Never>()
    private weak var browser: Browser?
    private let preview: Bool, popup: Bool
    private let controller = WKUserContentController()
    private let events = PageEvents()
    private var observations = [NSKeyValueObservation]()
    private var extObserver: NSObjectProtocol?
    private var link: (URL, Date)?
    private var retry: URL?
    private var generation = 0
    private var hasMedia = false, finished = false
    private var lastDialog = Date.distantPast
    private var promptActive = false
    @Published private(set) var icon: NSImage? { didSet { chromeDidChange.send() } }
    @Published private(set) var playing = false { didSet { if oldValue != playing { chromeDidChange.send() } } }
    @Published private(set) var muted = false { didSet { if oldValue != muted { chromeDidChange.send() } } }
    @Published private(set) var dirty = false
    @Published private(set) var error: String? { didSet { if oldValue != error { chromeDidChange.send() } } }
    var loading: Bool { web.isLoading }
    var progress: Double { web.estimatedProgress }
    var canBack: Bool { web.canGoBack }
    var canForward: Bool { web.canGoForward }
    var canDiscard: Bool {
        finished && !loading && !playing && !muted && !dirty && !hasMedia && !promptActive && !popup &&
        web.fullscreenState == .notInFullscreen && web.cameraCaptureState == .none &&
        web.microphoneCaptureState == .none && browser?.downloads.busy == false && error == nil
    }
    private var visible: Bool {
        guard let b = browser, web.window != nil else { return false }
        return preview || b.tab.id == id || b.space.split == id
    }

    init(b: Browser, id: UUID, configuration: WKWebViewConfiguration? = nil, preview: Bool = false) {
        self.browser = b
        self.id = id
        self.preview = preview
        self.popup = configuration != nil
        let config = configuration ?? WKWebViewConfiguration()
        let profile = preview ? b.profile : b.profileFor(id)
        if configuration == nil { config.websiteDataStore = b.dataStore }
        config.userContentController = controller
        // Full Safari WebKit token ensures Google Search result favicons, YouTube, and modern web apps render properly.
        config.applicationNameForUserAgent = "Version/18.4 Safari/605.1.15"
        config.defaultWebpagePreferences.preferredContentMode = .desktop
        config.suppressesIncrementalRendering = false
        config.preferences.javaScriptCanOpenWindowsAutomatically = profile.popups && !preview
        config.preferences.isFraudulentWebsiteWarningEnabled = true
        config.preferences.isElementFullscreenEnabled = true
        config.preferences.tabFocusesLinks = true
        config.preferences.isSiteSpecificQuirksModeEnabled = true
        config.upgradeKnownHostsToHTTPS = true
        if b.isPrivate {
            config.allowsInlinePredictions = false
            config.writingToolsBehavior = .none
        } else if !preview {
            OrbitExtensionManager.shared.attachNativeController(to: config)
        }
        controller.add(events, contentWorld: .defaultClient, name: "orbitPage")
        let view = OrbitWebView(frame: .zero, configuration: config)
        web = view
        super.init()
        installScripts()
        events.owner = self
        view.owner = self
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.allowsMagnification = true
        web.isInspectable = profile.inspect && !b.isPrivate && !preview
        observe(\.estimatedProgress, notifyChrome: false)
        observe(\.isLoading, notifyChrome: true)
        observe(\.canGoBack, notifyChrome: true)
        observe(\.canGoForward, notifyChrome: true)
        observe(\.title, notifyChrome: false)
        observe(\.url, notifyChrome: false)
        if !preview {
            extObserver = NotificationCenter.default.addObserver(
                forName: OrbitExtensionManager.didChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.installScripts() }
            }
        }
    }

    private func installScripts() {
        controller.removeAllUserScripts()
        // Main-frame-only avoids compiling/binding observer scripts into hundreds of sub-iframes (huge Speedometer 3 win!).
        controller.addUserScript(WKUserScript(source: Self.observer, injectionTime: .atDocumentStart,
                                              forMainFrameOnly: true, in: .defaultClient))
        if !preview {
            for script in OrbitExtensionManager.shared.compiledUserScripts() {
                controller.addUserScript(script)
            }
        }
    }

    private func observe<T>(_ keyPath: KeyPath<WKWebView,T>, notifyChrome: Bool) {
        let updateMetadata = keyPath == \WKWebView.title || keyPath == \WKWebView.url
        observations.append(web.observe(keyPath, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { [weak self] in
                guard let self, let b = self.browser else { return }
                self.objectWillChange.send()
                if notifyChrome { self.chromeDidChange.send() }
                guard !self.preview, self.finished, self.error == nil, !self.loading,
                      updateMetadata,
                      let url = self.web.url, safeURL(url.absoluteString) != nil else { return }
                b.update(self.id) {
                    $0.url = url.absoluteString
                    $0.title = String((self.web.title ?? "").prefix(512))
                }
            }
        })
    }

    func applyRules(_ rules: WKContentRuleList?, cosmetic: WKContentRuleList? = nil) {
        controller.removeAllContentRuleLists()
        if let rules { controller.add(rules) }
        if let cosmetic { controller.add(cosmetic) }
    }

    func load(_ url: URL) {
        guard let valid = safeURL(url.absoluteString) else {
            error = tr("Unsupported address", "Недопустимый адрес")
            return
        }
        let clean = (browser?.profileFor(id).blocking == true) ? OrbitFilter.stripTrackingParameters(from: valid) : valid
        retry = clean
        error = nil
        web.load(URLRequest(url: clean))
    }

    func stop() { web.stopLoading() }

    func shutdown() {
        observations.removeAll()
        if let extObserver {
            NotificationCenter.default.removeObserver(extObserver)
            self.extObserver = nil
        }
        controller.removeScriptMessageHandler(forName: "orbitPage", contentWorld: .defaultClient)
        browser = nil
        web.navigationDelegate = nil
        web.uiDelegate = nil
        web.stopLoading()
        web.pauseAllMediaPlayback(completionHandler: nil)
        web.setCameraCaptureState(.none, completionHandler: nil)
        web.setMicrophoneCaptureState(.none, completionHandler: nil)
        web.removeFromSuperview()
    }

    func mute() {
        muted.toggle()
        web.setAllMediaPlaybackSuspended(muted) { [weak self] in self?.refreshMedia() }
    }

    private func refreshMedia() {
        web.requestMediaPlaybackState { [weak self] state in
            guard let self else { return }
            if state != .none { self.hasMedia = true }
            if (state == .playing) != self.playing { self.playing = state == .playing }
        }
    }

    func find(_ text: String, backwards: Bool = false) {
        let options = WKFindConfiguration()
        options.backwards = backwards
        options.wraps = true
        options.caseSensitive = false
        web.find(text, configuration: options) { [weak self] result in
            if !result.matchFound && !text.isEmpty { self?.browser?.notice = tr("No matches", "Совпадений нет") }
        }
    }

    // Isolated world, no form values and no capabilities granted to the page.
    private static let observer = """
    (() => {
        const post = msg => window.webkit.messageHandlers.orbitPage.postMessage(msg);
        let dirty = false, queued = false;
        for (const event of ['input','change']) {
            document.addEventListener(event, e => {
                if (!dirty && e.isTrusted) { dirty = true; post('dirty'); }
            }, true);
        }
        for (const event of ['play','playing','pause','ended','volumechange']) {
            document.addEventListener(event, e => {
                if (queued || !e.isTrusted) return;
                queued = true; setTimeout(() => { post('media'); queued = false }, 150);
            }, true);
        }
        document.addEventListener('contextmenu', e => {
            if (!e.isTrusted) return;
            const href = e.target?.closest?.('a[href]')?.href;
            post('link:' + (typeof href === 'string' && href.length <= 8000 ? href : ''));
        },true);
    })()
    """

    fileprivate func receive(_ data: String) {
        if data == "dirty" { dirty = true }
        if data == "media" { hasMedia = true; refreshMedia() }
        if data.hasPrefix("link:") {
            link = safeURL(String(data.dropFirst(5))).map { ($0, Date()) }
        }
    }

    fileprivate func appendActions(to menu: NSMenu) {
        defer { link = nil }
        guard !preview, let (url, date) = link, date.timeIntervalSinceNow > -2 else { return }
        menu.addItem(.separator())
        for (index, title) in [tr("Open in Preview","Открыть в предпросмотре"),
                               tr("Open in Split View","Открыть рядом"),
                               tr("Copy Link Address","Скопировать ссылку")].enumerated() {
            let item = menu.addItem(withTitle: title, action: #selector(linkAction(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = url
            item.tag = index
        }
    }

    @objc private func linkAction(_ item: NSMenuItem) {
        guard let b = browser, visible, let url = item.representedObject as? URL else { return }
        switch item.tag {
        case 0: b.openPreview(url)
        case 1: split(url, in: b)
        default:
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(url.absoluteString, forType: .string)
        }
    }

    private func split(_ url: URL, in b: Browser) {
        b.newTab(url.absoluteString, background: true)
        b.toggleSplit(b.space.tabs.last?.id)
    }

    /// Discovers the best `<link rel="icon">` / `apple-touch-icon` (including CDN subdomains) and caches cleanly via OrbitFaviconCache.
    private func fetchIcon() {
        let version = generation
        guard let pageURL = web.url, safeURL(pageURL.absoluteString) != nil else { return }
        let saveToDisk = !(browser?.isPrivate ?? true)
        let script = """
        const links = [...document.querySelectorAll('link[rel*="icon" i]')].filter(l => l.href);
        const rank = l => {
          const r = (l.rel || '').toLowerCase();
          const sz = parseInt((l.getAttribute('sizes') || '').split('x')[0], 10) || 0;
          if (r.includes('apple-touch-icon')) return 300 + sz;
          if (r.includes('icon')) return 200 + sz;
          return sz;
        };
        links.sort((a, b) => rank(b) - rank(a));
        return links[0]?.href || '';
        """
        web.callAsyncJavaScript(script, arguments: [:], in: nil, in: .defaultClient) { [weak self] result in
            guard let self, self.generation == version else { return }
            let rawHref = (try? result.get() as? String) ?? ""
            let iconURL = rawHref.isEmpty ? nil : safeURL(rawHref)
            OrbitFaviconCache.shared.fetch(iconURL: iconURL, forPageURL: pageURL, saveToDisk: saveToDisk) { [weak self] img in
                guard let self, self.generation == version, let img else { return }
                self.icon = img
            }
        }
    }
}

extension Page: WKNavigationDelegate {
    func webView(_ view: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        guard let b = browser, let url = action.request.url else { decisionHandler(.cancel); return }
        let scheme = url.scheme?.lowercased() ?? ""
        let main = action.targetFrame?.isMainFrame ?? true
        if scheme == "about" && ["about:blank", "about:srcdoc"].contains(url.absoluteString) {
            // Allow empty popups and srcdoc iframes, never obscure an existing tab's address.
            decisionHandler(!main || view.url == nil || view.url?.scheme == "about" ? .allow : .cancel)
            return
        }
        if scheme == "blob" && action.shouldPerformDownload {
            decisionHandler(preview ? .cancel : .download)
            return
        }
        if !main && ["blob", "data"].contains(scheme) { decisionHandler(.allow); return }
        guard safeURL(url.absoluteString) != nil else {
            decisionHandler(.cancel)
            if main, !preview, visible, action.navigationType == .linkActivated,
               ["mailto","tel","facetime","facetime-audio"].contains(scheme),
               url.absoluteString.utf8.count <= 2048,
               confirm(tr("Open another app?", "Открыть другое приложение?"), url.absoluteString) {
                NSWorkspace.shared.open(url)
            }
            return
        }
        if action.shouldPerformDownload { decisionHandler(preview ? .cancel : .download); return }
        if main, b.profileFor(id).blocking, action.navigationType == .linkActivated {
            let cleaned = OrbitFilter.stripTrackingParameters(from: url)
            if cleaned != url {
                decisionHandler(.cancel)
                load(cleaned)
                return
            }
        }
        if visible, !preview, action.navigationType == .linkActivated {
            if action.modifierFlags.contains(.command) || action.buttonNumber == 2 {
                decisionHandler(.cancel)
                b.newTab(url.absoluteString, background: !action.modifierFlags.contains(.shift))
                return
            }
            if action.modifierFlags.contains(.option) {
                decisionHandler(.cancel)
                b.openPreview(url)
                return
            }
            if action.modifierFlags.contains(.shift) {
                decisionHandler(.cancel)
                split(url, in: b)
                return
            }
        }
        decisionHandler(.allow)
    }

    func webView(_ view: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void) {
        let disposition = (response.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        if disposition.lowercased().trimmingCharacters(in: .whitespaces).hasPrefix("attachment") ||
            (!response.canShowMIMEType && response.isForMainFrame) {
            decisionHandler(preview ? .cancel : .download)
        } else { decisionHandler(.allow) }
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        accept(download)
    }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        accept(download)
    }
    private func accept(_ download: WKDownload) {
        guard let browser, !preview else { download.cancel(nil); return }
        browser.downloads.accept(download)
    }

    func webView(_ view: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        error = nil
        if let url = view.url, safeURL(url.absoluteString) != nil { retry = url }
    }

    func webView(_ view: WKWebView, didCommit navigation: WKNavigation!) {
        generation += 1
        dirty = false
        finished = false
        icon = view.url.flatMap { OrbitFaviconCache.shared.cachedIcon(for: $0.absoluteString) }
        hasMedia = false
        playing = false
        link = nil
        guard !preview, let b = browser, let url = view.url,
              safeURL(url.absoluteString) != nil else { return }
        retry = url
        b.update(id) { tab in tab.url = url.absoluteString; tab.title = "" }
        view.pageZoom = min(4, max(0.3, b.profileFor(id).zoom[url.host ?? ""] ?? 1))
    }

    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
        guard let url = view.url, safeURL(url.absoluteString) != nil else { return }
        finished = true
        retry = url
        if !preview {
            browser?.committed(id, url: url, title: String((view.title ?? url.host ?? "").prefix(512)))
        }
        fetchIcon()
        refreshMedia()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        report(error as NSError)
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        report(error as NSError)
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        error = tr("The web content process stopped. Reload this tab.", "Процесс страницы завершился. Обновите вкладку.")
        finished = false
    }

    private func report(_ failure: NSError) {
        if (failure.domain == NSURLErrorDomain && failure.code == NSURLErrorCancelled) ||
            (failure.domain == "WebKitErrorDomain" && failure.code == 102) { return }
        if let failedURL = failure.userInfo[NSURLErrorFailingURLErrorKey] as? URL,
           safeURL(failedURL.absoluteString) != nil { retry = failedURL }
        let host = retry?.host ?? ""
        if failure.domain == NSURLErrorDomain && (-1206 ... -1200).contains(failure.code) {
            error = tr("Could not verify the secure connection to ", "Не удалось проверить защищённое соединение с ") +
                host + ". " + failure.localizedDescription
        } else {
            error = host.isEmpty ? failure.localizedDescription : host + "\n" + failure.localizedDescription
        }
    }

    func webView(_ view: WKWebView, didReceive challenge: URLAuthenticationChallenge,
                 completionHandler: @escaping @MainActor (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let target = challenge.protectionSpace
        guard [NSURLAuthenticationMethodHTTPBasic, NSURLAuthenticationMethodHTTPDigest].contains(target.authenticationMethod) else {
            // Includes server trust. Never synthesize a trust credential or override certificate validation.
            completionHandler(.performDefaultHandling, nil)
            return
        }
        guard !preview, visible, !promptActive, challenge.previousFailureCount < 3,
              !target.isProxy(), target.protocol == "https" || ["127.0.0.1", "localhost", "::1"].contains(target.host)
        else { completionHandler(.cancelAuthenticationChallenge, nil); return }
        promptActive = true
        defer { promptActive = false }
        let dialog = NSAlert()
        dialog.messageText = tr("Sign in to ", "Войти на ") + target.host + ":" + String(target.port)
        dialog.informativeText = tr("HTTP authentication. Nula does not save this password.",
                                    "HTTP-аутентификация. Nula не сохраняет этот пароль.")
        let user = NSTextField(), password = NSSecureTextField()
        user.placeholderString = tr("User name", "Имя пользователя")
        password.placeholderString = tr("Password", "Пароль")
        let stack = NSStackView(views: [user, password])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.frame = NSRect(x: 0, y: 0, width: 320, height: 64)
        for field in [user, password] { field.widthAnchor.constraint(equalToConstant: 320).isActive = true }
        dialog.accessoryView = stack
        dialog.window.initialFirstResponder = user
        dialog.addButton(withTitle: tr("Sign In","Войти"))
        dialog.addButton(withTitle: tr("Cancel","Отмена"))
        if dialog.runModal() == .alertFirstButtonReturn {
            let credential = URLCredential(user: user.stringValue, password: password.stringValue, persistence: .none)
            password.stringValue = ""
            completionHandler(.useCredential, credential)
        } else { completionHandler(.cancelAuthenticationChallenge, nil) }
    }
}

extension Page: WKUIDelegate {
    func webView(_ view: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        guard !preview, visible, let b = browser, action.targetFrame == nil,
              configuration.websiteDataStore === web.configuration.websiteDataStore else { return nil }
        if let url = action.request.url, url.absoluteString != "about:blank", safeURL(url.absoluteString) == nil { return nil }
        // WebKit enforces the user gesture requirement via javaScriptCanOpenWindowsAutomatically.
        return b.popup(configuration)
    }

    func webViewDidClose(_ view: WKWebView) {
        if popup && !preview { browser?.close(id) }
    }

    private func originLabel(_ origin: WKSecurityOrigin) -> String {
        let port = origin.port > 0 ? ":\(origin.port)" : ""
        return "\(origin.protocol)://\(origin.host)\(port)"
    }

    private func beginDialog() -> Bool {
        guard visible, !preview, !promptActive, Date().timeIntervalSince(lastDialog) > 0.75 else { return false }
        promptActive = true
        return true
    }

    private func endDialog() {
        lastDialog = Date()
        promptActive = false
    }

    func webView(_ view: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor () -> Void) {
        guard beginDialog() else { completionHandler(); return }
        let alert = NSAlert()
        alert.messageText = originLabel(frame.securityOrigin)
        alert.informativeText = String(message.prefix(2000))
        alert.runModal()
        endDialog()
        completionHandler()
    }

    func webView(_ view: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor (Bool) -> Void) {
        guard beginDialog() else { completionHandler(false); return }
        let result = confirm(originLabel(frame.securityOrigin), String(message.prefix(2000)))
        endDialog()
        completionHandler(result)
    }

    func webView(_ view: WKWebView, runJavaScriptTextInputPanelWithPrompt message: String, defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor (String?) -> Void) {
        guard beginDialog() else { completionHandler(nil); return }
        let result = prompt(originLabel(frame.securityOrigin) + "\n" + message.prefix(500), value: String((defaultText ?? "").prefix(2000)))
        endDialog()
        completionHandler(result)
    }

    func webView(_ view: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor ([URL]?) -> Void) {
        guard visible, !preview, !promptActive else { completionHandler(nil); return }
        promptActive = true
        let panel = NSOpenPanel()
        panel.message = tr("Upload to ", "Отправить на ") + originLabel(frame.securityOrigin)
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.canChooseFiles = !parameters.allowsDirectories
        let result = panel.runModal() == .OK ? panel.urls : nil
        promptActive = false
        completionHandler(result)
    }

    func webView(_ view: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void) {
        let kinds: [String]
        switch type {
        case .camera: kinds = ["camera"]
        case .microphone: kinds = ["microphone"]
        case .cameraAndMicrophone: kinds = ["camera", "microphone"]
        @unknown default: decisionHandler(.deny); return
        }
        decisionHandler(permission(kinds, for: origin, frame: frame))
    }

    #if compiler(>=6.4)
    @available(macOS 27.0, *)
    func webView(_ view: WKWebView, requestGeolocationPermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void) {
        decisionHandler(permission(["location"], for: origin, frame: frame))
    }
    #endif

    private func permission(_ kinds: [String], for origin: WKSecurityOrigin, frame: WKFrameInfo) -> WKPermissionDecision {
        guard let b = browser, visible, !preview, frame.isMainFrame, !promptActive, !origin.host.isEmpty,
              originLabel(frame.securityOrigin) == originLabel(origin),
              origin.protocol == "https" || ["127.0.0.1", "localhost", "::1"].contains(origin.host)
        else { return .deny }
        let label = originLabel(origin)
        let keys = kinds.map { $0 + " " + label }
        let decisions = b.profileFor(id).permissions
        guard !keys.contains(where: { decisions[$0] == "deny" }) else { return .deny }
        if !b.isPrivate && keys.allSatisfy({ decisions[$0] == "allow" }) { return .grant }
        let names = kinds.map { kind in
            switch kind {
            case "location": return tr("location", "геопозиция")
            case "camera": return tr("camera", "камера")
            default: return tr("microphone", "микрофон")
            }
        }.joined(separator: ", ")
        let alert = NSAlert()
        alert.messageText = tr("Website permission", "Запрос доступа")
        alert.informativeText = label + "\n" + names
        alert.addButton(withTitle: tr("Deny","Запретить"))
        alert.addButton(withTitle: tr("Allow","Разрешить"))
        alert.showsSuppressionButton = !b.isPrivate
        alert.suppressionButton?.title = tr("Remember for this profile","Запомнить для этого профиля")
        promptActive = true
        let allow = alert.runModal() == .alertSecondButtonReturn
        promptActive = false
        if !b.isPrivate && alert.suppressionButton?.state == .on {
            b.editProfile(for: id) { profile in
                for key in keys { profile.permissions[key] = allow ? "allow" : "deny" }
            }
        }
        return allow ? .grant : .deny
    }
}

extension Page {
    func action(_ command: String) {
        guard let b = browser else { return }
        switch command {
        case "back": web.goBack()
        case "forward": web.goForward()
        case "stop": stop()
        case "reload", "hardReload":
            if error != nil, let retry { load(retry) }
            else if command == "hardReload" { web.reloadFromOrigin() }
            else { web.reload() }
        case "zoomIn", "zoomOut", "zoomReset":
            let delta: Double = command == "zoomIn" ? 0.1 : -0.1
            let zoom = command == "zoomReset" ? 1 : min(4, max(0.3, web.pageZoom + delta))
            web.pageZoom = zoom
            if let host = web.url?.host, !preview {
                b.editProfile(for: id) { $0.zoom[host] = zoom }
            }
            b.notice = "\(Int((zoom * 100).rounded()))%"
        case "print": web.printOperation(with: .shared).run()
        case "certificate":
            guard let trust = web.serverTrust else {
                b.showError(tr("No TLS certificate for this page.", "У страницы нет TLS-сертификата."))
                return
            }
            SFCertificatePanel.shared().runModal(for: trust, showGroup: true)
        case "source":
            web.evaluateJavaScript("document.documentElement.outerHTML.slice(0,2000000)", in: nil, in: .defaultClient) { [weak self] result in
                guard let self, let b = self.browser else { return }
                switch result {
                case .success(let html):
                    guard let text = html as? String else { return }
                    let dialog = NSAlert()
                    dialog.messageText = tr("Page DOM • first 2 million characters", "DOM страницы • первые 2 млн знаков")
                    let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 640, height: 410))
                    scroll.hasVerticalScroller = true
                    let editor = NSTextView(frame: scroll.bounds)
                    editor.autoresizingMask = [.width]
                    editor.isVerticallyResizable = true
                    editor.isEditable = false
                    editor.isRichText = false
                    editor.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
                    editor.string = text
                    editor.usesFindPanel = true
                    scroll.documentView = editor
                    dialog.accessoryView = scroll
                    dialog.runModal()
                case .failure(let err): b.showError(err.localizedDescription)
                }
            }
        case "inspect":
            guard !b.isPrivate && !preview else {
                b.showError(tr("Inspection is off in private windows.", "В приватном окне инспектор отключён."))
                return
            }
            if !web.isInspectable {
                guard confirm(tr("Enable Web Inspector for this tab?", "Включить веб-инспектор для вкладки?"),
                              tr("Connected inspectors can read and change this tab until you close it.",
                                 "Подключённый инспектор сможет читать и менять содержимое вкладки до её закрытия.")) else { return }
                web.isInspectable = true
            }
            b.notice = tr("In Safari, choose Develop → this Mac → Nula → page.",
                          "В Safari откройте «Разработка» → этот Mac → Nula → страница.")
        case "save", "capture", "archive":
            export(command)
        default: break
        }
    }

    private func export(_ command: String) {
        let type: UTType = command == "capture" ? .png : command == "archive" ? (UTType(filenameExtension: "webarchive") ?? .data) : .pdf
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Nula." + (type.preferredFilenameExtension ?? "webarchive")
        panel.allowedContentTypes = [type]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task { [weak self] in
            guard let self else { return }
            do {
                let bytes: Data
                switch command {
                case "capture":
                    let image = try await web.takeSnapshot(configuration: nil)
                    guard let tiff = image.tiffRepresentation,
                          let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
                    else { throw CocoaError(.fileWriteUnknown) }
                    bytes = png
                case "archive":
                    bytes = try await withCheckedThrowingContinuation { cont in
                        self.web.createWebArchiveData { result in cont.resume(with: result) }
                    }
                default:
                    bytes = try await web.pdf()
                }
                try bytes.write(to: url, options: .atomic)
            } catch { browser?.showError(error.localizedDescription) }
        }
    }
}
