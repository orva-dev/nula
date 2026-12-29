import AppKit
import WebKit
import Combine

@MainActor final class Browser: NSObject, ObservableObject {
    let hub: Hub, id: UUID
    weak var app: OrbitApp?
    weak var window:NSWindow?
    let downloads = Downloads()
    @Published var panel:Panel?
    @Published var palette = false
    @Published var findVisible = false
    @Published var addressFocus = 0
    @Published var selection = Set<UUID>()
    @Published var pages = [UUID:Page]()
    @Published var preview:Page? {didSet{if oldValue !== preview {oldValue?.shutdown()}}}
    @Published var notice:String?
    var observers = [UUID:AnyCancellable]()
    var subscription: AnyCancellable?
    var rules = [UUID:WKContentRuleList]()
    var cosmeticRules = [UUID:WKContentRuleList]()
    var ruleGeneration = [UUID:UUID]()
    var loaded = Set<UUID>()
    var queued = [UUID:URL]()
    var isPrivate:Bool {hub.isPrivate}
    var session:Session {
        get {hub.state.windows.first{$0.id==id} ?? archived}
        set {if let i=hub.state.windows.firstIndex(where:{$0.id==id}) {hub.state.windows[i]=newValue}}
    }
    private let archived:Session
    var spaces:[Space]{session.spaces}
    var profiles:[Profile]{hub.state.profiles}
    var space:Space {
        get {spaces.first{$0.id==session.active} ?? spaces[0]}
        set {if let i=spaces.firstIndex(where:{$0.id==newValue.id}) {session.spaces[i]=newValue}}
    }
    var profile:Profile {
        get {profiles.first{$0.id == space.profileID} ?? profiles[0]}
        set {if let i=profiles.firstIndex(where:{$0.id==newValue.id}) {hub.state.profiles[i]=newValue}}
    }
    var tab:Tab {space.tabs.first{$0.id==space.selected} ?? space.tabs[0]}
    var current:Page? {pages[tab.id]}
    var dataStore:WKWebsiteDataStore { hub.store(profile.id) }
    init(hub:Hub,session:Session) {
        self.hub=hub;id=session.id;archived=session
        super.init()
        downloads.browser=self
        subscription=hub.objectWillChange.sink{[weak self] _ in self?.objectWillChange.send()}
    }
    func owner(_ id:UUID)->Space? {spaces.first{$0.tabs.contains(where:{$0.id==id})}}
    func profileFor(_ id:UUID)->Profile {
        let pid = owner(id)?.profileID
        return profiles.first{$0.id==pid} ?? profile
    }
    func editProfile(for id:UUID,_ edit:(inout Profile)->Void){
        var p=profileFor(id);edit(&p);profile=p
    }
    func recordDownload(_ entry:Entry,profileID:UUID){
        if let i = profiles.firstIndex(where:{$0.id==profileID}){hub.state.profiles[i].downloads.insert(entry,at:0)}
    }
    func update(_ id:UUID,_ edit:(inout Tab)->Void){
        guard var s=owner(id),let i=s.tabs.firstIndex(where:{$0.id==id}) else{return}
        let before=s.tabs[i]; edit(&s.tabs[i]); if before != s.tabs[i] {space=s}
    }
    func committed(_ id:UUID,url:URL,title:String){
        guard owner(id) != nil, safeURL(url.absoluteString) != nil else{return}
        update(id){$0.url=url.absoluteString;$0.title=title}
        guard !isPrivate else{return}
        editProfile(for:id){p in
            if p.history.first?.url==url.absoluteString {p.history.removeFirst()}
            p.history.insert(Entry(title:title.isEmpty ? url.absoluteString:title,url:url.absoluteString),at:0)
            if p.history.count>5000 {p.history.removeLast(p.history.count-5000)}
        }
    }
    func page(_ id:UUID)->Page? {pages[id]}
    func register(_ page:Page,_ id:UUID) {
        pages[id]=page
        observers[id]=page.chromeDidChange.sink{[weak self] _ in self?.objectWillChange.send()}
        let pid=profileFor(id).id
        if let list=rules[pid]{page.applyRules(list, cosmetic: cosmeticRules[pid])}
        if ruleGeneration[pid]==nil {configure(profileFor(id))}
    }
    func configure(_ p:Profile) {
        let token=UUID();ruleGeneration[p.id]=token
        var source=p
        if isPrivate {source.id=UUID(uuidString:"00000000-0000-0000-0000-000000000001")!;source.exceptions=[];source.rules=""}
        compileRules(source){[weak self] list,error in
            guard let self,self.ruleGeneration[p.id]==token else{return}
            self.loaded.insert(p.id);self.rules[p.id]=list
            for (id,page) in self.pages where self.profileFor(id).id==p.id {
                page.applyRules(list, cosmetic: self.cosmeticRules[p.id])
                if let url=self.queued.removeValue(forKey:id) {page.load(url)}
            }
            if let error{self.showError(error)}
        }
        compileCosmeticShield(source){[weak self] cosmetic in
            guard let self,self.ruleGeneration[p.id]==token else{return}
            self.cosmeticRules[p.id]=cosmetic
            for (id,page) in self.pages where self.profileFor(id).id==p.id {
                page.applyRules(self.rules[p.id], cosmetic: cosmetic)
            }
        }
    }
    func reloadRules(){
        for other in app?.browsers ?? [self] where other.hub === hub {other.configure(profile)}
    }
    func load(_ page:Page,_ id:UUID,_ url:URL){
        if loaded.contains(profileFor(id).id){page.load(url)}else{queued[id]=url}
    }
    @discardableResult func ensure(_ id:UUID)->Page {
        if let page=pages[id]{return page}
        let p=Page(b:self,id:id);register(p,id)
        if let str=owner(id)?.tabs.first(where:{$0.id==id})?.url,let url=safeURL(str){load(p,id,url)}
        return p
    }
    func restore(){
        if !tab.url.isEmpty {ensure(tab.id)}
        if let side=space.split,space.tabs.contains(where:{$0.id==side && !$0.url.isEmpty}){ensure(side)}
    }
    func popup(_ config:WKWebViewConfiguration)->WKWebView {
        newTab();let id=tab.id
        let p=Page(b:self,id:id,configuration:config);register(p,id);return p.web
    }
    func openPreview(_ url:URL){
        guard safeURL(url.absoluteString) != nil else{return}
        let p=Page(b:self,id:UUID(),preview:true);preview=p
        p.applyRules(rules[profile.id], cosmetic: cosmeticRules[profile.id]);p.load(url)
    }
    func select(_ id:UUID){
        guard space.tabs.contains(where:{$0.id==id}) else{return}
        if space.split==id {swap();return}
        update(tab.id){$0.last=Date()}
        selection=[];space.selected=id;update(id){$0.last=Date()};restore()
    }
    func newTab(_ url:String="",background:Bool=false){
        guard url.isEmpty || safeURL(url) != nil else{return}
        let t=Tab(url:url);space.tabs.append(t)
        if !background {select(t.id)}
    }
    func duplicate(_ id:UUID){if let t=space.tabs.first(where:{$0.id==id}){newTab(t.url)}}
    func release(_ id:UUID){
        queued[id]=nil;observers[id]=nil;pages.removeValue(forKey:id)?.shutdown()
    }
    func discard(_ id:UUID){
        guard let page=pages[id],tab.id != id, space.split != id, page.canDiscard,!downloads.busy,
              let t=owner(id)?.tabs.first(where:{$0.id==id}), !t.protected, !t.pinned,
              let host=safeURL(t.url)?.host,!profileFor(id).exclusions.contains(host) else{return}
        release(id)
    }
    func trim(pressure:Bool=false){
        for id in Array(pages.keys){
            let p=profileFor(id)
            guard p.memory>0,let t=owner(id)?.tabs.first(where:{$0.id==id}) else{continue}
            let minutes = pressure ? 2 : p.memory==1 ? 30:p.memory==2 ? 5:max(1,p.minutes)
            if Date().timeIntervalSince(t.last)>Double(minutes*60) {discard(id)}
        }
    }
    func close(_ id:UUID){
        guard let t=space.tabs.first(where:{$0.id==id}) else{return}
        if pages[id]?.dirty==true && !confirm(tr("Discard unsaved changes?","Закрыть без сохранения?")){return}
        if !t.url.isEmpty && !isPrivate{
            profile.closed.insert(Entry(title:t.name,url:t.url),at:0)
            if profile.closed.count>100 {profile.closed.removeLast()}
        }
        remove([id])
    }
    func remove(_ ids:Set<UUID>){
        var s=space
        let i=s.tabs.firstIndex(where:{$0.id==s.selected}) ?? 0
        for id in ids {release(id)}
        s.tabs.removeAll{ids.contains($0.id)}
        if s.tabs.isEmpty{s.tabs=[Tab()]}
        if ids.contains(s.selected ?? UUID()){s.selected=s.tabs[min(i,s.tabs.count-1)].id}
        if ids.contains(s.split ?? UUID()) || s.selected==s.split{s.split=nil}
        selection=[];space=s;restore()
    }
    func reopen(){
        if let t=profile.closed.first {profile.closed.removeFirst();newTab(t.url)}
        else if !isPrivate {app?.restoreClosed()}
    }
    func reorder(_ id:UUID,before:UUID){
        guard id != before,var s=Optional(space),let from=s.tabs.firstIndex(where:{$0.id==id}),let target=s.tabs.first(where:{$0.id==before}) else{return}
        var t=s.tabs.remove(at:from);t.pinned=target.pinned;t.folder=target.folder
        s.tabs.insert(t,at:s.tabs.firstIndex(where:{$0.id==before}) ?? s.tabs.count);space=s
    }
    func move(_ ids:Set<UUID>,to:UUID){
        guard var target=spaces.first(where:{$0.id==to && to != space.id}) else{return}
        let list=space.tabs.filter{ids.contains($0.id)}
        guard !list.isEmpty else{return}
        let cross=target.profileID != profile.id
        if cross && !confirm(tr("Reload URLs in a different profile?","Загрузить адреса в другом профиле?"),tr("Cookies stay behind. URLs may contain private data.","Cookie останутся здесь. Адреса могут содержать личные данные.")){return}
        if cross && ids.contains(where:{pages[$0]?.dirty==true}){showError(tr("Save your changes first.","Сначала сохраните изменения."));return}
        if !cross {
            var s=space
            s.tabs.removeAll{ids.contains($0.id)}
            if s.tabs.isEmpty{s.tabs=[Tab()]}
            if ids.contains(tab.id){s.selected=s.tabs[0].id}
            if let side=s.split,ids.contains(side) || side==s.selected{s.split=nil}
            space=s
        } else {remove(ids)}
        target.tabs.append(contentsOf:list);target.selected=list[0].id
        if target.split==target.selected {target.split=nil}
        space=target;selection=[];restore()
    }
    func detach(_ ids:Set<UUID>){
        guard !isPrivate, !ids.contains(where:{pages[$0]?.dirty==true}),let app else{showError(tr("Only saved, regular tabs can move to a new window.","Сохраните изменения. Перенос доступен в обычных окнах."));return}
        let list=space.tabs.filter{ids.contains($0.id)};guard !list.isEmpty else{return}
        var w=Session(profile.id,name:space.name);w.spaces[0].tabs=list;w.spaces[0].selected=list[0].id
        remove(ids);hub.state.windows.append(w);app.present(w,hub)
    }
    func switchSpace(_ id:UUID){
        guard spaces.contains(where:{$0.id==id}) else{return}
        update(tab.id){$0.last=Date()}
        preview=nil;selection=[];panel=nil;findVisible=false;palette=false
        session.active=id;update(tab.id){$0.last=Date()};restore()
    }
    func addSpace(_ name:String,profileID:UUID,icon:String="square.stack"){
        guard !name.isEmpty,profiles.contains(where:{$0.id==profileID}) else{return}
        var s=Space(profileID:profileID,name:name,icon:icon);s.selected=s.tabs[0].id
        session.spaces.append(s);switchSpace(s.id)
    }
    func addProfile(_ name:String){
        guard !isPrivate,!name.isEmpty else{return}
        let p=Profile(name:name);hub.state.profiles.append(p);addSpace(name,profileID:p.id)
    }
    func toggleSplit(_ id:UUID?=nil){
        if id==nil && space.split != nil {space.split=nil;return}
        var side=id ?? space.tabs.last(where:{$0.id != tab.id && !$0.url.isEmpty})?.id
        if side==nil && !tab.url.isEmpty {newTab(tab.url,background:true);side=space.tabs.last?.id}
        guard let side,side != tab.id,space.tabs.contains(where:{$0.id==side}) else{return}
        space.split=side;restore()
    }
    func swap(){guard let side=space.split else{return};var s=space;s.split=tab.id;s.selected=side;space=s;restore()}
    func bookmark(){
        guard !tab.url.isEmpty else{return}
        if profile.bookmarks.contains(where:{$0.url==tab.url}) {profile.bookmarks.removeAll{[url=tab.url] in $0.url==url}}
        else {profile.bookmarks.insert(Entry(title:tab.name,url:tab.url),at:0)}
    }
    func favorite(){
        let t=tab;guard !t.url.isEmpty else{return}
        if space.favorites.contains(where:{$0.url==t.url}){space.favorites.removeAll{$0.url==t.url}}
        else{space.favorites.append(Entry(title:t.name,url:t.url))}
    }
    func searchURL(_ input:String)->URL? {Address.resolve(input,profile:profile)}
    func navigate(_ input:String){
        guard let url=searchURL(input) else{showError(tr("Only valid HTTP and HTTPS addresses can open here.","Проверьте адрес. Допустимы HTTP и HTTPS."));return}
        let id=tab.id, p=ensure(id);load(p,id,url);window?.makeFirstResponder(p.web)
    }
    func clearAll(){
        guard confirm(tr("Clear this profile’s browsing data?","Очистить данные профиля?"),tr("This signs you out and removes history, permissions and download records. Open tabs and bookmarks stay.","Вы выйдете из аккаунтов. История, разрешения и список загрузок удалятся. Вкладки и закладки останутся.")) else{return}
        profile.history=[];profile.closed=[];profile.downloads=[];profile.permissions=[:]
        let pid=profile.id
        hub.state.closed.removeAll{$0.spaces.contains(where:{$0.profileID==pid})}
        hub.save(purge:true)
        dataStore.removeData(ofTypes:WKWebsiteDataStore.allWebsiteDataTypes(),modifiedSince:.distantPast){[weak self] in self?.notice=tr("Website data cleared","Данные сайтов удалены")}
    }
    func openExternal(_ url:URL){
        guard safeURL(url.absoluteString) != nil,let app=NSWorkspace.shared.urlForApplication(withBundleIdentifier:"com.apple.Safari"),
              confirm(tr("Open in Safari?","Открыть в Safari?"),url.absoluteString) else{return}
        NSWorkspace.shared.open([url],withApplicationAt:app,configuration:NSWorkspace.OpenConfiguration())
    }
    func settings(){app?.settings(self)}
    func newWindow(privateMode:Bool){app?.create(privateMode)}
    func focusAddress(){if space.layout == .focus {palette=true}else{addressFocus+=1}}
    func showError(_ message:String){ notice=message }
    func run(_ command:String){
        switch command {
        case "new":newTab();focusAddress()
        case "close":if space.tabs.count==1 && tab.url.isEmpty{window?.performClose(nil)}else{close(tab.id)}
        case "reopen":reopen()
        case "private":newWindow(privateMode:true)
        case "sidebar":space.layout = space.layout == .standard ? .compact:.standard
        case "focus":space.layout = space.layout == .focus ? .standard:.focus
        case "split":toggleSplit()
        case "bookmark":bookmark()
        case "library":panel = .bookmarks
        case "settings":settings()
        case "find":findVisible.toggle()
        case "home":if profile.homepage.isEmpty{newTab()}else{navigate(profile.homepage)}
        case "clear":clearAll()
        case "copy":if !tab.url.isEmpty {copyText(tab.url)}
        case "preview":if let u=safeURL(tab.url){openPreview(u)}
        case "group":
            if let name=prompt(tr("Save tab group","Сохранить группу вкладок")) {
                let tabs=space.tabs.filter{!$0.url.isEmpty && (selection.isEmpty || selection.contains($0.id))}
                profile.groups += tabs.map{Entry(title:$0.name,url:$0.url,folder:name)}
            }
        case "readingList":
            if !tab.url.isEmpty && !profile.reading.contains(where:{$0.url==tab.url}) {profile.reading.append(Entry(title:tab.name,url:tab.url))}
        case "next","previous":
            let tabs=space.tabs;let index=tabs.firstIndex(where:{$0.id==tab.id}) ?? 0
            select(tabs[(index+tabs.count+(command=="next" ? 1:-1))%tabs.count].id)
        default:if let p=Panel(rawValue:command){panel=p}else{current?.action(command)}
        }
    }
    func shutdown(){
        downloads.cancelAll(); preview=nil;for id in Array(pages.keys){release(id)}
        subscription=nil
    }
}
