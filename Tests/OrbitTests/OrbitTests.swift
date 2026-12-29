import XCTest
import SQLite3
import WebKit
import SwiftUI
@testable import Orbit

final class OrbitTests: XCTestCase {

    // MARK: - Address & URL Validation

    func testSafeURLAcceptsValidHTTPAndHTTPS() {
        XCTAssertEqual(safeURL("https://example.com/path?a=1#top")?.host, "example.com")
        XCTAssertEqual(safeURL("http://localhost:3000/api")?.port, 3000)
        XCTAssertEqual(safeURL("http://127.0.0.1:8080")?.host, "127.0.0.1")
        XCTAssertEqual(safeURL("http://[::1]:5173")?.port, 5173)
    }

    func testSafeURLRejectsUnsafeSchemesAndMalformedInputs() {
        XCTAssertNil(safeURL("javascript:alert(1)"))
        XCTAssertNil(safeURL("file:///etc/passwd"))
        XCTAssertNil(safeURL("data:text/html,<h1>hi</h1>"))
        XCTAssertNil(safeURL("ftp://example.com/file"))
        XCTAssertNil(safeURL("https://user:pass@example.com"))
        XCTAssertNil(safeURL("https://example.com\\evil"))
        XCTAssertNil(safeURL("https://example.com/\u{0007}"))
        XCTAssertNil(safeURL("https://example.com:99999"))
        XCTAssertNil(safeURL(""))
    }

    func testAddressResolution() {
        let profile = Profile(name: "Test")

        // Direct URLs
        XCTAssertEqual(Address.resolve("https://orva.dev", profile: profile)?.absoluteString, "https://orva.dev")
        XCTAssertEqual(Address.resolve("example.com/docs", profile: profile)?.absoluteString, "https://example.com/docs")

        // Local development hosts default to http
        XCTAssertEqual(Address.resolve("localhost:3000", profile: profile)?.absoluteString, "http://localhost:3000")
        XCTAssertEqual(Address.resolve("127.0.0.1:8080/health", profile: profile)?.absoluteString, "http://127.0.0.1:8080/health")

        // Search queries
        let searchURL = Address.resolve("swift concurrency guide", profile: profile)
        XCTAssertEqual(searchURL?.host, "duckduckgo.com")
        XCTAssertTrue(searchURL?.absoluteString.contains("swift") == true)

        // Custom keywords
        let ghURL = Address.resolve("gh orbit browser", profile: profile)
        XCTAssertEqual(ghURL?.host, "github.com")
        let gURL = Address.resolve("g macos webkit", profile: profile)
        XCTAssertEqual(gURL?.host, "www.google.com")

        // Unsafe schemes rejected
        XCTAssertNil(Address.resolve("javascript:void(0)", profile: profile))
        XCTAssertNil(Address.resolve("file:///Users", profile: profile))
        XCTAssertNil(Address.resolve("   ", profile: profile))
    }

    func testCalculator() {
        var c1 = Calculator("2 + 3 * 4")
        XCTAssertEqual(c1.result(), "14")

        var c2 = Calculator("(10 - 4) / 2")
        XCTAssertEqual(c2.result(), "3")

        var c3 = Calculator("-5 + 12.5")
        XCTAssertEqual(c3.result(), "7.5")

        var c4 = Calculator("42")
        XCTAssertNil(c4.result(), "Plain numbers without operators should not trigger calculator")

        var c5 = Calculator("10 / 0")
        XCTAssertNil(c5.result(), "Division by zero should return nil")

        var c6 = Calculator("alert(1)")
        XCTAssertNil(c6.result())
    }

    // MARK: - Content Filtering

