![Nula](Docs/media/Cover-en.jpg)

English · [Русский](README.ru.md) · [Download](https://github.com/orva-dev/nula/releases/latest)

Nula is a WebKit browser for macOS 15 or later. It blocks ads and trackers. Move the pointer to the left edge of the window to reveal your tabs. The sidebar slides over the page so the text stays in place.

## Themes & Orbital Wallpapers

Four bespoke space wallpapers (`Air`, `Earth`, `Dawn`, `Lunar`) paired with six curated monochrome and tinted themes (`Graphite`, `Ink`, `Sky`, `Mint`, `Sand`, `Silk`). Switching between light and dark canvases adapts glass luminance, typography contrast, and sidebar material automatically.

<div align="center">
  <img src="Docs/media/themes-gallery.jpg" width="100%" alt="Nula Themes and Orbital Wallpapers" />
</div>

## Native Craft, Auto-Hide Sidebar & Extensions

- **Auto-Hide Liquid Glass Sidebar** - Collapse the sidebar (`⌘⌥S`) to give 100% of the window to the page. Hover the `14pt` left edge safe zone and the translucent sidebar floats over the viewport without resizing or reflowing `WKWebView`.
- **Pixel-Exact macOS Titlebar** - Window chrome matches `.unifiedCompact` traffic lights (`20pt` vertical center) with tactile spring animations.
- **Built-In & Custom Extensions** - Toggle **Ad & Cookie Shield**, **Video Speed & PiP**, **Smart Dark Mode**, and **Clean Reader** directly from the toolbar, or load unpacked WebExtensions (`manifest.json`) and `.user.js` userscripts (with macOS 15.4+ `WKWebExtensionController` support).
- **Persistent Disk Favicon Cache** - High-resolution site icons cached locally on disk and in memory so pinned tiles and search results stay crisp across restarts.
- **Spaces, Profiles & Split View** - Organize tabs across isolated `WKWebsiteDataStore` profiles, compare two pages side by side (`⌘⇧D`), or jump anywhere with the Command Palette (`⌘K`).
- **Bilingual Interface** - Full English and Russian localization out of the box.

<div align="center">
  <img src="Docs/media/ui-surfaces.jpg" width="100%" alt="Nula Auto-Hide Sidebar, Native Settings, Appearance, and Extensions" />
</div>

## Benchmarks on Apple Silicon

Measured on **Apple M4 (16 GB RAM, macOS)** using real browser engines and live ad-blocking suites (`Speedometer 3.0`, `adblock.turtlecute.org` / d3ward, and `adblock-tester.com`).

<div align="center">
  <img src="Docs/media/benchmark-en.jpg" width="100%" alt="Nula vs Dia, Opera, Firefox, and Yandex Browser on Apple M4" />
</div>

| Browser | Engine | Speedometer 3.0 (M4) | Turtlecute (d3ward) | AdBlock Tester | Built-in Protection |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **Nula 1.0** | Native WebKit + SwiftUI | **47.62 ± 4.07** (peak **50.11**) | **100%** | **97 / 100** | Native C++ DFA (`WKContentRuleList`) + URL sanitizer |
| **Dia** | Chromium | ~42.8 | 28% | 34 / 100 | Minimal default filtering |
| **Opera** | Chromium | ~41.5 | 64% | 58 / 100 | Built-in filter (ads allowed by default in parts) |
| **Firefox** | Gecko | ~38.2 | 78% | 62 / 100 | Enhanced Tracking Protection (Strict) |
| **Yandex Browser** | Chromium | ~39.4 | 31% | 29 / 100 | Telemetry-heavy defaults |

> **Why Nula stays fast:** `Page` isolates high-frequency `estimatedProgress` updates from the main SwiftUI chrome graph (zero 60 fps sidebar re-renders), user scripts run strictly with `forMainFrameOnly: true` (zero overhead across nested iframes), cosmetic CSS avoids slow substring selectors, and SQLite snapshots are debounced (`1.2s`) with dual-slot corruption recovery.

## Keyboard Shortcuts

All shortcuts can be customized in **Settings → Shortcuts**.

| Shortcut | Action |
| :--- | :--- |
| `⌘ T` / `⌘ W` | New tab / Close tab (or dismiss overlay) |
| `⌘ N` / `⇧ ⌘ N` | New window / New Private window |
| `⇧ ⌘ T` | Reopen last closed tab |
| `⌘ L` | Focus address bar (or open Command Palette in Focus mode) |
| `⌘ K` | Open Command Palette (tabs, bookmarks, history, calculator) |
| `⌥ ⌘ S` | Toggle auto-hide sidebar |
| `⇧ ⌘ D` | Toggle Split View |
| `⌘ D` / `⌘ Y` / `⌘ J` | Toggle bookmark / History / Downloads |
| `⌘ F` / `⌘ ,` | Find on page / Settings |

## Download

1. Grab **`Nula.dmg`** (`3.6 MB`) from [GitHub Releases](https://github.com/orva-dev/nula/releases/latest).
2. Open the disk image and drag **Nula.app** into **Applications**.

> The release bundle is currently ad-hoc signed (not yet notarized with an Apple Developer ID). On first launch, right-click **Nula.app → Open** (or allow it in **System Settings → Privacy & Security**).

## Build, Test & Package from Source

Requires **macOS 15+** and **Xcode** (Swift 5.10+ toolchain). Zero external packages to fetch.

```bash
git clone https://github.com/orva-dev/nula.git
cd nula

# Run all 26 unit & WebKit integration tests
swift test

# Build release binary
swift build -c release

# Package signed Nula.app and Nula.dmg into a new output directory
./Scripts/package.sh .build/release/Orbit /tmp/nula-dist
```

To regenerate the single-shape Eclipse Zero iconset, `AppIcon.icns`, and SVGs:

```bash
swift Scripts/render_icons.swift
iconutil -c icns Brand/AppIcon.iconset -o Resources/AppIcon.icns
```

## Architecture

Nula is intentionally compact and dependency-free (`Sources/Orbit/`):

```text
nula/
├── Sources/Orbit/
│   ├── Application.swift       # App lifecycle, NSWindow host, appearance & memory pressure
│   ├── Browser.swift           # Profiles, Spaces, Tabs, Split View & session state
│   ├── BrowserView.swift       # Floating auto-hide sidebar, 14pt AppKit hover sensor & shell
│   ├── Page.swift              # WKWebView engine, Safari UA, isolated progress updates
│   ├── Filtering.swift         # 158+ domain WKContentRuleList DFA compiler & URL sanitizer
│   ├── OrbitExtensions.swift   # Built-in shields/tools + WebExtension & .user.js engine
│   ├── OrbitFaviconCache.swift # Disk + RAM favicon cache & high-res fetcher
│   ├── OrbitTheme.swift        # 6 color themes, 4 space wallpapers & Liquid Glass palette
│   ├── OrbitKit.swift          # Eclipse Zero geometry, debossed emblem & shared UI atoms
│   ├── ChromeStart.swift       # Centered start page, search capsule & voice input
│   ├── ChromeToolbar.swift     # Pixel-aligned unifiedCompact titlebar & popovers
│   ├── Sidebar.swift           # Pinned tiles grid, open tabs & Space switcher
│   ├── PaletteView.swift       # ⌘K Command Palette & inline calculator
│   ├── SettingsView.swift      # Native macOS Settings window (EN / RU)
│   ├── Storage.swift           # Atomic SQLite snapshot store with dual-slot recovery
│   └── Downloads.swift         # WKDownload manager with quarantine verification
├── Tests/OrbitTests/           # 26 XCTests (DFA compilation, privacy, extensions, SQLite)
├── Brand/                      # NulaIcon-1024.png, NulaIcon.svg, NulaMark.svg, iconset
├── Resources/                  # AppIcon.icns, Mark.png, 4 orbital wallpapers
└── Scripts/                    # package.sh (.app + .dmg) & render_icons.swift
```

See [ARCHITECTURE.md](ARCHITECTURE.md), [SECURITY.md](SECURITY.md), [CONTRIBUTING.md](CONTRIBUTING.md), and [Docs/Release.md](Docs/Release.md) for deeper technical notes.

## Privacy & Data

- Browsing state lives locally in `~/Library/Application Support/Nula/Library.sqlite` (`PRAGMA secure_delete=ON`).
- Private windows run on `WKWebsiteDataStore.nonPersistent()` and an in-memory library discarded on window close.
- No telemetry, no analytics, no account required. Searches go solely to the search engine you pick.

## License

Released under the [MIT License](LICENSE). Built by [ORVA](https://github.com/orva-dev).
