import SwiftUI
import DockMagicKit

struct Mineral: Identifiable, Equatable {
    let id:String, low:Double, high:Double, streak:String, shine:String, color:Int
    init(_ name:String,_ a:Double,_ b:Double,_ s:String,_ l:String,_ c:Int){
        id=name; low=a; high=b; streak=s; shine=l; color=c
    }
    var hardness:String { low.formatted(.number.locale(Locale(identifier:"en_US"))) + (low == high ? "" : "–"+high.formatted(.number.locale(Locale(identifier:"en_US")))) }
    static let all:[Mineral] = [
        .init("Talc",1,1,"White","Pearly",0xa4c8ae),
        .init("Graphite",1,2,"Gray/Black","Metallic",0x58617a),
        .init("Gypsum",2,2,"White","Glassy/Pearly",0xf1dab1),
        .init("Sulfur",1.5,2.5,"Yellow/White","Resinous",0xffce26),
        .init("Muscovite",2,2.5,"White","Glassy/Pearly",0xd7b586),
        .init("Halite",2,2.5,"White","Glassy",0xffbfae),
        .init("Galena",2.5,2.5,"Gray","Metallic",0x858fa7),
        .init("Biotite",2.5,3,"White/Gray","Glassy/Pearly",0x856552),
        .init("Copper",2.5,3,"Red","Metallic",0xd77446),
        .init("Calcite",3,3,"White","Glassy",0xf6bd70),
        .init("Barite",3,3.5,"White","Glassy/Pearly",0x99bfdb),
        .init("Dolomite",3.5,4,"White","Glassy/Pearly",0xd69587),
        .init("Malachite",3.5,4,"Green","Glassy/Silky",0x20bd82),
        .init("Azurite",3.5,4,"Blue","Glassy",0x3674dc),
        .init("Chalcopyrite",3.5,4,"Green/Black","Metallic",0xe3a82d),
        .init("Sphalerite",3.5,4,"Yellow/Brown","Resinous",0xb36939),
        .init("Fluorite",4,4,"White","Glassy",0xa579ec),
        .init("Goethite",5,5.5,"Yellow/Brown","Dull/Metallic",0xab622e),
        .init("Apatite",5,5,"White","Glassy",0x37baba),
        .init("Hematite",1.5,6.5,"Red/Brown","Metallic/Dull",0xaa5143),
        .init("Hornblende",5,6,"Gray/White","Glassy",0x477773),
        .init("Magnetite",5.5,6.5,"Black","Metallic",0x485164),
        .init("Orthoclase",6,6,"White","Glassy",0xf69679),
        .init("Plagioclase",6,6.5,"White","Glassy",0xb5cddd),
        .init("Pyrite",6,6.5,"Green/Black","Metallic",0xe9c051),
        .init("Olivine",6.5,7,"White/None","Glassy",0x9aba48),
        .init("Garnet",6.5,7.5,"White/None","Glassy",0xcf3654),
        .init("Quartz",7,7,"White/None","Glassy",0xbba5fa),
        .init("Topaz",8,8,"None","Glassy",0x62ccfb),
        .init("Corundum",9,9,"None","Glassy",0x486fe6)
    ]
}
struct Clues:Codable,Equatable {
    var finger="Any", coin="Any", nail="Any", streak="Any", shine="Any"
    var matches:[Mineral] {
        var lower=1.0, upper=10.0
        for (answer,h) in [(finger,2.5),(coin,3.0),(nail,5.5)] {
            if answer=="Yes" { upper=min(upper,h) }
            if answer=="No" { lower=max(lower,h) }
        }
        return Mineral.all.filter {
            max(lower,$0.low) <= min(upper,$0.high) &&
            (streak=="Any" || $0.streak.split(separator:"/").contains(Substring(streak))) &&
            (shine=="Any" || $0.shine.contains(shine))
        }
    }
}
let english=Locale(identifier:"en_US")
var gregorian:Calendar { var c=Calendar(identifier:.gregorian); c.locale=english; return c }
struct Find:Codable,Identifiable,Equatable {
    var id=UUID(), name:String="", note="", date=Date(), clues:Clues?
    var stone:Mineral? { Mineral.all.first{$0.id==name} }
    var label:String { "Mohs "+(stone?.hardness ?? "unknown") }
    var day:String { date.formatted(.dateTime.locale(english).month().day().year()) }
}
struct Book:Codable,Equatable {
    var finds=[Find](), clues=Clues(), draft:Find?
    var newest:Find? { finds.reversed().max{$0.date<$1.date} }
    mutating func save(){
        guard let item=draft,item.stone != nil else{return}
        finds.removeAll{$0.id==item.id}; finds.append(item); draft=nil
    }
    func encoded()->String? {
        guard let data=try? JSONEncoder().encode(self), data.count<480000 else{return nil}
        return String(data:data,encoding:.utf8)
    }
    static func read(_ raw:String)->Book? {
        let decoder=JSONDecoder(), data=Data(raw.utf8)
        if let b=try? decoder.decode(Book.self,from:data){return b}
        if let old=try? decoder.decode([Find].self,from:data){return Book(finds:old)}
        return nil
    }
}
@MainActor final class Cabinet:ObservableObject {
    static let shared=Cabinet()
    @Published var book=Book()
    @Published var status="Loading"
    private var writing=false
    private let key="scratch-kit"
    private var reading=false
    func load() async {
        guard !reading, status=="Loading" || status=="Read error" else{return}
        reading=true;defer{reading=false}
        status="Loading"
        do {
            if let raw=try await DM.storageGet(key){
                guard let b=Book.read(raw) else{status="Read error";return}
                book=b
            }
            status="Ready"
        } catch {status="Read error"}
    }
    func update(_ b:Book){
        guard b.encoded() != nil else{status="Storage full";return}
        book=b; status="Ready"
        guard !writing else{return}
        writing=true
        Task {
            defer {writing=false}
            while true {
                let snapshot=book
                guard let value=snapshot.encoded() else{break}
                do {try await DM.storageSet(key,value)}
                catch {status="Unsaved";return}
                if snapshot==book {break}
            }
        }
    }
}
