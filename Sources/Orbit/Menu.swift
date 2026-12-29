import AppKit

struct Action {
    let id:String,title:String,key:String,flags:NSEvent.ModifierFlags
    init(_ id:String,_ en:String,_ ru:String,_ key:String="",_ flags:NSEvent.ModifierFlags = .command){
        self.id=id;title=tr(en,ru);self.key=key;self.flags=flags
    }
    var effective:String {UserDefaults.standard.string(forKey:"key."+id) ?? key}
    static var groups:[(String,[Action])] {[
        (tr("File","Файл"),[
            Action("new","New Tab","Новая вкладка","t"),Action("window","New Window","Новое окно","n"),
            Action("private","New Private Window","Новое приватное окно","n",[.command,.shift]),
            Action("reopen","Reopen Closed Tab","Вернуть вкладку","t",[.command,.shift]),
            Action("restore","Reopen Window","Вернуть окно"),Action("close","Close Tab","Закрыть вкладку","w"),
            Action("closeWindow","Close Window","Закрыть окно","w",[.command,.shift]),
            Action("save","Save PDF…","Сохранить PDF…","s"),Action("archive","Save Web Archive…","Сохранить веб-архив…"),
            Action("print","Print…","Напечатать…","p")]),
        (tr("View","Вид"),[
            Action("address","Open Location","Ввести адрес","l"),Action("palette","Commands","Команды","k"),
            Action("find","Find","Найти","f"),Action("sidebar","Toggle Sidebar","Свернуть панель","s",[.command,.option]),
            Action("focus","Focus Mode","Режим фокуса","f",[.command,.shift]),Action("split","Split View","Разделить экран","d",[.command,.shift]),
            Action("zoomIn","Zoom In","Крупнее","="),Action("zoomOut","Zoom Out","Мельче","-"),Action("zoomReset","Actual Size","Исходный размер","0"),
            Action("full","Full Screen","На весь экран","f",[.command,.control])]),
        (tr("Go","Переход"),[
            Action("back","Back","Назад","["),Action("forward","Forward","Вперёд","]"),Action("reload","Reload","Обновить","r"),
            Action("hardReload","Reload from Origin","Обновить без кеша","r",[.command,.shift]),Action("home","Home","Домой","h",[.command,.shift]),
            Action("next","Next Tab","Следующая вкладка","]",[.command,.shift]),Action("previous","Previous Tab","Предыдущая вкладка","[",[.command,.shift]),
            Action("workspace","Create Workspace…","Создать пространство…"),Action("merge","Merge Windows","Объединить окна")]),
        (tr("Library","Библиотека"),[
            Action("bookmark","Toggle Bookmark","Закладка","d"),Action("library","Bookmarks","Закладки","b",[.command,.shift]),
            Action("history","History","История","y"),Action("downloads","Downloads","Загрузки","j"),
            Action("readingList","Add to Reading List","Прочитать позже"),Action("reading","Reading List","Для чтения"),
            Action("group","Save Tab Group…","Сохранить группу…"),Action("groups","Tab Groups","Группы вкладок"),
            Action("data","Website Data","Данные сайтов"),Action("clear","Clear Browsing Data…","Очистить данные…")]),
        (tr("Develop","Разработка"),[
            Action("inspect","Web Inspector","Веб-инспектор","i",[.command,.option]),Action("source","Page Source","Код страницы","u",[.command,.option]),
            Action("certificate","Certificate","Сертификат"),Action("capture","Capture Page…","Снимок страницы…"),
            Action("copy","Copy URL","Скопировать адрес","c",[.command,.shift]),Action("copyTitle","Copy Title and URL","Скопировать заголовок и адрес"),
            Action("localhost","Open Localhost…","Открыть localhost…"),Action("color","Pick Screen Color","Взять цвет с экрана"),
            Action("resources","Resources","Ресурсы"),Action("integrations","ORVA Apps","Приложения ORVA")])
    ]}
}
extension OrbitApp {
    func menus(){
        let bar=NSMenu()
        func sub(_ name:String)->NSMenu {let root=bar.addItem(withTitle:name,action:nil,keyEquivalent:"");let m=NSMenu(title:name);root.submenu=m;return m}
        func add(_ m:NSMenu,_ a:Action){
            let item=m.addItem(withTitle:a.title,action:#selector(dispatch(_:)),keyEquivalent:a.effective)
            item.keyEquivalentModifierMask=a.flags;item.representedObject=a.id;item.target=self
        }
        let main=sub("Nula")
        main.addItem(withTitle:tr("About Nula","О Nula"),action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        add(main,Action("settings","Settings…","Настройки…",","))
        main.addItem(.separator())
        main.addItem(withTitle:tr("Hide Nula","Скрыть Nula"),action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        main.addItem(withTitle:tr("Quit Nula","Завершить Nula"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        for (i,group) in Action.groups.enumerated(){
            let m=sub(group.0)
            for action in group.1 {add(m,action)}
            if i==0 {
                let edit=sub(tr("Edit","Правка"))
                for (name,sel,key) in [(tr("Undo","Отменить"),"undo:","z"),(tr("Redo","Повторить"),"redo:","Z"),(tr("Cut","Вырезать"),"cut:","x"),(tr("Copy","Скопировать"),"copy:","c"),(tr("Paste","Вставить"),"paste:","v"),(tr("Select All","Выделить всё"),"selectAll:","a")]{
                    edit.addItem(withTitle:name,action:Selector(sel),keyEquivalent:key)
                }
            }
        }
        let m=sub(tr("Window","Окно")); NSApp.windowsMenu=m
        m.addItem(withTitle:tr("Minimize","Свернуть"),action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        for i in 1...9{
            add(m,Action("tab\(i)","Tab \(i)","Вкладка \(i)","\(i)"))
            add(m,Action("space\(i)","Workspace \(i)","Пространство \(i)","\(i)",[.command,.option]))
        }
        NSApp.mainMenu=bar
    }
    @objc func dispatch(_ item:NSMenuItem){if let id=item.representedObject as? String {performCommand(id)}}
    func performCommand(_ id:String){
        if id=="window" {create(false);return}
        if id=="private" {create(true);return}
        if id=="restore" {restoreClosed();return}
        if ["close","closeWindow"].contains(id),NSApp.keyWindow === prefs,let prefs{prefs.close();return}
        if hosts.isEmpty {create(false)}
        guard let b=front else{return}
        if id.hasPrefix("tab"),let i=Int(id.dropFirst(3)),b.space.tabs.indices.contains(i-1){b.select(b.space.tabs[i-1].id);return}
        if id.hasPrefix("space"),let i=Int(id.dropFirst(5)),b.spaces.indices.contains(i-1){b.switchSpace(b.spaces[i-1].id);return}
        switch id{
        case "full":b.window?.toggleFullScreen(nil)
        case "closeWindow":b.window?.performClose(nil)
        case "close" where b.palette: b.palette = false
        case "close" where b.preview != nil: b.preview = nil
        case "address":
            b.preview = nil
            if b.space.layout != .focus { b.palette = false }
            b.focusAddress()
        case "new":
            b.preview = nil
            b.palette = false
            b.newTab()
            let selected = b.tab.id
            // Let ChromeAddress reset the previous tab's draft before requesting focus.
            DispatchQueue.main.async { [weak b] in
                guard let b, b.tab.id == selected, !b.palette, b.preview == nil else { return }
                b.focusAddress()
            }
        case "palette":b.palette.toggle()
        case "copyTitle":if !b.tab.url.isEmpty {copyText(b.tab.name+"\n"+b.tab.url)}
        case "workspace":if let n=prompt(tr("Workspace name","Название пространства")){b.addSpace(n,profileID:b.profile.id)}
        case "merge":
            guard !b.isPrivate else{return}
            for other in browsers where other !== b && !other.isPrivate && !other.downloads.busy && !other.pages.values.contains(where:{$0.dirty}){
                b.session.spaces += other.spaces
                let id=other.id;other.window?.close();normal.state.closed.removeAll{$0.id==id}
            }
        case "localhost":if let s=prompt(tr("Local URL","Локальный адрес"),value:"localhost:3000"),let u=b.searchURL(s),["localhost","127.0.0.1","::1"].contains(u.host ?? ""){b.newTab(u.absoluteString)}
        case "color":NSColorSampler().show{color in if let c=color?.usingColorSpace(.sRGB){let hex=String(format:"#%02X%02X%02X",Int(c.redComponent*255),Int(c.greenComponent*255),Int(c.blueComponent*255));Task{@MainActor in copyText(hex)}}}
        default:b.run(id)
        }
    }
}