    func testOrbitFilterDomainValidation() {
        XCTAssertEqual(OrbitFilter.domain("  Tracker.Example.COM "), "tracker.example.com")
        XCTAssertEqual(OrbitFilter.domain("sub-1.ads.net"), "sub-1.ads.net")
        XCTAssertNil(OrbitFilter.domain(""))
        XCTAssertNil(OrbitFilter.domain("-bad.com"))
        XCTAssertNil(OrbitFilter.domain("bad-.com"))
        XCTAssertNil(OrbitFilter.domain("https://example.com"))
        XCTAssertNil(OrbitFilter.domain("has space.com"))
        XCTAssertNil(OrbitFilter.domain("a..b.com"))
    }

    func testOrbitFilterEncodeJSON() throws {
        var profile = Profile(name: "FilterTest")
        profile.rules = """
        # comment line
        ads.example.com
        invalid host!
        tracker.test
        """
        profile.exceptions = ["trusted.example.org"]

        let (json, skipped) = try OrbitFilter.encode(profile)
        XCTAssertTrue(skipped, "Invalid line should set skipped flag")

        let data = try XCTUnwrap(json.data(using: .utf8))
        let parsed = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        // Built-in thirdParty + 2 valid custom domains
        XCTAssertEqual(parsed.count, OrbitFilter.thirdParty.count + 2)

        let firstTrigger = try XCTUnwrap(parsed.first?["trigger"] as? [String: Any])
        XCTAssertEqual(firstTrigger["unless-domain"] as? [String], ["trusted.example.org"])
    }

    // MARK: - Bookmark HTML Import / Export

    func testBookmarkHTMLRoundTripAndSanitization() {
        let entries = [
            Entry(title: "Apple & Co <Dev>", url: "https://developer.apple.com", folder: "Work / Docs"),
            Entry(title: "GitHub", url: "https://github.com/orva-dev", folder: "Work / Code"),
            Entry(title: "Unsafe", url: "javascript:alert(1)", folder: "Bad"),
            Entry(title: "Top Level", url: "https://example.org", folder: "")
        ]

        let exported = BookmarkHTML.write(entries)
        let imported = BookmarkHTML.read(exported)

        XCTAssertEqual(imported.count, 3, "Unsafe javascript: bookmark must be excluded")
        XCTAssertEqual(imported[0].title, "Apple & Co <Dev>")
        XCTAssertEqual(imported[0].url, "https://developer.apple.com")
        XCTAssertEqual(imported[0].folder, "Work / Docs")
        XCTAssertEqual(imported[1].folder, "Work / Code")
        XCTAssertEqual(imported[2].folder, "")
    }

    func testBookmarkHTMLDeduplicatesAndUnescapesEntities() {
        let html = """
        <!DOCTYPE NETSCAPE-Bookmark-file-1>
        <DL><p>
            <DT><H3>Design &amp; UI</H3>
            <DL><p>
                <DT><A HREF="https://example.com/a?x=1&amp;y=2">Doc &#39;One&#39;</A>
                <DT><A HREF="https://example.com/a?x=1&amp;y=2">Duplicate</A>
                <DT><A HREF="file:///etc/passwd">Local File</A>
            </DL><p>
        </DL><p>
        """
        let imported = BookmarkHTML.read(Data(html.utf8))
        XCTAssertEqual(imported.count, 1)
        XCTAssertEqual(imported[0].title, "Doc 'One'")
        XCTAssertEqual(imported[0].url, "https://example.com/a?x=1&y=2")
        XCTAssertEqual(imported[0].folder, "Design & UI")
    }

    // MARK: - Downloads Safe Filename

    func testDownloadsSafeName() {
        XCTAssertEqual(Downloads.safeName("report.pdf"), "report.pdf")
        XCTAssertEqual(Downloads.safeName("../../etc/passwd"), "etcpasswd")
        XCTAssertEqual(Downloads.safeName("..."), "Download")
        XCTAssertEqual(Downloads.safeName("   "), "Download")
        let longName = String(repeating: "a", count: 300) + ".zip"
        let safe = Downloads.safeName(longName)
        XCTAssertLessThanOrEqual(safe.utf8.count, 220)
        XCTAssertTrue(safe.hasSuffix(".zip"))
    }

    // MARK: - Storage Persistence & Damaged Snapshot Recovery

