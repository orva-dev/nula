import SwiftUI
import WebKit
import Foundation

func tr(_ en: String, _ ru: String) -> String {
    let lang = UserDefaults.standard.string(forKey: "language") ?? "auto"
    return lang == "ru" || (lang == "auto" && Locale.preferredLanguages.first?.hasPrefix("ru") == true) ? ru : en
}
struct Tab: Codable, Identifiable, Equatable {
    var id = UUID(), url = "", title = "", alias = "", folder = ""
    var pinned = false, protected = false
    var last = Date()
    var name: String { !alias.isEmpty ? alias : (!title.isEmpty ? title : (URL(string:url)?.host ?? tr("New Tab","Новая вкладка"))) }
}
enum Layout: String, Codable, CaseIterable { case standard, compact, focus }
struct Space: Codable, Identifiable {
    var id = UUID()
    var profileID: UUID
    var name: String
    var icon = "square.stack"
    var color = "blue"
    var tabs = [Tab()]
    var selected: UUID?
    var split: UUID?
    var horizontal = false
    var right = false
    var layout = Layout.standard
    var favorites = [Entry]()
    var columns = 4
    var blank = false
    var wallpaper = ""
    var folders = [String]()
}
struct Entry: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var url: String
    var date = Date()
    var folder = ""
    var path = ""
}
struct Profile: Codable, Identifiable {
    var id = UUID()
    var name: String
    var history = [Entry]()
    var bookmarks = [Entry]()
    var reading = [Entry]()
    var closed = [Entry]()
    var downloads = [Entry]()
    var groups = [Entry]()
    var search = "https://duckduckgo.com/?q=%s"
    var keywords = ["g":"https://www.google.com/search?q=%s","yt":"https://www.youtube.com/results?search_query=%s","gh":"https://github.com/search?q=%s","wiki":"https://en.wikipedia.org/wiki/Special:Search?search=%s"]
    var askDownload = true
    var downloadFolder = ""
    var blocking = true
    var exceptions = [String]()
    var rules = ""
    var popups = false
    var inspect = false
    var clearOnExit = false
    var permissions = [String:String]()
    var zoom = [String:Double]()
    var exclusions = [String]()
    var memory = 0
    var minutes = 30
    var homepage = ""
}
enum Panel: String, CaseIterable, Identifiable { case bookmarks, history, downloads, closed, reading, groups, data, resources, integrations
    var id: String {rawValue}
}
