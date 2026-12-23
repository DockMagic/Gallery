import SwiftUI
import DockMagicKit
import Combine

let calendar = Calendar(identifier: .gregorian)
struct Day: Codable, Equatable {
    var y:Int, m:Int, d:Int
    init(_ date:Date = Date()){
        y = calendar.component(.year, from:date)
        m = calendar.component(.month, from:date)
        d = calendar.component(.day, from:date)
    }
    var date: Date { calendar.date(from:DateComponents(year:y,month:m,day:d)) ?? Date.distantPast }
    func age(_ now:Date)->Int { calendar.dateComponents([.day],from:date,to:calendar.startOfDay(for:now)).day ?? 0 }
}
func cents(_ input:String, decimal:String = Locale.current.decimalSeparator ?? ".")->Int? {
    let s = input.trimmingCharacters(in:.whitespacesAndNewlines)
    guard !s.isEmpty, s.count <= 32 else {return nil}
    let sep = decimal == "," && (s.contains(",") || (s.contains(".") && (s.components(separatedBy:".").last?.count ?? 0)==3)) ? "," : "."
    let parts = s.components(separatedBy:sep)
    guard parts.count <= 2 else {return nil}
    let groups = parts[0].components(separatedBy:sep == "," ? "." : ",")
    if groups.count > 1 && (!(1...3).contains(groups[0].count) || groups.dropFirst().contains(where:{$0.count != 3})){return nil}
    let digits = groups.joined()
    let fraction = parts.count == 2 ? parts[1] : ""
    guard !(digits+fraction).isEmpty, (digits+fraction).utf8.allSatisfy({48...57 ~= $0}), fraction.count <= 2,
          let n = Int(digits + fraction + String(repeating:"0",count:2-fraction.count)), n <= 99_999_999_999_999 else {return nil}
    return n
}
func money(_ n:Int)->String {
    let whole = String(abs(n/100))
    let frac = abs(n%100)
    return (n < 0 ? "−":"") + whole + (frac == 0 ? "" : String(format:".%02d",frac))
}
struct Piece: Codable, Identifiable {
    var id = UUID()
    var name:String, kind:Int, bought:Day, price:Int, repair:Int, resale:Int, goal:Int
    var uses = 0
    var last:Day?
    var net:Int {price + repair - resale}
    var progress: Double {
        Double(uses) / Double(max(1, uses + remaining))
    }
    var rate:Double? {uses > 0 ? Double(net)/Double(uses) : nil}
    var value:String {rate.map{money(Int($0.rounded()))} ?? "Unworn"}
    var remaining:Int {max(0,max(0,net)/goal + 1 - uses)}
    func stale(_ now:Date)->Bool {(last ?? bought).age(now) >= 90}
    var valid:Bool {
        !name.isEmpty && (0...2).contains(kind) && goal > 0 &&
        [price,repair,resale,goal].allSatisfy{(0...99_999_999_999_999).contains($0)} &&
        (0...1_000_000_000).contains(uses) && (1...9999).contains(bought.y) && (1...12).contains(bought.m) && (1...31).contains(bought.d) && Day(bought.date) == bought
    }
}
struct Draft:Codable {
    var id:UUID?
    var name="", kind=0, bought=Day(), price="", repair="", resale="", goal="1"
    init(){}
    init(_ p:Piece){
        id=p.id; name=p.name; kind=p.kind; bought=p.bought
        price=money(p.price); repair=money(p.repair); resale=money(p.resale); goal=money(p.goal)
    }
    func inputError(_ old: Piece?) -> String? {
        if !name.isEmpty && name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter a name with more than spaces."
        }
        for (field, value) in [("Price", price), ("Repairs", repair), ("Resale", resale)] {
            if !value.isEmpty && cents(value) == nil {
                return field + " needs a nonnegative amount with up to two decimal places."
            }
        }
        if (cents(goal) ?? 0) <= 0 { return "Enter a target greater than zero." }
        if bought.date > (old?.last?.date ?? Date()) { return "Choose a purchase date no later than the last wear or today." }
        return nil
    }
    func piece(_ old:Piece? = nil)->Piece? {
        guard let a=cents(price), let b=cents(repair.isEmpty ? "0":repair), let c=cents(resale.isEmpty ? "0":resale), let g=cents(goal), bought.date <= Date(), bought.date <= (old?.last?.date ?? Date()), id == old?.id else {return nil}
        let p=Piece(id:id ?? UUID(),name:name.trimmingCharacters(in:.whitespacesAndNewlines),kind:kind,bought:bought,price:a,repair:b,resale:c,goal:g,uses:old?.uses ?? 0,last:old?.last)
        return p.valid ? p:nil
    }
}
struct UndoWear:Codable {var id:UUID, index:Int, last:Day?}
struct Book:Codable {
    var version:Int? = 1
    var items:[Piece]=[]
    var draft:Draft?
    var undo:UndoWear?
    mutating func wear(_ id:UUID, now:Date = Date()){
        guard let i=items.firstIndex(where:{$0.id == id}),items[i].uses < 1_000_000_000 else{return}
        var p=items.remove(at:i)
        undo=UndoWear(id:id,index:i,last:p.last)
        p.uses += 1; p.last=Day(now); items.insert(p,at:0)
    }
    mutating func reverse(){
        guard let u=undo, items.first?.id == u.id, items[0].uses > 0 else{return}
        var p=items.removeFirst(); p.uses -= 1; p.last=u.last
        items.insert(p,at:min(items.count,max(0,u.index))); undo=nil
    }
    func ranked(_ best:Bool)->Piece? {
        items.filter{$0.uses>0}.min{ best ? ($0.rate ?? 0)<($1.rate ?? 0) : ($0.rate ?? 0)>($1.rate ?? 0)}
    }
    func encoded()->String? {
        guard let data=try? JSONEncoder().encode(self),data.count<480000 else{return nil}
        return String(data:data,encoding:.utf8)
    }
    static func read(_ raw:String)->Book? {
        let data=Data(raw.utf8)
        let decoder=JSONDecoder()
        let legacy=try? decoder.decode([Piece].self,from:data)
        guard let b=(try? decoder.decode(Book.self,from:data)) ?? legacy.map({Book(items:$0)}),
              (b.version ?? 1)==1, b.items.allSatisfy({$0.valid}), Set(b.items.map(\.id)).count==b.items.count else{return nil}
        return b
    }
}
final class Closet:ObservableObject {
    static let shared=Closet()
    @Published var book=Book()
    @Published var failed=false
    @Published var warning=false
    let key="wear-worth.book"
    var listener:AnyCancellable?
    init(){
        load()
        listener=DM.tileActions.receive(on:DispatchQueue.main).sink{ [weak self] event in
            guard event.widget=="wear-worth",event.action=="wear",let id=self?.book.items.first?.id else{return}
            self?.logUse(id)
        }
    }
    @Published var loading=true
    var pending:String?
    var writing=false
    @Published private(set) var pulses: [UUID: UUID] = [:]
    @Published private(set) var tilePulse: UUID?
    func logUse(_ id: UUID) {
        guard let prior = book.items.first(where: { $0.id == id }) else { return }
        change { $0.wear(id) }
        guard book.items.first?.id == id, book.items.first?.uses == prior.uses + 1 else { return }
        let event = UUID()
        pulses[id] = event
        tilePulse = event
    }
    func load(){
        loading=true
        Task { @MainActor in
            defer {loading=false}
            do {
                if let raw=try await DM.storageGet(key) {
                    guard let saved=Book.read(raw) else{failed=true;return}
                    book=saved
                }
                failed=false
            } catch {failed=true}
        }
    }
    func change(_ action:(inout Book)->Void){
        guard !failed && !loading else{return}
        var next=book; action(&next)
        guard let raw=next.encoded() else{warning=true;return}
        book=next; pending=raw; flush()
    }
    func flush(){
        guard !writing else{return}
        writing=true
        Task { @MainActor in
            defer {writing=false}
            while let raw=pending {
                pending=nil
                do {try await DM.storageSet(key,raw);warning=false}
                catch {if pending==nil {pending=raw;warning=true;return}}
            }
        }
    }
}