    func testDatabaseWriteReadAndCorruptLatestRecovery() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("OrbitTest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let dbURL = dir.appendingPathComponent("Library.sqlite")

        let db = try Database(url: dbURL)
        // Fresh database returns valid default archive
        let initial = try db.read()
        XCTAssertTrue(initial.valid)
        XCTAssertFalse(db.recovered)

        // Write snapshot 1
        var state1 = initial
        state1.profiles[0].name = "Work Profile"
        state1.profiles[0].bookmarks.append(Entry(title: "Orbit", url: "https://orva.dev"))
        try db.write(state1)

        // Write snapshot 2
        var state2 = state1
        state2.profiles[0].name = "Updated Profile"
        try db.write(state2)

        let reloaded = try db.read()
        XCTAssertEqual(reloaded.profiles[0].name, "Updated Profile")
        XCTAssertFalse(db.recovered)

        // Corrupt the latest snapshot directly in SQLite to test automatic fallback recovery
        var rawDB: OpaquePointer?
        XCTAssertEqual(sqlite3_open(dbURL.path, &rawDB), SQLITE_OK)
        let sql = "UPDATE snapshots SET payload = X'DEADBEEF' WHERE id = (SELECT max(id) FROM snapshots);"
        XCTAssertEqual(sqlite3_exec(rawDB, sql, nil, nil, nil), SQLITE_OK)
        sqlite3_close(rawDB)

        let db2 = try Database(url: dbURL)
        let recoveredArchive = try db2.read()
        XCTAssertTrue(db2.recovered, "Database should report recovery from previous snapshot")
        XCTAssertEqual(recoveredArchive.profiles[0].name, "Work Profile")
        XCTAssertEqual(recoveredArchive.profiles[0].bookmarks.first?.url, "https://orva.dev")
    }

    func testDatabaseRejectsFutureSchemaVersion() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("OrbitFuture-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let dbURL = dir.appendingPathComponent("Library.sqlite")

        _ = try Database(url: dbURL)
        var rawDB: OpaquePointer?
        XCTAssertEqual(sqlite3_open(dbURL.path, &rawDB), SQLITE_OK)
        XCTAssertEqual(sqlite3_exec(rawDB, "PRAGMA user_version = 99;", nil, nil, nil), SQLITE_OK)
        sqlite3_close(rawDB)

        XCTAssertThrowsError(try Database(url: dbURL)) { error in
            XCTAssertEqual(error as? StorageError, .future)
        }
    }

    // MARK: - Browser State, Workspaces, Tabs, Split View & Private Mode

    @MainActor
    func testBrowserWorkspaceTabAndSplitLifecycle() throws {
        let hub = try Hub(db: nil, privateMode: false)
        let browser = Browser(hub: hub, session: hub.state.windows[0])

        // Exercise session logic without persistent stores, rule compilation or network requests.
        hub.stores[browser.profile.id] = .nonPersistent()
        browser.ruleGeneration[browser.profile.id] = UUID()
        // Initial tab
        XCTAssertEqual(browser.space.tabs.count, 1)
        let firstID = browser.tab.id

        // New tab & selection
        browser.newTab("https://example.com")
        XCTAssertEqual(browser.space.tabs.count, 2)
        let secondID = browser.tab.id
        XCTAssertNotEqual(firstID, secondID)
        XCTAssertEqual(browser.tab.url, "https://example.com")

        // Bookmark & favorite
        browser.bookmark()
        XCTAssertEqual(browser.profile.bookmarks.count, 1)
        browser.favorite()
        XCTAssertEqual(browser.space.favorites.count, 1)

        // Split view & swap
        browser.toggleSplit(firstID)
        XCTAssertEqual(browser.space.split, firstID)
        browser.swap()
        XCTAssertEqual(browser.tab.id, firstID)
        XCTAssertEqual(browser.space.split, secondID)
        browser.toggleSplit()
        XCTAssertNil(browser.space.split)

        // Close & reopen tab
        browser.close(secondID)
        XCTAssertEqual(browser.space.tabs.count, 1)
        XCTAssertEqual(browser.profile.closed.count, 1)
        browser.reopen()
        XCTAssertEqual(browser.space.tabs.count, 2)
        XCTAssertEqual(browser.tab.url, "https://example.com")

        // Workspaces & profiles
        browser.addSpace("Development", profileID: browser.profile.id, icon: "hammer")
        XCTAssertEqual(browser.spaces.count, 2)
        XCTAssertEqual(browser.space.name, "Development")

        browser.addProfile("Research")
        XCTAssertEqual(browser.profiles.count, 2)
        XCTAssertEqual(browser.profile.name, "Research")

        browser.shutdown()
    }

