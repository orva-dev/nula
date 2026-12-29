import Foundation
import SQLite3
import Combine
import WebKit

struct Session: Codable, Identifiable {
    var id = UUID()
    var spaces: [Space]
    var active: UUID
    var frame = ""
    init(_ profileID: UUID, name: String = tr("Personal","Личное")) {
        var s = Space(profileID:profileID, name:name)
        s.selected = s.tabs[0].id
        spaces = [s]; active = s.id
    }
}
struct Archive: Codable {
    var profiles:[Profile], windows:[Session], closed:[Session] = []
    init() {
        let p = Profile(name:tr("Default","Основной"))
        profiles = [p]; windows = [Session(p.id)]
    }
    var valid: Bool {
        let ids = Set(profiles.map(\.id))
        return !profiles.isEmpty && ids.count == profiles.count && (windows+closed).allSatisfy { w in
            w.spaces.contains{$0.id == w.active} && w.spaces.allSatisfy{ ids.contains($0.profileID) && !$0.tabs.isEmpty }
        }
    }
}
enum StorageError: LocalizedError {
    case unreadable, future, write
    var errorDescription:String? {
        switch self {
        case .unreadable:return tr("Nula couldn't read the session. The database has been preserved.","Не удалось прочитать сессию Nula. База сохранена.")
        case .future:return tr("Open this database with a newer Nula.","Откройте базу в более новой версии Nula.")
        case .write:return tr("Could not save changes. Check available space.","Не удалось сохранить изменения. Проверьте место на диске.")
        }
    }
}
final class Database {
    let url:URL
    private var db:OpaquePointer?
    private(set) var recovered = false
    init(url:URL) throws {
        self.url = url
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        guard sqlite3_open_v2(url.path,&db,SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX,nil) == SQLITE_OK else{throw StorageError.unreadable}
        sqlite3_busy_timeout(db,2000)
        guard let v = scalar("PRAGMA user_version") else {throw StorageError.unreadable}
        if v > 2 {throw StorageError.future}
        try exec("PRAGMA secure_delete=ON; PRAGMA synchronous=FULL;")
        if v == 0 {try exec("BEGIN; CREATE TABLE snapshots(id INTEGER PRIMARY KEY, payload BLOB NOT NULL); PRAGMA user_version=1; COMMIT;")}
        if v < 2 {try exec("BEGIN; ALTER TABLE snapshots ADD COLUMN saved REAL NOT NULL DEFAULT 0; PRAGMA user_version=2; COMMIT;")}
    }
    deinit {sqlite3_close(db)}
    private func exec(_ sql:String) throws {
        guard sqlite3_exec(db,sql,nil,nil,nil) == SQLITE_OK else {throw StorageError.write}
    }
    private func scalar(_ sql:String)->Int32? {
        var s:OpaquePointer?; defer{sqlite3_finalize(s)}
        guard sqlite3_prepare_v2(db,sql,-1,&s,nil)==SQLITE_OK, sqlite3_step(s)==SQLITE_ROW else{return nil}
        return sqlite3_column_int(s,0)
    }
    func read(previous:Bool=false)throws->Archive {
        var s:OpaquePointer?; defer{sqlite3_finalize(s)}
        guard sqlite3_prepare_v2(db,"SELECT payload FROM snapshots ORDER BY id DESC LIMIT 2",-1,&s,nil)==SQLITE_OK else {throw StorageError.unreadable}
        var count=0
        while true {
            let result = sqlite3_step(s)
            if result == SQLITE_DONE && count == 0 && !previous {return Archive()}
            guard result == SQLITE_ROW else {throw StorageError.unreadable}
            count += 1
            if previous && count == 1 {continue}
            if let bytes = sqlite3_column_blob(s,0), let a = try? JSONDecoder().decode(Archive.self,from:Data(bytes:bytes,count:Int(sqlite3_column_bytes(s,0)))), a.valid {
                recovered = count > 1; return a
            }
        }
    }
    func write(_ state:Archive, purge:Bool=false)throws {
        guard state.valid else{throw StorageError.write}
        let data = try JSONEncoder().encode(state)
        try exec("BEGIN IMMEDIATE")
        do {
            var s:OpaquePointer?; defer{sqlite3_finalize(s)}
            guard sqlite3_prepare_v2(db,"INSERT INTO snapshots(payload,saved) VALUES(?,?)",-1,&s,nil)==SQLITE_OK else{throw StorageError.write}
            let result = data.withUnsafeBytes { ptr -> Int32 in
                sqlite3_bind_blob(s,1,ptr.baseAddress,Int32(ptr.count),nil)
                sqlite3_bind_double(s,2,Date().timeIntervalSince1970)
                let status = sqlite3_step(s); sqlite3_clear_bindings(s); return status
            }
            guard result == SQLITE_DONE else{throw StorageError.write}
            try exec("DELETE FROM snapshots WHERE id < (SELECT max(id) FROM snapshots) - \(purge ? 0 : 1); COMMIT")
        } catch {try? exec("ROLLBACK");throw error}
    }
}
@MainActor final class Hub:ObservableObject {
    @Published var state:Archive {didSet{schedule()}}
    let db:Database?
    var stores = [UUID:WKWebsiteDataStore]()
    var pending:DispatchWorkItem?
    private let queue = DispatchQueue(label:"dev.orva.orbit.session",qos:.utility)
    var privateStore:WKWebsiteDataStore?
    var isPrivate:Bool {privateStore != nil}
    var report:((Error)->Void)?
    init(db:Database? = nil, privateMode:Bool=false)throws{
        self.db = privateMode ? nil : db
        state = try self.db?.read() ?? Archive()
        if privateMode {privateStore = .nonPersistent(); state.windows[0].spaces[0].name = tr("Private","Приватное")}
    }
    func store(_ id:UUID)->WKWebsiteDataStore {
        if let privateStore{return privateStore}
        if let store = stores[id]{return store}
        let store = WKWebsiteDataStore(forIdentifier:id);stores[id]=store;return store
    }
    func schedule(){
        guard db != nil else{return}
        pending?.cancel()
        let task = DispatchWorkItem{[weak self] in self?.save()}
        pending=task; DispatchQueue.main.asyncAfter(deadline:.now()+1.2,execute:task)
    }
    func save(sync:Bool=false,purge:Bool=false){
        pending?.cancel(); guard let db else{return}
        let snapshot = state
        if sync {
            do { try queue.sync{try db.write(snapshot,purge:purge)} }catch{report?(error)}
        } else {
            queue.async{[weak self] in
                do {try db.write(snapshot,purge:purge)} catch{DispatchQueue.main.async{self?.report?(error)}}
            }
        }
    }
}
