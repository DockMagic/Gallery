import SwiftUI
import CoreImage
import DockMagicKit

enum Kind:String,Codable,CaseIterable {
    case link="Link", wifi="Wi-Fi", contact="Contact"
    var icon:String { switch self { case .link:"link"; case .wifi:"wifi"; case .contact:"person.fill" } }
}
enum Ink:String,Codable,CaseIterable {
    case blue="Navy", green="Pine", red="Claret", violet="Plum", black="Black"
    var color:Color {
        switch self {
        case .blue: Color(red:0.08,green:0.19,blue:0.32)
        case .green: Color(red:0.03,green:0.28,blue:0.22)
        case .red: Color(red:0.49,green:0.1,blue:0.12)
        case .violet: Color(red:0.3,green:0.13,blue:0.34)
        case .black: Color.black
        }
    }
}
struct Issue: Codable,Equatable,Identifiable {
    var id=UUID()
    var kind=Kind.link
    var ink=Ink.blue
    var first="", second="", third=""
    var open=false
    var title:String { first.trimmingCharacters(in:.whitespacesAndNewlines) }
    func escape(_ s:String,_ special:String)->String {
        s.map { special.contains($0) ? "\\"+String($0) : String($0) }.joined()
    }
    var payload:String? {
        guard !title.isEmpty, ![first,second,third].contains(where:{$0.contains(where:{$0.isNewline})}) else{return nil}
        switch kind {
        case .link:
            let url=title.contains("://") ? title : "https://"+title
            guard let parts=URLComponents(string:url), ["http","https"].contains(parts.scheme?.lowercased() ?? ""),
                let host=parts.host,!host.isEmpty,!host.contains(where:{$0.isWhitespace}), parts.user==nil else{return nil}
            return parts.url?.absoluteString
        case .wifi:
            guard first.utf8.count<=32, open || !second.isEmpty else{return nil}
            let chars="\\;,:\""
            let prefix="WIFI:T:"+(open ? "nopass":"WPA")+";S:"+escape(first,chars)+";"
            return prefix+(open ? "" : "P:"+escape(second,chars)+";")+";"
        case .contact:
            guard !second.isEmpty || !third.isEmpty else{return nil}
            let chars="\\;,", name=escape(title,chars)
            var lines=["BEGIN:VCARD","VERSION:3.0","N:"+name+";;;;","FN:"+name]
            if !second.isEmpty {lines.append("TEL:"+escape(second,chars))}
            if !third.isEmpty {lines.append("EMAIL:"+escape(third,chars))}
            return (lines+["END:VCARD"]).joined(separator:"\r\n")
        }
    }
    var printable:Bool { (payload?.utf8.count ?? 501)<=500 }
}
struct Book:Codable {
    var draft=Issue()
    var items=[Issue]()
    var pin:UUID?
    var pinned:Issue? { items.first{$0.id==pin} }
    mutating func add(){
        guard draft.printable else{return}
        var issue=draft
        if issue.open {issue.second=""}
        if let same=items.first(where:{$0.payload==issue.payload && $0.ink==issue.ink}) {
            issue=same
        } else { issue.id=UUID() }
        items.removeAll{$0.id==issue.id}
        items.insert(issue,at:0)
        if pin==nil && items.count==1 {pin=issue.id}
        if items.count>12 {items.remove(at:items.last!.id==pin ? 11 : 12)}
        draft=Issue(kind:issue.kind,ink:issue.ink)
    }
    mutating func remove(_ item:Issue){
        items.removeAll{$0.id==item.id}
        if pin==item.id {pin=nil}
    }
    var encoded:String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func read(_ s:String)throws->Book {try JSONDecoder().decode(Book.self,from:Data(s.utf8))}
}
@MainActor final class Album:ObservableObject {
    static let shared=Album()
    @Published var book=Book(){didSet{save()}}
    @Published var ready=false
    @Published var error=false
    private var writing=false
    init(){Task{await restore()}}
    func restore() async {
        error=false
        do {
            if let value=try await DM.storageGet("album"){book=try Book.read(value)}
            ready=true
        } catch {self.error=true}
    }
    func save(){
        guard ready,!writing else{return}
        writing=true
        Task {
            defer{writing=false}
            do {
                while true {
                    let value=book.encoded
                    try await DM.storageSet("album",value)
                    error=false
                    if book.encoded==value {break}
                }
            } catch {self.error=true}
        }
    }
}

struct Matrix {
    static let context=CIContext(options:[.useSoftwareRenderer:true])
    let n:Int
    let dots:[UInt8]
    init?(_ issue:Issue){
        guard issue.printable, let payload=issue.payload,let f=CIFilter(name:"CIQRCodeGenerator") else{return nil}
        f.setValue(Data(payload.utf8),forKey:"inputMessage")
        f.setValue("M",forKey:"inputCorrectionLevel")
        guard let out=f.outputImage else{return nil}
        let w=Int(out.extent.width)
        var bytes=[UInt8](repeating:255,count:w*w*4)
        Self.context.render(out,toBitmap:&bytes,rowBytes:w*4,bounds:out.extent,format:.RGBA8,colorSpace:CGColorSpaceCreateDeviceRGB())
        n=w
        dots=stride(from:0,to:bytes.count,by:4).map{bytes[$0]}
    }
}

@MainActor
enum PrintCache {
    private static var recent:[UUID:Matrix]=[:]
    static func matrix(_ issue:Issue)->Matrix? {
        if let m=recent[issue.id] {return m}
        if recent.count>=12 {recent.removeAll()}
        let m=Matrix(issue)
        recent[issue.id]=m
        return m
    }
}
