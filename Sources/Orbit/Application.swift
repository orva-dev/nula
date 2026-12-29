import SwiftUI
import WebKit

@MainActor func prompt(_ title:String,value:String="")->String? {
    let a=NSAlert();a.messageText=title;a.addButton(withTitle:"OK");a.addButton(withTitle:tr("Cancel","Отмена"))
    let field=NSTextField(frame:.init(x:0,y:0,width:310,height:26));field.stringValue=value
    a.accessoryView=field;a.window.initialFirstResponder=field
    guard a.runModal() == .alertFirstButtonReturn else{return nil}
    let s=field.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
    return s.isEmpty ? nil:s
}
@MainActor func confirm(_ title:String,_ message:String="")->Bool {
    let a=NSAlert();a.messageText=title;a.informativeText=message
    a.addButton(withTitle:tr("Cancel","Отмена"));a.addButton(withTitle:tr("Continue","Продолжить"))
    return a.runModal() == .alertSecondButtonReturn
}
@MainActor func copyText(_ text:String){NSPasteboard.general.clearContents();NSPasteboard.general.setString(text,forType:.string)}

@main @MainActor final class OrbitApp:NSObject,NSApplicationDelegate,NSWindowDelegate {
    static func main(){
        let app=NSApplication.shared
        let delegate=OrbitApp()
        app.delegate=delegate;app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate){app.run()}
    }
    var normal:Hub!
    var hosts:[NSWindow:Browser]=[:]
    var browsers:[Browser]{Array(hosts.values)}
    var front:Browser? {NSApp.orderedWindows.compactMap{hosts[$0]}.first ?? browsers.first}
    var prefs:NSWindow?
    weak var prefsOwner:Browser?
    var memory:DispatchSourceMemoryPressure?
    var timer:Timer?
    var pending=[URL]()
    var quitting=false
    var qa=false
    func applicationDidFinishLaunching(_ notification:Notification){
        NSWindow.allowsAutomaticWindowTabbing=false
        #if DEBUG
        if CommandLine.arguments.contains("--review") {qa=true;startReview();return}
        #endif
        let url=URL.applicationSupportDirectory.appending(path:"Nula/Library.sqlite")
        let legacyURL=URL.applicationSupportDirectory.appending(path:"Orbit/Library.sqlite")
        if !FileManager.default.fileExists(atPath:url.path), FileManager.default.fileExists(atPath:legacyURL.path) {
            try? FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
            try? FileManager.default.copyItem(at:legacyURL,to:url)
        }
        do {
            normal=try Hub(db:Database(url:url))
        }catch{
            let a=NSAlert();a.messageText=error.localizedDescription;a.informativeText=url.path
            a.addButton(withTitle:tr("Quit","Выйти"));a.addButton(withTitle:tr("Show in Finder","Показать в Finder"))
            if a.runModal() == .alertSecondButtonReturn {NSWorkspace.shared.activateFileViewerSelecting([url])}
            NSApp.terminate(nil);return
        }
        normal.report = { [weak self] error in self?.browsers.first(where:{!$0.isPrivate})?.showError(error.localizedDescription) }
        menus();appearance()
        if UserDefaults.standard.bool(forKey:"freshStart"){
            let sessions=normal.state.windows
            normal.state.closed=Array((sessions + normal.state.closed).prefix(5));normal.state.windows=[]
        }
        if normal.state.windows.isEmpty{create(false)}else{for w in normal.state.windows {present(w,normal)}}
        if normal.db?.recovered == true {front?.notice=tr("Recovered the previous snapshot","Восстановлена предыдущая копия")}
        if !UserDefaults.standard.bool(forKey:"setup"),let b=front {welcome(b)}
        for url in pending {front?.newTab(url.absoluteString)};pending=[]
        timer=Timer.scheduledTimer(withTimeInterval:60,repeats:true){[weak self] _ in Task{@MainActor in self?.browsers.forEach{$0.trim()}}}
        memory=DispatchSource.makeMemoryPressureSource(eventMask:[.warning,.critical],queue:.main)
        memory?.setEventHandler{[weak self] in self?.browsers.forEach{$0.trim(pressure:true)}};memory?.resume()
        NSApp.activate(ignoringOtherApps:true)
    }
    func appearance(){
        switch UserDefaults.standard.string(forKey:"appearance"){
        case "dark":NSApp.appearance=NSAppearance(named:.darkAqua)
        case "light":NSApp.appearance=NSAppearance(named:.aqua)
        default:NSApp.appearance=nil
        }
    }
    func create(_ privacy:Bool){
        if privacy {
            if let hub=try? Hub(privateMode:true){present(hub.state.windows[0],hub)}
        } else {
            guard let normal else{return}
            let w=Session(front.flatMap{$0.isPrivate ? nil:$0.profile.id} ?? normal.state.profiles[0].id)
            normal.state.windows.append(w);present(w,normal)
        }
    }
    func present(_ session:Session,_ hub:Hub){
        let b=Browser(hub:hub,session:session);b.app=self
        let w=NSWindow(contentRect:NSRect(x:0,y:0,width:1160,height:760),styleMask:[.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
        w.title=b.isPrivate ? tr("Nula • Private","Nula • Приватное окно"):"Nula"
        w.isReleasedWhenClosed=false;w.isRestorable=false
        w.titlebarAppearsTransparent=true;w.titleVisibility = .hidden;w.titlebarSeparatorStyle = .none
        w.toolbar = NSToolbar(identifier: "orbit.titlebar")
        w.toolbarStyle = .unifiedCompact
        w.collectionBehavior.insert(.fullScreenPrimary)
        w.minSize=NSSize(width:700,height:470);w.delegate=self
        w.setContentSize(NSSize(width:min(1160,(NSScreen.main?.visibleFrame.width ?? 1250)-48),height:min(760,(NSScreen.main?.visibleFrame.height ?? 850)-44)))
        w.center()
        if !session.frame.isEmpty {w.setFrame(from:session.frame)}
        else if let previous=front?.window {w.cascadeTopLeft(from:NSPoint(x:previous.frame.minX+22,y:previous.frame.maxY-22))}
        hosts[w]=b;b.window=w
        let host=OrbitHostingView(rootView:BrowserView(b:b));host.sizingOptions=[]
        w.contentView=host;w.makeKeyAndOrderFront(nil);b.restore()
    }
    func restoreClosed(){
        guard let w=normal.state.closed.first else{return}
        normal.state.closed.removeFirst();normal.state.windows.append(w);present(w,normal)
    }
    func application(_ application:NSApplication,open urls:[URL]){
        for url in urls.compactMap({safeURL($0.absoluteString)}) {
            guard normal != nil else {pending.append(url);continue}
            if browsers.allSatisfy({$0.isPrivate}){create(false)}
            guard let b=NSApp.orderedWindows.compactMap({hosts[$0]}).first(where:{!$0.isPrivate}) else{continue}
            b.window?.makeKeyAndOrderFront(nil);b.newTab(url.absoluteString)
        }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{
        if hosts.isEmpty{create(false)};return true
    }
    func windowDidMove(_ n:Notification){saveFrame(n)}
    func windowDidResize(_ n:Notification){saveFrame(n)}
    func saveFrame(_ n:Notification){
        guard let w=n.object as? NSWindow,let b=hosts[w],!w.styleMask.contains(.fullScreen),!b.isPrivate else{return}
        b.session.frame=w.frameDescriptor
    }
    func safeClose(_ b:Browser)->Bool{
        !(b.downloads.busy || b.pages.values.contains(where:{$0.dirty})) || confirm(tr("Close with unfinished work?","Закрыть с незавершёнными действиями?"),tr("Unsaved changes and active transfers may be lost.","Несохранённые изменения и активные загрузки могут быть потеряны."))
    }
    func windowShouldClose(_ sender:NSWindow)->Bool{hosts[sender].map(safeClose) ?? true}
    func windowWillClose(_ notification:Notification){
        guard let w=notification.object as? NSWindow else{return}
        if w===prefs {prefs=nil;prefsOwner=nil;return}
        guard !quitting,let b=hosts.removeValue(forKey:w) else{return}
        if prefsOwner===b{prefs?.close()}
        w.contentView=nil;b.shutdown()
        if !b.isPrivate {
            normal.state.closed.insert(b.session,at:0)
            normal.state.closed=Array(normal.state.closed.prefix(5))
            normal.state.windows.removeAll{$0.id==b.id}
            normal.save(sync:true)
        }
    }
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
        if !browsers.allSatisfy(safeClose){return .terminateCancel}
        quitting=true
        guard let normal else{return .terminateNow}
        let affected=normal.state.profiles.filter{$0.clearOnExit}.map(\.id)
        for i in normal.state.profiles.indices where affected.contains(normal.state.profiles[i].id){
            normal.state.profiles[i].history=[];normal.state.profiles[i].downloads=[];normal.state.profiles[i].closed=[]
            normal.state.profiles[i].permissions=[:]
        }
        if !affected.isEmpty{
            normal.state.closed.removeAll{$0.spaces.contains{affected.contains($0.profileID)}}
            for i in normal.state.windows.indices{
                for j in normal.state.windows[i].spaces.indices where affected.contains(normal.state.windows[i].spaces[j].profileID){
                    let t=Tab();normal.state.windows[i].spaces[j].tabs=[t];normal.state.windows[i].spaces[j].selected=t.id;normal.state.windows[i].spaces[j].split=nil
                }
            }
        }
        normal.save(sync:true,purge:!affected.isEmpty)
        guard !affected.isEmpty else{return .terminateNow}
        browsers.forEach{$0.shutdown()}
        let group=DispatchGroup()
        for id in affected {group.enter();normal.store(id).removeData(ofTypes:WKWebsiteDataStore.allWebsiteDataTypes(),modifiedSince:.distantPast){group.leave()}}
        group.notify(queue:.main){sender.reply(toApplicationShouldTerminate:true)}
        return .terminateLater
    }
    func settings(_ b:Browser){
        prefs?.close()
        let w=NSWindow(contentRect:.init(x:0,y:0,width:800,height:560),styleMask:[.closable,.titled,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
        w.isReleasedWhenClosed=false;w.isRestorable=false;w.title=tr("Nula Settings","Настройки Nula");w.minSize = .init(width:700,height:470)
        w.titlebarAppearsTransparent=true;w.titleVisibility = .hidden;w.titlebarSeparatorStyle = .none
        w.toolbar = NSToolbar(identifier: "orbit.settings.titlebar")
        w.toolbarStyle = .unifiedCompact
        prefs=w;prefsOwner=b;w.delegate=self
        w.contentView=OrbitHostingView(rootView:SettingsView(b:b))
        let screenFrame = (b.window?.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
        if let f = screenFrame {
            let x = round(f.midX - w.frame.width * 0.5)
            let y = round(f.midY - w.frame.height * 0.5)
            w.setFrameOrigin(NSPoint(x: max(f.minX, x), y: max(f.minY, y)))
        } else {
            w.center()
        }
        w.makeKeyAndOrderFront(nil)
    }
    func welcome(_ b:Browser){
        guard let w=b.window else{return}
        let panel=NSPanel(contentRect:.init(x:0,y:0,width:620,height:420),styleMask:[.titled,.fullSizeContentView],backing:.buffered,defer:false)
        panel.titleVisibility = .hidden;panel.titlebarAppearsTransparent=true;panel.titlebarSeparatorStyle = .none;panel.isReleasedWhenClosed=false
        panel.contentView=OrbitHostingView(rootView:Welcome(b:b){[weak panel] in
            if let panel {w.endSheet(panel);panel.contentView=nil}
            UserDefaults.standard.set(true,forKey:"setup")
        });w.beginSheet(panel)
    }
}
