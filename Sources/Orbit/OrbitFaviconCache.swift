import AppKit
import Foundation
import SwiftUI

/// Fast memory + disk favicon cache with zero-cookie ephemeral background fetching.
/// Keeps pinned favorites, unloaded tabs, bookmarks, and split headers crisp at 0ms on launch.
@MainActor
final class OrbitFaviconCache: ObservableObject {
    static let shared = OrbitFaviconCache()

    @Published private(set) var revision: Int = 0

    private let memory = NSCache<NSString, NSImage>()
    private let cacheDir: URL
    private let session: URLSession
    private var inFlight = Set<String>()
    private var failedAt = [String: Date]()
    private var pendingNotify: DispatchWorkItem?

    init(cacheDirectory: URL? = nil) {
        if let cacheDirectory {
            self.cacheDir = cacheDirectory
        } else {
            let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            let nulaDir = base.appending(path: "dev.orva.nula/Favicons", directoryHint: .isDirectory)
            let legacyDir = base.appending(path: "dev.orva.orbit/Favicons", directoryHint: .isDirectory)
            if !FileManager.default.fileExists(atPath: nulaDir.path),
               FileManager.default.fileExists(atPath: legacyDir.path) {
                try? FileManager.default.createDirectory(at: nulaDir.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? FileManager.default.copyItem(at: legacyDir, to: nulaDir)
            }
            self.cacheDir = nulaDir
        }
        try? FileManager.default.createDirectory(at: self.cacheDir, withIntermediateDirectories: true)
        memory.countLimit = 400

        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 6
        cfg.timeoutIntervalForResource = 8
        cfg.httpShouldSetCookies = false
        cfg.httpCookieAcceptPolicy = .never
        cfg.urlCache = nil
        cfg.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.4 Safari/605.1.15"
        ]
        self.session = URLSession(configuration: cfg)
    }

    static func normalizedHost(from urlString: String) -> String? {
        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              var host = url.host?.lowercased(),
              !host.isEmpty else { return nil }
        if host.hasPrefix("www.") && host.count > 4 {
            host = String(host.dropFirst(4))
        }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789.-")
        guard host.unicodeScalars.allSatisfy({ allowed.contains($0) }),
              !host.contains(".."), !host.hasPrefix("."), !host.hasSuffix(".") else { return nil }
        return host
    }

    private func fileURL(forHost host: String) -> URL {
        cacheDir.appending(path: "\(host).png")
    }

    /// Synchronous memory + disk lookup (never triggers network).
    func cachedIcon(for urlString: String) -> NSImage? {
        guard let host = Self.normalizedHost(from: urlString) else { return nil }
        return cachedIcon(forHost: host)
    }

    func cachedIcon(forHost host: String) -> NSImage? {
        let key = host as NSString
        if let hit = memory.object(forKey: key) { return hit }
        let file = fileURL(forHost: host)
        guard FileManager.default.fileExists(atPath: file.path),
              let data = try? Data(contentsOf: file),
              let image = NSImage(data: data),
              image.size.width >= 8, image.size.height >= 8 else { return nil }
        memory.setObject(image, forKey: key)
        return image
    }

    /// Returns cached icon immediately or starts a single deduplicated background fetch when allowed.
    func icon(for urlString: String, allowNetwork: Bool = true) -> NSImage? {
        guard let host = Self.normalizedHost(from: urlString) else { return nil }
        if let hit = cachedIcon(forHost: host) { return hit }
        if allowNetwork {
            prefetch(host: host)
        }
        return nil
    }

    func store(_ image: NSImage, forHost host: String, saveToDisk: Bool = true) {
        guard image.size.width >= 8, image.size.height >= 8 else { return }
        let normalized = Self.normalizeIcon(image) ?? image
        memory.setObject(normalized, forKey: host as NSString)
        failedAt.removeValue(forKey: host)
        if saveToDisk {
            let dest = fileURL(forHost: host)
            if let png = Self.pngData(from: normalized) {
                DispatchQueue.global(qos: .utility).async {
                    try? png.write(to: dest, options: .atomic)
                }
            }
        }
        bumpRevision()
    }

