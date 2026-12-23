import Foundation
import Combine
import DockMagicKit

// All mass in hundredths of a gram, price in cents.
func amount(_ raw:String)->Int? {
    let s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
    guard s.count <= 16, s.allSatisfy({"0123456789.,".contains($0)}) else {return nil}
    let parts = s.split(omittingEmptySubsequences:false,whereSeparator:{$0=="." || $0==","})
    guard parts.count <= 2, let first=parts.first, let whole=Int(first), whole<=1000000 else{return nil}
    let f = parts.count==2 ? String(parts[1]) : ""
    guard f.count<=2,let cents=Int((f+"00").prefix(2)),whole*100+cents<=100000000 else{return nil}
    return whole*100+cents
}
func num(_ x:Int)->String {
    let s=String(format:"%.2f",Double(x)/100)
    return s.hasSuffix(".00") ? String(s.dropLast(3)) : s.hasSuffix("0") ? String(s.dropLast()) : s
}
enum Resin:String,Codable,CaseIterable {
    case PLA,PETG,ABS
    var density:Double {switch self {case .PLA:return 1.24;case .PETG:return 1.27;case .ABS:return 1.04}}
}
struct Job:Codable,Identifiable {
    var id=UUID(); var grams:Int; var date=Date(); var archived:Bool?
}
struct Reel:Codable,Identifiable {
    var id=UUID(); var material:Resin, name:String, hue:Int, tare:Int, left:Int, capacity:Int, price:Int
    var jobs:[Job]?=[]
    var rotation:Int?
    var remaining:String {
        left>0 && left<100 ? "<1":String((left+50)/100)
    }
    var valid:Bool {
        let list=jobs ?? []
        return !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && name.utf8.count<=256 && (0..<10).contains(hue) &&
        (1...100000000).contains(capacity) && (0...capacity).contains(left) && (0...100000000).contains(price) &&
        (0...(100000000-left)).contains(tare) && Set(list.map(\.id)).count==list.count &&
        list.allSatisfy{(1...100000000).contains($0.grams) && abs($0.date.timeIntervalSince1970)<1e11}
    }
    var title:String {"\(name) · \(material.rawValue)"}
    var metres:Double {Double(left)/100/(Double.pi*0.875*0.875*material.density)}
    func cost(_ g:Int)->String {
        guard capacity>0,(0...100000000).contains(g) else{return "—"}
        let cents=(Int64(price)*Int64(g)+Int64(capacity/2))/Int64(capacity)
        return String(format:"$%.2f",Double(cents)/100)
    }
    func fits(_ g:Int)->Bool {g>0 && g<=left-1000}
    mutating func change(_ g:Int,id:UUID?=nil,now:Date=Date())->Bool {
        guard (0...100000000).contains(g) else{return false}
        var list=jobs ?? []
        if let id {
            guard let i=list.firstIndex(where:{$0.id==id}) else{return false}
            let next=list[i].archived==true ? left:left+list[i].grams-g
            guard (0...capacity).contains(next),next+tare<=100000000 else{return false}
            if g==0 {list.remove(at:i)} else {list[i].grams=g}
            left=next
        } else {
            guard g>0,g<=left else{return false}
            list.insert(Job(grams:g,date:now),at:0)
            left-=g
            rotation=(rotation ?? 0) &+ 1
        }
        jobs=list
        return true
    }
}
struct Draft:Codable {
    var reel=Reel(material:.PLA,name:"",hue:0,tare:0,left:0,capacity:100000,price:0)
    var empty="",gross="",weight="1000",price=""
    var job:UUID?, usage=""
    init(_ r:Reel?=nil){
        if let r {
            reel=r
            reel.jobs=nil
            empty=num(r.tare)
            gross=num(r.tare+r.left)
            weight=num(r.capacity)
            price=String(format:"%.2f",Double(r.price)/100)
        }
    }
    var result:Reel? {
        guard let a=amount(empty),let b=amount(gross),let c=amount(weight),let p=amount(price) else{return nil}
        var r=reel
        r.tare=a;r.left=b-a;r.capacity=c;r.price=p
        r.name=r.name.trimmingCharacters(in:.whitespacesAndNewlines)
        return r.valid ? r:nil
    }
}
struct Shelf:Codable {
    var reels:[Reel]=[]; var loaded:UUID?,need:String?,draft:Draft?,version:Int?=1
    var current:Reel? {reels.first{$0.id==loaded && $0.left>0}}
    mutating func put(_ r:Reel){
        if let i=reels.firstIndex(where:{$0.id==r.id}) {
            var next=r
            if r.jobs==nil {
                next.jobs=(reels[i].jobs ?? []).map { job in
                    var j=job
                    if r.left != reels[i].left || r.capacity != reels[i].capacity {j.archived=true}
                    return j
                }
            }
            reels[i]=next
        }
        else {reels.append(r);if current==nil && r.left>0 {loaded=r.id}}
        if current==nil {loaded=nil}
        draft=nil
    }
    enum Problem:Error {case invalid}
    func encode() throws ->String {
        let data=try JSONEncoder().encode(self)
        guard data.count<490000 else{throw Problem.invalid}
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ s:String)throws->Self {
        let data=Data(s.utf8)
        let d=JSONDecoder()
        var value:Self
        if let old=try? d.decode([Reel].self,from:data) {value=Shelf(reels:old,loaded:old.first(where:{$0.left>0})?.id)}
        else {value=try d.decode(Self.self,from:data)}
        guard (value.version ?? 1)==1,value.reels.allSatisfy({$0.valid}),Set(value.reels.map(\.id)).count==value.reels.count,
              (0..<10).contains(value.draft?.reel.hue ?? 0) else{throw Problem.invalid}
        if var draft=value.draft {
            draft.reel=value.reels.first{$0.id==draft.reel.id}.map { old in
                var copy=old;copy.jobs=nil
                copy.material=draft.reel.material;copy.name=draft.reel.name;copy.hue=draft.reel.hue
                return copy
            } ?? Reel(id:draft.reel.id,material:draft.reel.material,name:draft.reel.name,hue:draft.reel.hue,tare:0,left:0,capacity:100000,price:0)
            value.draft=draft
        }
        return value
    }
}
final class Store:ObservableObject {
    static let shared=Store()
    @Published var shelf=Shelf()
    @Published var status="Loading"
    private var saving=false
    private var pending:String?
    init(){Task {await load()}}
    @MainActor func load() async {
        status="Loading"
        do {
            if let s=try await DM.storageGet("spoolShelf"){shelf=try Shelf.read(s)}
            status=""
        } catch {status="Read error"}
    }
    func update(_ edit:(inout Shelf)->Void){
        guard status.isEmpty else{return}
        var next=shelf
        edit(&next)
        guard let data=try? next.encode() else{status="Shelf full";return}
        shelf=next
        pending=data
        save()
    }
    func save(){
        guard !saving else{return}
        saving=true
        Task { @MainActor in
            defer {saving=false}
            while let s=pending {
                pending=nil
                do {try await DM.storageSet("spoolShelf",s)}
                catch {pending=pending ?? s;status="Save error";return}
            }
            if status=="Save error" {status=""}
        }
    }
}
