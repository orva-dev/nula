import Foundation

func safeURL(_ text:String) -> URL? {
    guard text.utf8.count <= 65536, !text.contains("\\"), text.rangeOfCharacter(from:.controlCharacters) == nil,
          let u = URL(string:text), ["http","https"].contains(u.scheme?.lowercased() ?? ""),
          let h = u.host, !h.isEmpty, !h.contains("%"), !h.contains(" "),
          u.user == nil, u.password == nil, (1...65535).contains(u.port ?? 80) else{return nil}
    return u
}
enum Address {
    static func resolve(_ raw:String, profile:Profile)->URL? {
        let s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !s.isEmpty,s.utf8.count <= 32768, !s.contains("\\") else{return nil}
        let parts = s.split(separator:" ",maxSplits:1)
        if parts.count == 2,let template=profile.keywords[String(parts[0]).lowercased()] {return query(String(parts[1]),template)}
        if s.lowercased().hasPrefix("http://") || s.lowercased().hasPrefix("https://"){return safeURL(s)}
        let host = String(s.prefix(while:{!"/?#".contains($0)}))
        let local = host.range(of:#"^(localhost|127(?:\.[0-9]+){3}|\[::1\]|0\.0\.0\.0)(:\d+)?$"#,options:[.regularExpression,.caseInsensitive]) != nil
        if local {return safeURL("http://"+s)}
        if s.range(of:#"^[a-zA-Z][a-zA-Z0-9+.-]*:"# ,options:.regularExpression) != nil && host.range(of:#"^[\w.-]+\.\w+:\d+$"#,options:.regularExpression) == nil {return nil}
        if !host.contains(" "), (host.contains(".") || host.hasPrefix("[")) && !host.hasPrefix(".") {
            return safeURL("https://"+s)
        }
        return query(s,profile.search)
    }
    static func query(_ s:String,_ template:String)->URL? {
        guard template.contains("%s"), template.hasPrefix("https://"),let escaped = s.addingPercentEncoding(withAllowedCharacters:.alphanumerics), let url=safeURL(template.replacingOccurrences(of:"%s",with:escaped)), url.host == safeURL(template.replacingOccurrences(of:"%s",with:"orbit-test"))?.host else{return nil}
        return url
    }
}
// Small arithmetic grammar. No expression evaluation or code execution.
struct Calculator {
    private var chars:ArraySlice<Character>
    init(_ text:String){chars=ArraySlice(text.filter{!$0.isWhitespace})}
    mutating func result()->String? {
        guard chars.count < 128,chars.contains(where:{"+-*/".contains($0)}), let v=sum(),chars.isEmpty,v.isFinite else{return nil}
        return String(format:"%.12g",v)
    }
    mutating func sum()->Double? {
        guard var x=product() else{return nil}
        while let c=chars.first, c=="+" || c=="-" {chars=chars.dropFirst();guard let y=product() else{return nil};x += c=="+" ? y : -y};return x
    }
    mutating func product()->Double? {
        guard var x=number() else{return nil}
        while let c=chars.first, c=="*" || c=="/" {chars=chars.dropFirst();guard let y=number() else{return nil};x = c=="*" ? x*y : x/y};return x
    }
    mutating func number()->Double? {
        if chars.first=="(" {chars=chars.dropFirst();guard let x=sum(),chars.first==")" else{return nil};chars=chars.dropFirst();return x}
        let sign:Double = chars.first=="-" ? -1:1
        if sign<0 {chars=chars.dropFirst()}
        let p=chars.prefix{$0.isNumber || $0=="."};chars=chars.dropFirst(p.count)
        return Double(String(p)).map{$0*sign}
    }
}