    @MainActor
    func testPrivateBrowserDoesNotRecordHistoryOrClosedTabs() throws {
        let hub = try Hub(db: nil, privateMode: true)
        XCTAssertTrue(hub.isPrivate)
        XCTAssertFalse(hub.store(hub.state.profiles[0].id).isPersistent)

        let browser = Browser(hub: hub, session: hub.state.windows[0])
        let tabID = browser.tab.id
        browser.committed(tabID, url: URL(string: "https://example.org")!, title: "Example")
        XCTAssertTrue(browser.profile.history.isEmpty, "Private browsing must not record history")

        browser.close(tabID)
        XCTAssertTrue(browser.profile.closed.isEmpty, "Private browsing must not record closed tabs")
        browser.shutdown()
    }
}

extension OrbitTests {
    @MainActor
    func testLegacySnapshotAndPrivateDatabaseBoundary() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let source = dir.appendingPathComponent("v1.sqlite")
        let copy = dir.appendingPathComponent("copy.sqlite")
        var old = Archive()
        XCTAssertEqual(old.profiles[0].memory, 0)
        old.profiles[0].name = "Synthetic"
        old.profiles[0].memory = 0
        old.profiles[0].minutes = 17
        let hex = try JSONEncoder().encode(old).map { String(format:"%02x", $0) }.joined()
        var raw: OpaquePointer?
        XCTAssertEqual(sqlite3_open(source.path, &raw), SQLITE_OK)
        let sql = """
        CREATE TABLE snapshots(id INTEGER PRIMARY KEY, payload BLOB NOT NULL);
        INSERT INTO snapshots(payload) VALUES(X'\(hex)');
        PRAGMA user_version=1;
        """
        XCTAssertEqual(sqlite3_exec(raw, sql, nil, nil, nil), SQLITE_OK)
        XCTAssertEqual(sqlite3_close(raw), SQLITE_OK)
        try FileManager.default.copyItem(at: source, to: copy)
        let db = try Database(url: copy)
        let migrated = try db.read()
        XCTAssertEqual(migrated.windows.first?.id, old.windows.first?.id)
        XCTAssertEqual(migrated.profiles.first?.memory, 0)
        XCTAssertEqual(migrated.profiles.first?.minutes, 17)
        try db.write(migrated)
        let privateHub = try Hub(db: db, privateMode: true)
        XCTAssertNil(privateHub.db)
        XCTAssertNotEqual(privateHub.state.profiles.first?.id, old.profiles.first?.id)
        privateHub.state.profiles[0].name = "Private"
        privateHub.save(sync: true)
        XCTAssertEqual(try Database(url: copy).read().profiles.first?.name, "Synthetic")
    }

    @MainActor
    func testLazyTabsReorderAndWebIdentity() throws {
        let hub = try Hub(privateMode: true)
        let b = Browser(hub: hub, session: hub.state.windows[0])
        defer { b.shutdown() }
        b.profile.blocking = false
        let first = b.tab.id
        for i in 0..<40 { b.newTab("https://example.invalid/\(i)", background:true) }
        XCTAssertTrue(b.pages.isEmpty)
        b.newTab("javascript:alert(1)", background:true)
        XCTAssertEqual(b.space.tabs.count, 41)
        let last = try XCTUnwrap(b.space.tabs.last?.id)
        b.reorder(last, before:first)
        XCTAssertEqual(b.space.tabs.first?.id, last)
        let web = b.ensure(first).web
        XCTAssertFalse(web.configuration.websiteDataStore.isPersistent)
        b.update(first) { $0.url = "https://example.invalid/selected" }
        let suite = UserDefaults(suiteName:"dev.orva.orbit.qa."+UUID().uuidString)!
        func render(_ width:Int) {
            suite.set(width, forKey:"sidebarWidth")
            let host = NSHostingView(rootView: BrowserView(b:b).defaultAppStorage(suite))
            host.frame = NSRect(x:0,y:0,width:900,height:640)
            host.layoutSubtreeIfNeeded()
            XCTAssertTrue(web.isDescendant(of:host))
        }
        render(204)
        render(340)
        b.run("new")
        let second = b.tab.id
        b.toggleSplit(first)
        b.swap()
        for layout in Layout.allCases {
            b.space.layout = layout
            b.space.right.toggle()
            b.space.horizontal.toggle()
            b.restore()
            render(238)
            XCTAssertTrue(b.current?.web === web)
        }
        b.toggleSplit()
        b.close(second)
        b.trim(pressure:true)
        XCTAssertTrue(b.current?.web === web)
        XCTAssertEqual(b.pages.count, 1)
    }

    @MainActor
    func testCommandRoutingWithOverlays() throws {
        _ = NSApplication.shared
        let hub = try Hub()
        let b = Browser(hub:hub,session:hub.state.windows[0])
        defer { b.shutdown() }
        let app = OrbitApp()
        let window = NSWindow(contentRect:.zero, styleMask:.borderless, backing:.buffered, defer:true)
        app.hosts[window] = b
        let first = b.tab.id
        app.performCommand("new")
        app.performCommand("palette")
        XCTAssertTrue(b.palette)
        app.performCommand("close")
        XCTAssertFalse(b.palette)
        XCTAssertEqual(b.space.tabs.count, 2)
        app.performCommand("palette")
        app.performCommand("address")
        XCTAssertFalse(b.palette)
        XCTAssertEqual(b.addressFocus, 1)
        app.performCommand("close")
        XCTAssertEqual(b.tab.id, first)
        hub.stores[b.profile.id] = .nonPersistent()
        b.preview = Page(b:b,id:UUID(),preview:true)
        app.performCommand("close")
        XCTAssertNil(b.preview)
        XCTAssertEqual(b.tab.id, first)
        b.space.layout = .focus
        app.performCommand("address")
        XCTAssertTrue(b.palette)
    }

    // MARK: - Favicon Cache, Extensions, Performance & Chrome Geometry Tests

    @MainActor
    func testFaviconCacheNormalizationPersistenceAndRejection() throws {
        XCTAssertEqual(OrbitFaviconCache.normalizedHost(from: "https://www.YouTube.com/watch?v=1"), "youtube.com")
        XCTAssertEqual(OrbitFaviconCache.normalizedHost(from: "https://twitch.tv/live"), "twitch.tv")
        XCTAssertEqual(OrbitFaviconCache.normalizedHost(from: "http://localhost:3000/app"), "localhost")
        XCTAssertNil(OrbitFaviconCache.normalizedHost(from: "javascript:alert(1)"))
        XCTAssertNil(OrbitFaviconCache.normalizedHost(from: "file:///etc/passwd"))
        XCTAssertNil(OrbitFaviconCache.normalizedHost(from: "https://bad..host.com"))

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("OrbitFavTest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }

        let cache = OrbitFaviconCache(cacheDirectory: dir)
        XCTAssertNil(cache.cachedIcon(for: "https://example.com"))

        // Reject invalid/corrupt image bytes
        XCTAssertNil(cache.store(data: Data("not-an-image".utf8), forHost: "example.com"))

        // Create a real 32x32 PNG and verify memory + disk cache round-trip
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 32, pixelsHigh: 32,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        let png = try XCTUnwrap(rep.representation(using: .png, properties: [:]))
        let stored = cache.store(data: png, forHost: "example.com", saveToDisk: true)
        XCTAssertNotNil(stored)
        XCTAssertNotNil(cache.cachedIcon(for: "https://www.example.com/some/page"))

        // Wait briefly for async disk write, then reload from a brand new cache instance
        let exp = expectation(description: "disk-favicon-written")
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.2) { exp.fulfill() }
        wait(for: [exp], timeout: 2)

        let cache2 = OrbitFaviconCache(cacheDirectory: dir)
        XCTAssertNotNil(cache2.cachedIcon(for: "https://example.com"), "Favicon must persist on disk across app restarts")
    }

    func testExtensionURLPatternMatcher() {
        XCTAssertTrue(OrbitExtensionMatcher.matches(pattern: "<all_urls>", url: "https://google.com/search?q=orbit"))
        XCTAssertTrue(OrbitExtensionMatcher.matches(pattern: "*://*/*", url: "http://example.org/test"))
        XCTAssertFalse(OrbitExtensionMatcher.matches(pattern: "<all_urls>", url: "file:///etc/passwd"))
        XCTAssertTrue(OrbitExtensionMatcher.matches(pattern: "https://*.youtube.com/*", url: "https://www.youtube.com/watch?v=123"))
        XCTAssertFalse(OrbitExtensionMatcher.matches(pattern: "https://*.youtube.com/*", url: "https://vimeo.com/123"))
        XCTAssertTrue(OrbitExtensionMatcher.matches(pattern: "https://github.com/*", url: "https://github.com/apple/swift"))
        XCTAssertFalse(OrbitExtensionMatcher.matches(pattern: "https://*/*", url: "http://insecure.example.com/"))
    }

    @MainActor
    func testExtensionManagerBuiltInsWebExtensionAndUserScriptLifecycle() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("OrbitExtTest-\(UUID().uuidString)")
        let srcDir = FileManager.default.temporaryDirectory.appendingPathComponent("OrbitExtSrc-\(UUID().uuidString)")
        defer {
            try? FileManager.default.removeItem(at: dir)
            try? FileManager.default.removeItem(at: srcDir)
        }
        try FileManager.default.createDirectory(at: srcDir, withIntermediateDirectories: true)

        let mgr = OrbitExtensionManager(directory: dir)
        XCTAssertGreaterThanOrEqual(mgr.items.count, 4, "Built-in extensions should load automatically")
        XCTAssertGreaterThanOrEqual(mgr.compiledUserScripts().count, 2)

        // Toggle built-in Dark Mode on & persist across manager reload
        mgr.setEnabled("orbit.darkmode", true)
        XCTAssertTrue(mgr.items.first(where: { $0.id == "orbit.darkmode" })?.enabled == true)

        // Install an unpacked Manifest V3 WebExtension folder
        let extFolder = srcDir.appendingPathComponent("demo-ext")
        try FileManager.default.createDirectory(at: extFolder, withIntermediateDirectories: true)
        let manifest = """
        {
          "manifest_version": 3,
          "name": "Demo Highlighter",
          "version": "2.1",
          "description": "Highlights headlines",
          "content_scripts": [
            {
              "matches": ["https://*.example.com/*"],
              "css": ["style.css"],
              "js": ["content.js"],
              "run_at": "document_end"
            }
          ]
        }
        """
        try manifest.write(to: extFolder.appendingPathComponent("manifest.json"), atomically: true, encoding: .utf8)
        try "h1 { color: red; }".write(to: extFolder.appendingPathComponent("style.css"), atomically: true, encoding: .utf8)
        try "window.__demoExtLoaded = true;".write(to: extFolder.appendingPathComponent("content.js"), atomically: true, encoding: .utf8)

        let installedWebExt = try mgr.install(from: extFolder)
        XCTAssertEqual(installedWebExt.name, "Demo Highlighter")
        XCTAssertEqual(installedWebExt.version, "2.1")
        XCTAssertEqual(installedWebExt.kind, .webExtension)

        // Install a .user.js userscript
        let usFile = srcDir.appendingPathComponent("clean.user.js")
        let userScriptText = """
        // ==UserScript==
        // @name        Clean Title
        // @version     1.3
        // @description Simplifies document title
        // @match       https://example.org/*
        // @run-at      document-start
        // ==/UserScript==
        window.__cleanTitle = true;
        """
        try userScriptText.write(to: usFile, atomically: true, encoding: .utf8)
        let installedUS = try mgr.install(from: usFile)
        XCTAssertEqual(installedUS.name, "Clean Title")
        XCTAssertEqual(installedUS.version, "1.3")
        XCTAssertEqual(installedUS.kind, .userScript)

        // Compiled scripts include custom extensions
        let compiled = mgr.compiledUserScripts()
        XCTAssertTrue(compiled.contains(where: { $0.source.contains("__demoExtLoaded") }))
        XCTAssertTrue(compiled.contains(where: { $0.source.contains("__cleanTitle") && $0.injectionTime == .atDocumentStart }))

        // Reload registry from disk to verify persistence
        let mgr2 = OrbitExtensionManager(directory: dir)
        XCTAssertTrue(mgr2.items.contains(where: { $0.name == "Demo Highlighter" }))
        XCTAssertTrue(mgr2.items.contains(where: { $0.name == "Clean Title" }))
        XCTAssertTrue(mgr2.items.first(where: { $0.id == "orbit.darkmode" })?.enabled == true)

        // Remove custom extensions (built-in cannot be removed)
        mgr2.remove("orbit.adshield")
        XCTAssertTrue(mgr2.items.contains(where: { $0.id == "orbit.adshield" }))
        mgr2.remove(installedWebExt.id)
        mgr2.remove(installedUS.id)
        XCTAssertFalse(mgr2.items.contains(where: { $0.id == installedWebExt.id }))
        XCTAssertFalse(mgr2.items.contains(where: { $0.id == installedUS.id }))
    }

    @MainActor
    func testPageUsesSafariUserAgentAndIsolatesProgressFromBrowserStorm() throws {
        let hub = try Hub(privateMode: true)
        let b = Browser(hub: hub, session: hub.state.windows[0])
        defer { b.shutdown() }
        b.profile.blocking = false

        let page = b.ensure(b.tab.id)
        let uaApp = page.web.configuration.applicationNameForUserAgent ?? ""
        XCTAssertTrue(uaApp.contains("Safari/"), "WKWebView must include Safari token so Google Search renders favicons & modern SERP")

        // Verify Page.objectWillChange (estimatedProgress ticks) does NOT cascade into Browser.objectWillChange
        var browserTicks = 0
        let sub = b.objectWillChange.sink { _ in browserTicks += 1 }
        defer { sub.cancel() }
        page.objectWillChange.send()
        page.objectWillChange.send()
        XCTAssertEqual(browserTicks, 0, "estimatedProgress/Page.objectWillChange must not re-render entire Browser chrome")

        // Verify chromeDidChange DOES notify Browser
        page.chromeDidChange.send()
        XCTAssertEqual(browserTicks, 1, "chromeDidChange must update Browser toolbar/sidebar")
    }

    @MainActor
    func testTrafficLightAlignmentMatchesUnifiedCompactToolbarHeight() {
        _ = NSApplication.shared
        let w = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        w.isReleasedWhenClosed = false
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.titlebarSeparatorStyle = .none
        w.toolbar = NSToolbar(identifier: "orbit.test.bar")
        w.toolbarStyle = .unifiedCompact
        w.layoutIfNeeded()

        if let close = w.standardWindowButton(.closeButton) {
            let cf = close.convert(close.bounds, to: nil)
            let trafficCenterFromTop = w.frame.height - cf.midY
            let toolbarCenterFromTop = OrbitKit.titleHeight * 0.5
            XCTAssertLessThanOrEqual(abs(trafficCenterFromTop - toolbarCenterFromTop), 1.5,
                                     "Traffic lights (\(trafficCenterFromTop)pt) must align vertically with toolbar buttons (\(toolbarCenterFromTop)pt)")
        }
        w.close()
    }

    func testOrbitMarkShapeProducesValidNonEmptyGeometry() {
        let shape = OrbitMarkShape()
        let path = shape.path(in: CGRect(x: 0, y: 0, width: 128, height: 128))
        XCTAssertFalse(path.isEmpty)
        XCTAssertGreaterThan(path.boundingRect.width, 60)
        XCTAssertGreaterThan(path.boundingRect.height, 40)
    }

    func testOrbitFilterThirdPartyDomainsAreAllValidAndSafe() {
        XCTAssertGreaterThanOrEqual(OrbitFilter.thirdParty.count, 100)
        for host in OrbitFilter.thirdParty {
            XCTAssertEqual(OrbitFilter.domain(host), host, "Invalid third-party host: \(host)")
        }
        let protectedRoots: Set<String> = ["google.com", "yandex.ru", "youtube.com", "vk.ru", "github.com", "apple.com", "reddit.com", "tiktok.com", "amazon.com"]
        for root in protectedRoots {
            XCTAssertFalse(OrbitFilter.thirdParty.contains(root), "Must never block root portal \(root)")
        }
    }

    func testTrackingParameterStrippingPreservesFunctionalParams() throws {
        let dirty = try XCTUnwrap(URL(string: "https://example.com/article?id=42&utm_source=tg&fbclid=abc123&yclid=999&page=2#sec"))
        let clean = OrbitFilter.stripTrackingParameters(from: dirty)
        XCTAssertEqual(clean.absoluteString, "https://example.com/article?id=42&page=2#sec")

        let onlyTrackers = try XCTUnwrap(URL(string: "https://example.com/post?utm_medium=cpc&gclid=xyz"))
        XCTAssertEqual(OrbitFilter.stripTrackingParameters(from: onlyTrackers).absoluteString, "https://example.com/post")

        let oauth = try XCTUnwrap(URL(string: "https://accounts.google.com/o/oauth2/auth?client_id=1&code=abc&state=xyz"))
        XCTAssertEqual(OrbitFilter.stripTrackingParameters(from: oauth).absoluteString, oauth.absoluteString)
    }

    @MainActor
    func testWebKitCompilesFullAdAndCosmeticRuleLists() throws {
        let profile = Profile(name: "ShieldTest")
        let exp1 = expectation(description: "compile-main-rules")
        let exp2 = expectation(description: "compile-cosmetic-rules")

        var mainList: WKContentRuleList?
        var mainError: String?
        compileRules(profile) { list, err in
            mainList = list
            mainError = err
            exp1.fulfill()
        }

        var cosmeticList: WKContentRuleList?
        compileCosmeticShield(profile) { list in
            cosmeticList = list
            exp2.fulfill()
        }

        wait(for: [exp1, exp2], timeout: 10)
        XCTAssertNil(mainError, "Main ad/tracker WKContentRuleList failed to compile: \(mainError ?? "")")
        XCTAssertNotNil(mainList, "Main ad/tracker WKContentRuleList must compile cleanly")
        XCTAssertNotNil(cosmeticList, "Cosmetic WKContentRuleList must compile cleanly")
    }

    @MainActor
    func testAdShieldExtensionContainsNoSlowSubstringSelectors() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("OrbitPerfExt-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let mgr = OrbitExtensionManager(directory: dir)
        for script in mgr.compiledUserScripts() {
            XCTAssertFalse(script.source.contains("*="), "Substring CSS selectors (*=) hurt Speedometer DOM performance and must not be injected")
            XCTAssertTrue(script.isForMainFrameOnly, "Built-in extension scripts must be main-frame-only to keep iframes fast")
        }
    }
}
