import SwiftUI
import AppKit
import WebKit

struct BrowserView: View {
    @ObservedObject var b: Browser
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorScheme) private var scheme
    @AppStorage("sidebarWidth") private var width: Double = 228
    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue
    @AppStorage("language") private var language: String = "auto"
    @State private var hoveringResize = false
    @State private var peeking = false
    @GestureState private var drag: CGFloat = 0

    private var theme: OrbitTheme { OrbitTheme.resolve(themeRaw) }

    var body: some View {
        let _ = language
        GeometryReader { proxy in
            let focus = b.space.layout == .focus
            let autoHide = b.space.layout == .compact
            let docked = b.space.layout == .standard
            let sidebarWidth = min(340, max(204, width + drag))
            let dockedSide: CGFloat = docked ? sidebarWidth : 0
            let panelWidth = min(OrbitKit.panel, proxy.size.width * 0.5)
            let floats = proxy.size.width - dockedSide - panelWidth < 394
            let framePad: CGFloat = focus ? 0 : 6
            let canvasRadius: CGFloat = focus ? 0 : 12

            VStack(spacing: 0) {
                ChromeToolbar(b: b, width: proxy.size.width)

                ZStack(alignment: b.space.right ? .trailing : .leading) {
                    HStack(spacing: 0) {
                        if !b.space.right && docked {
                            sidebar(width: sidebarWidth)
                        }

                        ZStack(alignment: .topTrailing) {
                            content
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(OrbitKit.canvas)
                                .clipShape(RoundedRectangle(cornerRadius: canvasRadius, style: .continuous))
                                .overlay {
                                    if !focus {
                                        RoundedRectangle(cornerRadius: canvasRadius, style: .continuous)
                                            .strokeBorder(canvasStroke, lineWidth: 0.75)
                                            .allowsHitTesting(false)
                                    }
                                }
                                .shadow(
                                    color: focus ? .clear : Color.black.opacity(scheme == .dark ? 0.34 : 0.08),
                                    radius: focus ? 0 : 10,
                                    y: focus ? 0 : 2
                                )

                            if b.findVisible {
                                ChromeFind(b: b)
                                    .padding(.top, 12)
                                    .padding(.trailing, 14)
                                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                            }
                        }
                        .padding(.leading, (!b.space.right && docked) ? 0 : framePad)
                        .padding(.trailing, ((b.space.right && docked) || (b.panel != nil && !floats)) ? 2 : framePad)
                        .padding(.bottom, framePad)
                        .padding(.top, 0)

                        if b.space.right && docked {
                            sidebar(width: sidebarWidth)
                        }

                        if b.panel != nil && !floats {
                            panel
                                .frame(width: panelWidth)
                                .padding(.trailing, framePad)
                                .padding(.leading, 4)
                                .padding(.bottom, framePad)
                                .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                        }
                    }

                    // Floating hover sidebar when hidden (auto-hide mode): slides cleanly over page with 0 WKWebView reflow
                    if autoHide && peeking {
                        ChromeSidebar(b: b, floating: true)
                            .frame(width: sidebarWidth)
                            .background {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(.regularMaterial)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(theme.chromeWash(scheme: scheme, isPrivate: b.isPrivate))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(
                                                Color.white.opacity(scheme == .dark ? 0.16 : 0.88),
                                                lineWidth: 0.8
                                            )
                                    )
                                    .shadow(
                                        color: Color.black.opacity(scheme == .dark ? 0.44 : 0.18),
                                        radius: 24,
                                        x: b.space.right ? -6 : 6,
                                        y: 6
                                    )
                                    .allowsHitTesting(false)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .padding(.leading, b.space.right ? 0 : 8)
                            .padding(.trailing, b.space.right ? 8 : 0)
                            .padding(.top, 2)
                            .padding(.bottom, 8)
                            .transition(
                                reduceMotion
                                    ? .opacity
                                    : .move(edge: b.space.right ? .trailing : .leading).combined(with: .opacity)
                            )
                            .zIndex(8)
                    }
                }
                .overlay(alignment: .trailing) {
                    if b.panel != nil && floats {
                        panel
                            .frame(width: panelWidth)
                            .padding(.trailing, framePad + 2)
                            .padding(.bottom, framePad + 2)
                            .transition(reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity))
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .background { windowBackdrop }
            .background {
                // AppKit mouse-edge tracker works reliably even over WKWebView and respects open context menus
                SidebarEdgeHoverSensor(
                    enabled: autoHide && !b.palette && b.preview == nil,
                    rightEdge: b.space.right,
                    triggerWidth: 14,
                    panelWidth: sidebarWidth + 16,
                    topInset: OrbitKit.titleHeight,
                    isOpen: $peeking
                )
            }
            .overlay {
                if let page = b.preview {
                    ChromePreview(b: b, page: page)
                        .transition(.opacity)
                }
            }
            .overlay {
                if b.palette {
                    PaletteView(b: b)
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .bottom) {
                if let notice = b.notice {
                    HStack(spacing: 10) {
                        Text(notice)
                            .font(.system(size: 13, weight: .medium))
                            .textSelection(.enabled)
                            .lineLimit(3)
                        OrbitButton("xmark", tr("Dismiss", "Закрыть"), size: 22) { b.notice = nil }
                    }
                    .padding(.leading, 16)
                    .padding(.trailing, 8)
                    .padding(.vertical, 8)
                    .orbitGlass(in: Capsule(), elevated: true, panel: true)
                    .padding(.bottom, 22)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .task(id: notice) {
                        try? await Task.sleep(for: .seconds(5))
                        if !Task.isCancelled && b.notice == notice { b.notice = nil }
                    }
                }
            }
            .tint(theme.accent)
            // Animate ONLY floating overlays, never WKWebView frame resize (zero DOM reflow jank!)
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.88), value: peeking)
            .animation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 1.0), value: b.panel)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: b.findVisible)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: b.notice)
            .onChange(of: b.space.layout) {
                if b.space.layout != .compact { peeking = false }
            }
            .onChange(of: b.palette) {
                if b.palette { peeking = false }
            }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private var windowBackdrop: some View {
        ZStack {
            if opaque {
                OrbitKit.canvas
            } else {
                VisualEffectBackdrop(material: .underWindowBackground, blendingMode: .behindWindow)
            }
            theme.chromeWash(scheme: scheme, isPrivate: b.isPrivate)
        }
        .allowsHitTesting(false)
    }

    private var canvasStroke: LinearGradient {
        LinearGradient(
            colors: scheme == .dark
                ? [Color.white.opacity(0.14), Color.white.opacity(0.05)]
                : [Color.white.opacity(0.95), Color.black.opacity(0.07)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    func sidebar(width side: CGFloat) -> some View {
        ChromeSidebar(b: b, floating: false)
            .frame(width: side)
            .overlay(alignment: b.space.right ? .leading : .trailing) {
                Color.clear
                    .frame(width: 6)
                    .contentShape(Rectangle())
                    .onHover { inside in
                        if inside && !hoveringResize {
                            hoveringResize = true
                            NSCursor.resizeLeftRight.push()
                        } else if !inside && hoveringResize {
                            hoveringResize = false
                            NSCursor.pop()
                        }
                    }
                    .onDisappear {
                        if hoveringResize {
                            hoveringResize = false
                            NSCursor.pop()
                        }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .updating($drag) { value, state, _ in
                                state = value.translation.width * (b.space.right ? -1 : 1)
                            }
                            .onEnded { value in
                                width = min(340, max(204, width + value.translation.width * (b.space.right ? -1 : 1)))
                            }
                    )
            }
    }

    var panel: some View {
        Group {
            if b.panel == .integrations { IntegrationView(b: b) }
            else { LibraryView(b: b) }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .orbitGlass(in: RoundedRectangle(cornerRadius: 12, style: .continuous), elevated: true, panel: true)
    }

    @ViewBuilder var content: some View {
        if let id = b.space.split, let secondary = b.space.tabs.first(where: { $0.id == id && id != b.tab.id }) {
            if b.space.horizontal {
                VSplitView {
                    pane(b.tab, split: true).frame(minHeight: 128)
                    pane(secondary, split: true).frame(minHeight: 128)
                }
            } else {
                HSplitView {
                    pane(b.tab, split: true).frame(minWidth: 130)
                    pane(secondary, split: true).frame(minWidth: 130)
                }
            }
        } else {
            pane(b.tab, split: false)
        }
    }

    func pane(_ tab: Tab, split: Bool) -> some View {
        VStack(spacing: 0) {
            if split {
                HStack(spacing: 6) {
                    SiteGlyph(icon: b.page(tab.id)?.icon, url: tab.url, size: 14, title: tab.name, allowNetwork: !b.isPrivate)
                    Text(OrbitKit.cleanHost(tab.url).isEmpty ? tab.name : OrbitKit.cleanHost(tab.url))
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(tab.url)
                    Spacer(minLength: 0)
                    if tab.id != b.tab.id {
                        OrbitButton("arrow.left.arrow.right", tr("Swap sides", "Поменять местами"), size: 24) { b.swap() }
                    } else {
                        OrbitButton(b.space.horizontal ? "rectangle.split.2x1" : "rectangle.split.1x2", tr("Rotate split", "Повернуть разделение"), size: 24) { b.space.horizontal.toggle() }
                    }
                    OrbitButton("xmark", tr("Close split pane", "Закрыть часть"), size: 24) {
                        if tab.id == b.tab.id { b.swap() }
                        b.toggleSplit()
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(.ultraThinMaterial)
                Divider().opacity(0.35)
            }
            if let page = b.page(tab.id), !tab.url.isEmpty || page.loading || page.error != nil || page.web.url != nil {
                ChromeDocument(page: page, accent: theme.accent)
            } else if tab.url.isEmpty {
                ChromeStart(b: b, id: tab.id)
            } else {
                ProgressView()
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .task { _ = b.ensure(tab.id) }
            }
        }
        .id(tab.id)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Click-transparent AppKit mouse sensor for reliable edge-triggered auto-hide sidebar over WKWebView.
private struct SidebarEdgeHoverSensor: NSViewRepresentable {
    var enabled: Bool
    var rightEdge: Bool
    var triggerWidth: CGFloat
    var panelWidth: CGFloat
    var topInset: CGFloat
    @Binding var isOpen: Bool

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeNSView(context: Context) -> SensorView {
        let view = SensorView()
        view.coordinator = context.coordinator
        context.coordinator.view = view
        context.coordinator.update(parent: self)
        return view
    }

    func updateNSView(_ nsView: SensorView, context: Context) {
        context.coordinator.view = nsView
        context.coordinator.update(parent: self)
    }

    static func dismantleNSView(_ nsView: SensorView, coordinator: Coordinator) {
        coordinator.teardown()
    }

    final class SensorView: NSView {
        weak var coordinator: Coordinator?
        private var tracking: NSTrackingArea?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let tracking { removeTrackingArea(tracking) }
            let area = NSTrackingArea(
                rect: bounds,
                options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                owner: self,
                userInfo: nil
            )
            addTrackingArea(area)
            tracking = area
        }

        override func mouseExited(with event: NSEvent) {
            coordinator?.handleWindowExit()
        }
    }

    @MainActor
    final class Coordinator {
        var parent: SidebarEdgeHoverSensor
        weak var view: SensorView?
        private var moveMonitor: Any?
        private var menuTracking = false
        private var tokens = [NSObjectProtocol]()

        init(parent: SidebarEdgeHoverSensor) {
            self.parent = parent
            let nc = NotificationCenter.default
            tokens.append(nc.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.menuTracking = true }
            })
            tokens.append(nc.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.menuTracking = false
                    self?.reevaluateCurrentPointer()
                }
            })
            tokens.append(nc.addObserver(forName: NSWindow.didResignKeyNotification, object: nil, queue: .main) { [weak self] note in
                Task { @MainActor in
                    guard let self, let w = self.view?.window, note.object as? NSWindow === w else { return }
                    if self.parent.isOpen { self.parent.isOpen = false }
                }
            })
        }

        func update(parent: SidebarEdgeHoverSensor) {
            self.parent = parent
            if parent.enabled {
                installMonitorIfNeeded()
            } else {
                removeMonitor()
                if parent.isOpen {
                    DispatchQueue.main.async { self.parent.isOpen = false }
                }
            }
        }

        private func installMonitorIfNeeded() {
            guard moveMonitor == nil else { return }
            moveMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] event in
                self?.handlePointer(event: event)
                return event
            }
        }

        private func removeMonitor() {
            if let moveMonitor {
                NSEvent.removeMonitor(moveMonitor)
                self.moveMonitor = nil
            }
        }

        func handleWindowExit() {
            guard parent.enabled, !menuTracking, parent.isOpen else { return }
            parent.isOpen = false
        }

        private func reevaluateCurrentPointer() {
            guard parent.enabled, !menuTracking, let window = view?.window, window.isKeyWindow else { return }
            let screenPt = NSEvent.mouseLocation
            let winPt = window.convertPoint(fromScreen: screenPt)
            evaluate(point: winPt, in: window)
        }

        private func handlePointer(event: NSEvent) {
            guard parent.enabled, !menuTracking, let window = view?.window,
                  event.window === window, window.isKeyWindow, window.attachedSheet == nil else { return }
            evaluate(point: event.locationInWindow, in: window)
        }

        private func evaluate(point p: NSPoint, in window: NSWindow) {
            let bounds = window.contentLayoutRect.isEmpty ? NSRect(origin: .zero, size: window.frame.size) : window.contentView?.bounds ?? NSRect(origin: .zero, size: window.frame.size)
            let w = bounds.width
            let h = bounds.height
            guard w > 0, h > 0 else { return }

            let insideWindow = p.x >= 0 && p.x <= w && p.y >= 0 && p.y <= h
            let belowToolbar = p.y <= (h - parent.topInset)

            if !parent.isOpen {
                guard insideWindow && belowToolbar else { return }
                let inSafeZone = parent.rightEdge
                    ? (p.x >= w - parent.triggerWidth)
                    : (p.x <= parent.triggerWidth)
                if inSafeZone {
                    parent.isOpen = true
                }
            } else {
                if !insideWindow {
                    parent.isOpen = false
                    return
                }
                let insidePanel = parent.rightEdge
                    ? (p.x >= w - parent.panelWidth && p.y <= h - parent.topInset + 10)
                    : (p.x <= parent.panelWidth && p.y <= h - parent.topInset + 10)
                if !insidePanel {
                    parent.isOpen = false
                }
            }
        }

        func teardown() {
            removeMonitor()
            let nc = NotificationCenter.default
            for t in tokens { nc.removeObserver(t) }
            tokens.removeAll()
        }
    }
}

