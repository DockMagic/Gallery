import Combine
import DockMagicKit
import SwiftUI

let months = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".components(separatedBy:" ")
func shift(_ m:Int, _ south:Bool)->Int { (m % 12 + (south ? 18 : 12)) % 12 }

struct Plant: Codable, Identifiable, Equatable {
    var id = UUID()
    var name:String
    var times:Set<Int>
    var kind:Int? = nil
    var marks:[String]? = nil
    static let names = ["Bush roses","Spring-flowering shrubs","Summer-flowering shrubs","Apples","Pears","Plums","Cherries","Wisteria"]
    static let tips = ["Late winter","Just after flowering","Late winter or early spring","Dormant in winter","Dormant in winter","Summer","Summer","Late winter and midsummer"]
    static let windows:[Set<Int>] = [[1],[4,5],[1,2],[11,0,1],[11,0,1],[5,6,7],[5,6,7],[1,6]]
    static func preset(_ i:Int)->Plant { Plant(name:names[i],times:windows[i],kind:i) }
    var clean:String { name.trimmingCharacters(in:.whitespacesAndNewlines) }
    var valid:Bool { !clean.isEmpty && clean.utf8.count <= 4096 && !times.isEmpty && times.allSatisfy{ (0..<12).contains($0) } }
    func season(_ month:Int,_ year:Int,_ south:Bool)->String? {
        guard (0..<12).contains(month), (1...9999).contains(year),times.contains(shift(month,south)) else {return nil}
        var start = month
        if times.count == 12 {start = 0}
        else {
            for _ in 0..<11 {
                if !times.contains(shift(start-1,south)){break}
                start -= 1
            }
        }
        return "\(south)-\(year + (start < 0 ? -1 : 0))-\(shift(start,false))"
    }
    func labels(_ south:Bool)->String {
        (0..<12).filter{times.contains(shift($0,south))}.map{months[$0]}.joined(separator:" · ")
    }
}
struct Book: Codable, Equatable {
    var plants:[Plant] = []
    var south:Bool? = nil
    var draft:Plant? = nil
    var version:Int? = 1
    var southern:Bool {south ?? false}
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 450000 else {throw CocoaError(.fileWriteOutOfSpace)}
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ s:String) throws -> Book {
        let b = try JSONDecoder().decode(Book.self,from:Data(s.utf8))
        guard (b.version ?? 0) <= 1, Set(b.plants.map(\.id)).count == b.plants.count,
              b.plants.allSatisfy({$0.valid}), b.draft?.times.allSatisfy({(0..<12).contains($0)}) ?? true else {throw CocoaError(.fileReadCorruptFile)}
        return b
    }
    mutating func put(_ p:Plant){
        guard p.valid else{return}
        var item = p
        item.name = item.clean
        if let i = plants.firstIndex(where:{$0.id == item.id}) {plants[i] = item}
        else {plants.append(item)}
        draft = nil
    }
}
struct Plan {
    var book:Book
    var month:Int
    var year:Int
    init(_ b:Book,_ date:Date,preview:Bool = false){
        book = b
        let cal = Calendar(identifier:.gregorian)
        month = preview ? 6 : cal.component(.month,from:date)-1
        year = preview ? 2026 : cal.component(.year,from:date)
    }
    func key(_ p:Plant)->String? {p.season(month,year,book.southern)}
    func done(_ p:Plant)->Bool { key(p).map{p.marks?.contains($0) == true} ?? false }
    var due:[Plant] {book.plants.filter{key($0) != nil && !done($0)}}
    var count:String {let n = due.count; return "\(n) \(n == 1 ? "job" : "jobs")"}
    func toggle(_ p:Plant)->Book {
        var b = book
        guard let k = key(p),let i = b.plants.firstIndex(where:{$0.id == p.id}) else{return b}
        let marks = p.marks ?? []
        b.plants[i].marks = done(p) ? marks.filter{$0 != k} : Array((marks + [k]).suffix(48))
        return b
    }
}
enum Phase { case ready, loading, failed }
@MainActor final class Garden:ObservableObject {
    static let shared = Garden()
    @Published var book = Book()
    @Published var phase = Phase.loading
    @Published var date = Date()
    @Published private(set) var cuts:[UUID] = []
    func tick(_ p:Plant, in plan:Plan, reduced:Bool) {
        let undo = plan.done(p)
        change(plan.toggle(p))
        guard !undo, !reduced, book != plan.book else{return}
        cuts.append(p.id)
        guard cuts.count == 1 else{return}
        Task {
            while !cuts.isEmpty {
                try? await Task.sleep(for:.seconds(SnipMotion.duration))
                cuts.removeFirst()
            }
        }
    }
    @Published var warning = ""
    private var observers = Set<AnyCancellable>()
    private var writing = false
    private var pending:String?
    init(){
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, NSApplication.didBecomeActiveNotification] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main).sink{[weak self] _ in self?.date = Date()}.store(in:&observers)
        }
    }
    private var reading = false
    func load() async {
        guard !reading else{return}
        reading = true
        defer { reading = false }
        do {
            let raw = try await DM.storageGet("snip.book")
            if let raw { book = try Book.read(raw) }
            phase = .ready
            date = Date()
        } catch {phase = .failed}
    }
    func change(_ b:Book){
        guard phase == .ready else{return}
        do {pending = try b.encoded()} catch {warning = "Storage full. Shorten the entry or remove a plant.";return}
        book = b
        warning = ""
        flush()
    }
    func flush(){
        guard !writing else{return}
        writing = true
        Task {
            defer {writing = false}
            while let next = pending {
                pending = nil
                do {try await DM.storageSet("snip.book",next);warning = ""}
                catch {pending = pending ?? next;warning = "Changes unsaved. Click to retry.";break}
            }
        }
    }
    func display(_ preview:Bool,_ state:PreviewState?,_ example:String?)->(Plan,Phase){
        if !preview {return (Plan(book,date),phase)}
        var b = Book()
        if state != .empty && state != .failed && state != .loading {
            b.plants = [5,7,0,3,1].map(Plant.preset)
            if example == "All tracks" || example == "Snip" {
                b.plants += [2,4,6].map(Plant.preset)
                b.plants.append(Plant(name:"Lavender",times:[6,7]))
                b = Plan(b,date,preview:true).toggle(b.plants[0])
            }
            if example == "Edit months" {b.draft = b.plants.first}
        }
        return (Plan(b,date,preview:true),state == .failed ? .failed : state == .loading ? .loading : .ready)
    }
}
