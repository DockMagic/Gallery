import SwiftUI
import Combine
import DockMagicKit

struct Tea: Codable {
    var name: String
    var heat: Int
    var times: [Int]
    var green = false
    static let list = [
        Tea(name:"Sencha",heat:75,times:[90,30,60],green:true),
        Tea(name:"Jasmine green",heat:80,times:[120,150,180],green:true),
        Tea(name:"White peony",heat:85,times:[180,210,240],green:true),
        Tea(name:"Oolong",heat:90,times:[120,120,150]),
        Tea(name:"Assam",heat:95,times:[210,240,300]),
        Tea(name:"Rooibos",heat:100,times:[300,360,420])
    ]
    static func clock(_ seconds:Int)->String { String(format:"%d:%02d",seconds/60,seconds%60) }
    static func parse(_ s:String)->Int? {
        let a=s.split(separator:":",omittingEmptySubsequences:false)
        guard a.count==2,a[0].count<=2,a[1].count==2,
              s.allSatisfy({$0==":" || ($0.isASCII && $0.isNumber)}),
              let m=Int(a[0]),let t=Int(a[1]),t<60,(5...3599).contains(m*60+t) else{return nil}
        return m*60+t
    }
}
struct Brew: Codable {
    var custom:[Tea]=[]
    var index=0
    var round=0
    var end:Date?
    var alerts=true
    var editing=false
    var draft=["","85","2:00","2:30","3:00"]
    var teas:[Tea]{Tea.list+custom}
    var tea:Tea{teas[index]}
    var duration:Int{tea.times[round]}
    var recipe:Tea? {
        let name=draft[0].trimmingCharacters(in:.whitespacesAndNewlines)
        let times=draft.dropFirst(2).compactMap(Tea.parse)
        guard !name.isEmpty,let heat=Int(draft[1]),(1...100).contains(heat), times.count==3 else{return nil}
        return Tea(name:name,heat:heat,times:times,green:heat<=80)
    }
    func left(_ now:Date)->Int {end.map{Int(ceil(min(Double(duration),max(0,$0.timeIntervalSince(now)))))} ?? duration}
    mutating func select(_ i:Int){index=i;round=0;end=nil}
    func encode() throws ->String {String(decoding:try JSONEncoder().encode(self),as:UTF8.self)}
    static func decode(_ s:String)throws->Brew {
        let b=try JSONDecoder().decode(Self.self,from:Data(s.utf8))
        guard b.teas.indices.contains(b.index),(0...2).contains(b.round),b.draft.count==5,
              b.custom.allSatisfy({$0.times.count==3 && $0.times.allSatisfy{(5...3599).contains($0)}})
        else {throw CocoaError(.coderReadCorrupt)}
        return b
    }
    static func sample(_ state:PreviewState?,_ example:String?)->Brew {
        var b=Brew()
        if state == .empty || state == .loading {return b}
        if example=="Custom tea" {b.editing=true}
        else {b.end=Date(timeIntervalSince1970:example=="Ready" ? 0:36)}
        return b
    }
}
final class Teapot:ObservableObject {
    static let shared=Teapot()
    @Published var brew=Brew()
    @Published var loaded=false
    @Published var error=""
    private var pending:Task<Void,Never>?
    init(){Task{await load()}}
    @MainActor func load() async {
        do {
            if let s=try await DM.storageGet("tea.v1"){brew=try Brew.decode(s)}
            loaded=true
            error=""
        } catch {self.error="Couldn’t load teas. Retry"}
    }
    @MainActor func update(_ change:(inout Brew)->Void){
        guard loaded else{return}
        let old=brew
        var b=old
        change(&b)
        brew=b
        let previous=pending
        pending=Task {
            await previous?.value
            if old.end != b.end || old.alerts != b.alerts {
                error=""
                do {
                    if old.alerts,let date=old.end,date>Date(){try await DM.cancelNotification(id:"tea.ready")}
                    if b.alerts,let date=b.end,date>Date(){
                        try await DM.scheduleNotification(id:"tea.ready",title:"\(b.tea.name) is ready",body:"Infusion \(b.round+1) • Pour now to stop steeping.",at:date)
                    }
                } catch {self.error=b.alerts ? "Alert unavailable • Watch the timer" : "Couldn’t cancel alert"}
            }
            do {try await DM.storageSet("tea.v1",b.encode())}
            catch {self.error="Couldn’t save changes"}
        }
    }
}
struct TeaSteeper:DockWidget {
    let id="tea-steeper",name="Tea Steeper",symbol="cup.and.saucer.fill"
    var tileWidth:TileWidth{.wide}
    var tileChrome:TileChrome{.fullBleed}
    var handlesGlyphTier:Bool{true}
    var popupSizing:PopupSizing{
        let s=CGSize(width:380,height:430)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState]{[.empty,.loading]}
    var previewExamples:[String]{["Ready","Custom tea"]}
    func tile(_ c:TileContext)->some View{TeaTile(c:c)}
    func popup(_ c:PopupContext)->some View{TeaPanel(c:c)}
}