    func store(data: Data, forHost host: String, saveToDisk: Bool = true) -> NSImage? {
        guard !data.isEmpty, data.count <= 524_288,
              let image = NSImage(data: data),
              image.size.width >= 8, image.size.height >= 8 else { return nil }
        store(image, forHost: host, saveToDisk: saveToDisk)
        return cachedIcon(forHost: host) ?? image
    }

    /// Fetches a specific declared `<link rel="icon">` URL (including CDN hosts) or falls back to host lookup.
    func fetch(iconURL: URL?, forPageURL pageURL: URL, saveToDisk: Bool = true, completion: (@MainActor (NSImage?) -> Void)? = nil) {
        guard let host = Self.normalizedHost(from: pageURL.absoluteString) else {
            completion?(nil)
            return
        }
        let session = self.session
        var candidates = [URL]()
        if let iconURL, let scheme = iconURL.scheme?.lowercased(), scheme == "http" || scheme == "https" {
            candidates.append(iconURL)
        }
        if let origin = pageURL.scheme.flatMap({ s in pageURL.host.map { "\(s)://\($0)/favicon.ico" } }).flatMap(URL.init(string:)) {
            if !candidates.contains(origin) { candidates.append(origin) }
        }
        if let fallback = URL(string: "https://www.google.com/s2/favicons?domain=\(host)&sz=128") {
            candidates.append(fallback)
        }

        Task.detached(priority: .utility) { [weak self] in
            var bestData: Data?
            for candidate in candidates {
                if let raw = await Self.downloadImageData(from: candidate, session: session) {
                    bestData = raw
                    break
                }
            }
            let payload = bestData
            await MainActor.run { [weak self] in
                guard let self else { return }
                if let payload, let img = self.store(data: payload, forHost: host, saveToDisk: saveToDisk) {
                    completion?(img)
                } else {
                    completion?(self.cachedIcon(forHost: host))
                }
            }
        }
    }

    func prefetch(host: String) {
        guard !host.isEmpty, !inFlight.contains(host) else { return }
        if let lastFail = failedAt[host], Date().timeIntervalSince(lastFail) < 300 { return }
        if cachedIcon(forHost: host) != nil { return }

        inFlight.insert(host)
        let session = self.session
        var candidates = [URL]()
        if let direct = URL(string: "https://\(host)/favicon.ico") { candidates.append(direct) }
        if let g2 = URL(string: "https://www.google.com/s2/favicons?domain=\(host)&sz=128") { candidates.append(g2) }

        Task.detached(priority: .utility) { [weak self] in
            var foundData: Data?
            for candidate in candidates {
                if let raw = await Self.downloadImageData(from: candidate, session: session) {
                    foundData = raw
                    break
                }
            }
            let payload = foundData
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.inFlight.remove(host)
                if let payload, self.store(data: payload, forHost: host, saveToDisk: true) != nil {
                    return
                }
                self.failedAt[host] = Date()
            }
        }
    }

    private func bumpRevision() {
        pendingNotify?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.revision &+= 1
        }
        pendingNotify = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06, execute: work)
    }

    nonisolated private static func downloadImageData(from url: URL, session: URLSession) async -> Data? {
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 5
        guard let (data, resp) = try? await session.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              data.count >= 40, data.count <= 524_288 else { return nil }
        let ct = (http.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
        if ct.contains("text/html") || ct.contains("application/json") { return nil }
        return data
    }

    private static func normalizeIcon(_ image: NSImage, targetSize: CGFloat = 64) -> NSImage? {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(targetSize),
            pixelsHigh: Int(targetSize),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )
        guard let rep else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        image.draw(in: NSRect(x: 0, y: 0, width: targetSize, height: targetSize),
                   from: .zero, operation: .sourceOver, fraction: 1.0)
        NSGraphicsContext.restoreGraphicsState()
        let out = NSImage(size: NSSize(width: targetSize, height: targetSize))
        out.addRepresentation(rep)
        return out
    }

    private static func pngData(from image: NSImage) -> Data? {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }
}
