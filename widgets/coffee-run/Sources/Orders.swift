import SwiftUI
import DockMagicKit
import Combine

func clean(_ s:String) -> String { s.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ") }

struct Drink: Codable, Hashable {
    var kind = ""
    var size = "Medium"
    var milk = "Whole"
    var sugar = 0
    var normalized: Drink { Drink(kind:clean(kind), size:clean(size), milk:clean(milk), sugar:sugar) }
    var valid: Bool { [kind,size,milk].allSatisfy { !clean($0).isEmpty && $0.utf8.count <= 120 } && (0...20).contains(sugar) }
    var details:String { "\(milk) · " + (sugar == 0 ? "No sugar" : "\(sugar) sugar") }
    var key:[String] { [kind,size,milk,String(sugar)].map { clean($0).lowercased() } }
}
struct Person: Codable, Equatable, Identifiable {
    var id = UUID()
    /// The picker's value: nobody may be chosen yet.
    var choice:UUID? { id }
    var name:String
    var usual:Drink
    var count:Int? = nil
    var today:Drink?
    var turns:Int { count ?? 0 }
}
struct Draft: Codable {
    var editing:UUID?
    var once = false
    var name = ""
    var drink = Drink()
}
struct Price: Codable {
    var key:[String]
    var text:String
}
struct DrinkGroup:Identifiable {
    var drink:Drink
    var names:[String]
    var price:String
    var id:[String] { drink.key }
    var line:String { "\(names.count) × \(drink.size) \(drink.kind) · \(drink.details)" }
    var share:Int? { cents(price) }
}
func cents(_ raw:String, locale:Locale = .current) -> Int? {
    let s = clean(raw)
    let sep = locale.decimalSeparator ?? "."
    let grouping = locale.groupingSeparator ?? ","
    let parts = s.components(separatedBy:sep)
    guard parts.count <= 2, s.utf8.count <= 18 else { return nil }
    let chunks = parts[0].components(separatedBy:clean(grouping).isEmpty ? " " : grouping)
    if chunks.count > 1 && (!(1...3).contains(chunks[0].count) || !chunks.dropFirst().allSatisfy({$0.count == 3})) { return nil }
    let digits = chunks.joined()
    let fraction = parts.count == 2 ? parts[1] : "00"
    guard (1...2).contains(fraction.count), (digits+fraction).allSatisfy({$0.isASCII && $0.isNumber}),
          let n = Int(digits), n <= 999999999, let f = Int(fraction) else { return nil }
    return n*100 + f*(fraction.count == 1 ? 10 : 1)
}
func money(_ n:Int) -> String { (Double(n)/100).formatted(.number.precision(.fractionLength(2))) }

struct Run: Codable {
    var people:[Person] = []
    var prices:[Price]?
    var draft:Draft?
    var runner:UUID?
    var finished:Date?
    var version:Int? = 1
    var next:Person? { people.min { $0.turns < $1.turns } }
    var fetcher:Person? { people.first{$0.id == runner} ?? next }
    var groups:[DrinkGroup] {
        var result:[DrinkGroup] = []
        for p in people {
            guard let d = p.today else { continue }
            if let i = result.firstIndex(where:{$0.id == d.key}) { result[i].names.append(p.name) }
            else { result.append(DrinkGroup(drink:d,names:[p.name],price:prices?.first{$0.key == d.key}?.text ?? "")) }
        }
        return result
    }
    var shares: [(name:String, amount:Int?)] {
        groups.flatMap { group in group.names.map { ($0,group.share) } }
    }
    var total:Int? {
        var sum = 0
        for g in groups {
            guard let amount = g.share else { return nil }
            sum += amount*g.names.count
        }
        return sum
    }
    var order:String { groups.map(\.line).joined(separator:"\n") }
    mutating func price(_ key:[String], _ s:String) {
        var list = (prices ?? []).filter { $0.key != key && groups.map(\.id).contains($0.key) }
        if !s.isEmpty && s.utf8.count <= 80 { list.append(Price(key:key,text:String(s.prefix(19)))) }
        prices = list
    }
    mutating func toggle(_ id:UUID) {
        guard let i = people.firstIndex(where:{$0.id == id}) else { return }
        people[i].today = people[i].today == nil ? people[i].usual : nil
    }
    func issue(_ d:Draft) -> String? {
        let name = clean(d.name)
        if d.editing == nil && people.count >= 80 { return "The team is full (80 people)." }
        if name.isEmpty { return "Enter a name." }
        if name.count > 40 { return "Use up to 40 characters." }
        if people.contains(where:{$0.id != d.editing && $0.name.lowercased() == name.lowercased()}) { return "Choose a unique name." }
        return d.drink.valid ? nil : "Fill in drink, size and milk."
    }
    mutating func apply() {
        guard let d = draft, issue(d) == nil else { return }
        if let i = people.firstIndex(where:{$0.id == d.editing}) {
            if d.once { people[i].today = d.drink.normalized }
            else { people[i].name = clean(d.name); people[i].usual = d.drink.normalized }
        } else if d.editing == nil { people.append(Person(name:clean(d.name),usual:d.drink.normalized)) }
        draft = nil
    }
    mutating func finish(at date:Date) {
        guard !groups.isEmpty, let p = fetcher, p.turns < 999999999,
              let i = people.firstIndex(where:{$0.id == p.id}) else { return }
        var person = people.remove(at:i)
        person.count = p.turns+1
        people.append(person)
        for j in people.indices { people[j].today = nil }
        prices = nil
        runner = nil
        finished = date
    }
    enum Problem:Error { case invalid }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 480000 else { throw Problem.invalid }
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ value:String?) throws -> Run {
        guard let value else { return Run() }
        let data = Data(value.utf8)
        let decoder = JSONDecoder()
        let r = value.trimmingCharacters(in:.whitespacesAndNewlines).first == "[" ?
            Run(people:try decoder.decode([Person].self,from:data)) : try decoder.decode(Run.self,from:data)
        guard (r.version ?? 1) == 1, r.people.count <= 80, Set(r.people.map(\.id)).count == r.people.count,
              r.people.allSatisfy({ !$0.name.isEmpty && $0.usual.valid && ($0.today?.valid ?? true) && (0...999999999).contains($0.turns) }),
              (0...20).contains(r.draft?.drink.sugar ?? 0) else { throw Problem.invalid }
        return r
    }
}

final class Ledger:ObservableObject {
    static let shared = Ledger()
    @Published var run = Run() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var failed = false
    private var saving = false
    private var dirty = false
    init() { Task { @MainActor in await load() } }
    @MainActor func load() async {
        failed = false
        do { run = try Run.read(try await DM.storageGet("coffee.run")); ready = true }
        catch { failed = true }
    }
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            defer { saving = false }
            while dirty {
                dirty = false
                do { try await DM.storageSet("coffee.run",run.encoded()); failed = false }
                catch { failed = true; return }
            }
        }
    }
}
