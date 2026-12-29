# Nula Architecture

## Engine Decision
Nula uses native Apple **WebKit (`WKWebView`)** on macOS 15+ (SwiftUI + AppKit, zero third-party packages).
- **Why WebKit:** Minimal disk footprint (`3.6 MB` DMG), low memory and battery usage on Apple Silicon, zero Chromium fork maintenance burden, native macOS security updates delivered with the OS, per-profile `WKWebsiteDataStore(forIdentifier:)`, non-persistent private windows (`WKWebsiteDataStore.nonPersistent()`), compiled C++ DFA content blocking (`WKContentRuleListStore`), `WKDownload` manager, and native Keychain/Autofill support.
- **Honest limitations:** WebKit does not load Chrome Web Store binaries directly (Nula ships built-in toggles plus unpacked WebExtension `manifest.json` / `.user.js` injection and macOS 15.4+ `WKWebExtensionController` support); WebKit shares rendering processes across tabs, so Nula reports live WebView state rather than fabricated per-tab RAM numbers.

## Performance Architecture
- **Isolated Chrome Updates (`Page.swift`):** High-frequency `estimatedProgress` events update a dedicated progress publisher instead of invalidating the full sidebar/window SwiftUI hierarchy.
- **Main-Frame-Only User Scripts:** Built-in observers and extension scripts attach with `forMainFrameOnly: true` to avoid multiplying JS overhead across deeply nested iframes (e.g., Speedometer 3.0).
- **Native C++ DFA Rule Engine (`Filtering.swift`):** 158+ ad, tracker, telemetry, and analytics domains compile into a disjunction-free `WKContentRuleList` in ~12 ms, paired with pre-navigation URL tracking-parameter stripping (`utm_*`, `fbclid`, `gclid`, `yclid`, etc.).
- **Debounced Atomic Persistence (`Storage.swift`):** Session snapshots debounce writes (`1.2s`) into SQLite (`PRAGMA secure_delete=ON; PRAGMA synchronous=FULL; user_version=2`) with a dual-slot backup snapshot for automatic corruption recovery.

## Core Modules (`Sources/Orbit/`)
- **Entry & Window Lifecycle (`Application.swift`, `Menu.swift`):** Manages normal and private `NSWindow` hosts, menu bar shortcuts, appearance (`System`/`Light`/`Dark`), memory-pressure trimming, and clear-on-exit cleanup.
- **State & Persistence (`Models.swift`, `Storage.swift`, `Browser.swift`):** `Archive` → `Profile` → `Session` → `Space` (tabs, pinned favorites, folders, split view, layout). Automatic one-time fallback migration from legacy `Orbit` storage paths.
- **Web Engine (`Page.swift`):** `WKWebView` wrapper with Safari WebKit User-Agent, strict `http`/`https` validation, HTTPS upgrade, popup/dialog/download handling, TLS certificate inspection (`SFCertificatePanel`), per-site zoom, PDF/PNG/WebArchive export, and isolated-world (`WKContentWorld.defaultClient`) script observer.
- **Extensions & Favicons (`OrbitExtensions.swift`, `OrbitFaviconCache.swift`):** Built-in toggles (Ad/Cookie Shield, Video Speed & PiP, Smart Dark Mode, Clean Reader), custom `.user.js` / unpacked WebExtensions, and RAM + disk favicon caching (`~/Library/Caches/dev.orva.nula/Favicons/`).
- **Native UI (`OrbitKit.swift`, `OrbitTheme.swift`, `BrowserView.swift`, `ChromeToolbar.swift`, `ChromeStart.swift`, `Sidebar.swift`, `PaletteView.swift`, `LibraryView.swift`, `LibraryPanels.swift`, `SettingsView.swift`, `Welcome.swift`):** Pixel-aligned `.unifiedCompact` titlebar (`20pt` vertical center), `14pt` AppKit edge hover sensor for zero-reflow auto-hide sidebar, 6 color themes, 4 orbital wallpapers, Command Palette (`⌘K`), Split View (`⌘⇧D`), and full EN/RU localization.