private struct ChromeDocument: View {
    @ObservedObject var page: Page
    var accent: Color

    var body: some View {
        ZStack(alignment: .top) {
            WebSurface(web: page.web)
                .id(ObjectIdentifier(page.web))
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if let failure = page.error {
                ZStack {
                    Color.clear.contentShape(Rectangle())
                    OrbitWallpaperCanvas(scene: .clean, theme: .graphite)
                    VStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Color.primary.opacity(0.06))
                                .frame(width: 52, height: 52)
                            Image(systemName: "wifi.exclamationmark")
                                .font(.system(size: 22, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                        Text(tr("Page unavailable", "Страница недоступна"))
                            .font(.system(size: 17, weight: .semibold))
                        Text(failure)
                            .font(.system(size: 13))
                            .multilineTextAlignment(.center)
                            .textSelection(.enabled)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: 340)
                        Button(tr("Try Again", "Обновить")) { page.action("reload") }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.large)
                            .padding(.top, 4)
                    }
                    .padding(28)
                    .orbitGlass(in: RoundedRectangle(cornerRadius: 18, style: .continuous), elevated: true, panel: true)
                    .padding(24)
                }
            }

            if page.loading {
                GeometryReader { geo in
                    Capsule()
                        .fill(LinearGradient(colors: [accent.opacity(0.75), accent], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * min(1, max(0.05, page.progress)), height: 2.5)
                        .shadow(color: accent.opacity(0.45), radius: 4, y: 1)
                }
                .frame(height: 3)
                .allowsHitTesting(false)
            }
        }
    }
}

