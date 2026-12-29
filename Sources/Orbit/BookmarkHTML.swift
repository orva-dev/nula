import AppKit
import UniformTypeIdentifiers

/// Netscape Bookmark File format. Never render imported markup or load its linked resources.
enum BookmarkHTML {
    private static let token = try! NSRegularExpression(
        pattern: #"(?is)<(h3|a)\b([^<>]*)>([^<>]*)</\1\s*>|<(/?)dl\b[^<>]*>"#)
    private static let href = try! NSRegularExpression(
        pattern: #"(?i)(?:^|\s)href\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"']+))"#)
    private static let entity = try! NSRegularExpression(
        pattern: #"&(?:amp|lt|gt|quot|apos|nbsp|#[0-9]{1,7}|#x[a-fA-F0-9]{1,6});"#)

    private static func unescape(_ value: String) -> String {
        let s = value as NSString
        var out = "", pos = 0
        entity.enumerateMatches(in: value, range: NSRange(location: 0, length: s.length)) { match, _, _ in
            guard let range = match?.range else { return }
            out += s.substring(with: NSRange(location: pos, length: range.location-pos))
            let raw = s.substring(with: range)
            let named = ["&amp;":"&", "&lt;":"<", "&gt;":">", "&quot;":"\"", "&apos;":"'", "&nbsp;":" "]
            if let decoded = named[raw] { out += decoded }
            else {
                let hex = raw.hasPrefix("&#x")
                let number = raw.dropFirst(hex ? 3 : 2).dropLast()
                if let n = UInt32(number, radix: hex ? 16 : 10), let scalar = Unicode.Scalar(n) {
                    out.unicodeScalars.append(scalar)
                } else { out += raw }
            }
            pos = NSMaxRange(range)
        }
        return out + s.substring(from: pos)
    }

    static let limit = 16 * 1024 * 1024

    static func read(_ data: Data) -> [Entry] {
        guard data.count <= limit, let html = String(data: data, encoding: .utf8) else { return [] }
        let s = html as NSString
        var pending = "", folders = [String](), entries = [Entry](), seen = Set<String>()
        token.enumerateMatches(in: html, range: NSRange(location: 0, length: s.length)) { m, _, stop in
            guard let m else { return }
            func part(_ i: Int) -> String { s.substring(with: m.range(at: i)) }
            if m.range(at: 4).location != NSNotFound {
                if part(4).isEmpty {
                    guard folders.count < 64 else { stop.pointee = true; entries.removeAll(); return }
                    folders.append(pending)
                } else { _ = folders.popLast() }
                pending = ""
                return
            }
            let title = unescape(part(3)).trimmingCharacters(in: .whitespacesAndNewlines)
            if part(1).lowercased() == "h3" { pending = String(title.prefix(256)); return }
            let attrs = part(2) as NSString
            guard let hit = href.firstMatch(in: attrs as String, range: NSRange(location: 0, length: attrs.length)),
                  let r = (1...3).map({ hit.range(at: $0) }).first(where: { $0.location != NSNotFound }),
                  r.length <= 8192,
                  let url = safeURL(unescape(attrs.substring(with: r))),
                  seen.insert(url.absoluteString).inserted else { return }
            let path = folders.filter { !$0.isEmpty }.joined(separator: " / ")
            entries.append(Entry(title: title.isEmpty ? (url.host ?? url.absoluteString) : String(title.prefix(1024)),
                                 url: url.absoluteString, folder: String(path.prefix(1024))))
        }
        return entries
    }

    private static func escape(_ value: String) -> String {
        value.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;").replacingOccurrences(of: "'", with: "&#39;")
    }

    static func write(_ entries: [Entry]) -> Data {
        var out = """
        <!DOCTYPE NETSCAPE-Bookmark-file-1>
        <META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">
        <TITLE>Nula</TITLE>
        <H1>Nula</H1>
        <DL><p>
        
        """
        var stack = [String]()
        for entry in entries {
            guard let url = safeURL(entry.url) else { continue }
            let path = entry.folder.components(separatedBy: " / ").filter { !$0.isEmpty }
            let shared = zip(stack, path).prefix(while: { $0 == $1 }).count
            for _ in stack.dropFirst(shared) { out += "</DL><p>\n" }
            for folder in path.dropFirst(shared) { out += "<DT><H3>\(escape(folder))</H3>\n<DL><p>\n" }
            stack = path
            out += "<DT><A HREF=\"\(escape(url.absoluteString))\">\(escape(entry.title))</A>\n"
        }
        out += String(repeating: "</DL><p>\n", count: stack.count + 1)
        return Data(out.utf8)
    }

    @MainActor static func importInto(_ b: Browser) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.html]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let file = try FileHandle(forReadingFrom: url)
            defer { try? file.close() }
            guard let data = try file.read(upToCount: limit+1), data.count <= limit else {
                b.showError(tr("Choose an HTML file up to 16 MB.", "Выберите HTML-файл до 16 МБ.")); return
            }
            let existing = Set(b.profile.bookmarks.map(\.url))
            let parsed = read(data)
            let additions = parsed.filter { !existing.contains($0.url) }
            guard !parsed.isEmpty else {
                b.showError(tr("No HTTP or HTTPS bookmarks in this UTF-8 HTML file.", "В HTML-файле UTF-8 нет закладок HTTP или HTTPS.")); return
            }
            if !additions.isEmpty { b.profile.bookmarks.append(contentsOf: additions) }
            b.notice = tr("Bookmarks added: ", "Добавлено закладок: ") + String(additions.count)
        } catch { b.showError(error.localizedDescription) }
    }

    @MainActor static func export(_ b: Browser) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.html]
        panel.nameFieldStringValue = "Nula.html"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try write(b.profile.bookmarks).write(to: url, options: .atomic) }
        catch { b.showError(error.localizedDescription) }
    }
}