private struct WebSurface: NSViewRepresentable {
    let web: WKWebView
    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        web.removeFromSuperview()
        web.translatesAutoresizingMaskIntoConstraints = true
        web.autoresizingMask = [.width, .height]
        web.frame = container.bounds
        container.addSubview(web)
        return container
    }
    func updateNSView(_ nsView: NSView, context: Context) {
        if web.superview !== nsView {
            web.removeFromSuperview()
            web.frame = nsView.bounds
            nsView.addSubview(web)
        } else if web.frame != nsView.bounds {
            web.frame = nsView.bounds
        }
    }
}

private struct ChromePreview: View {
    @ObservedObject var b: Browser
    @ObservedObject var page: Page
    @AppStorage("orbitTheme") private var themeRaw: String = OrbitTheme.mint.rawValue
    private var theme: OrbitTheme { OrbitTheme.resolve(themeRaw) }

    func dismiss() { b.preview = nil }

    var body: some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .onTapGesture { dismiss() }
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    SiteGlyph(icon: page.icon, url: page.web.url?.absoluteString ?? "", size: 16, allowNetwork: !b.isPrivate)
                    Text(OrbitKit.cleanHost(page.web.url?.absoluteString ?? ""))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button(tr("Open in Tab", "Открыть во вкладке")) {
                        if let url = page.web.url.flatMap({ safeURL($0.absoluteString) }) {
                            dismiss()
                            b.newTab(url.absoluteString)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(page.web.url == nil)
                    OrbitButton("xmark", tr("Close preview", "Закрыть просмотр"), size: 26) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(.ultraThinMaterial)

                Divider().opacity(0.35)
                ChromeDocument(page: page, accent: theme.accent)
            }
            .background(OrbitKit.canvas)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8).allowsHitTesting(false))
            .shadow(color: .black.opacity(0.26), radius: 28, y: 12)
            .padding(.horizontal, 52)
            .padding(.vertical, 36)
        }
    }
}

private struct ChromeFind: View {
    @ObservedObject var b: Browser
    @State private var query = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            TextField(tr("Find on page", "Найти на странице"), text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($focused)
                .frame(width: 190)
                .onSubmit { b.current?.find(query, backwards: NSEvent.modifierFlags.contains(.shift)) }
                .onExitCommand { b.findVisible = false }
                .onAppear {
                    DispatchQueue.main.async { focused = true }
                }
            Divider().frame(height: 16).opacity(0.35)
            OrbitButton("chevron.up", tr("Previous match", "Предыдущее"), size: 24) { b.current?.find(query, backwards: true) }
            OrbitButton("chevron.down", tr("Next match", "Следующее"), size: 24) { b.current?.find(query) }
            OrbitButton("xmark", tr("Close", "Закрыть"), size: 24) { b.findVisible = false }
                .keyboardShortcut(.cancelAction)
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .frame(height: 36)
        .orbitGlass(in: Capsule(), elevated: true, panel: true)
    }
}
