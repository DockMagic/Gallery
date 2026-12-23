import SwiftUI
import DockMagicKit
import Combine

func number(_ x: Double) -> String {
    if x > 0 && x < 0.05 { return "<0.1" }
    return String(format:"%.1f",x).replacingOccurrences(of:".0$",with:"",options:.regularExpression)
}
func clean(_ s:String)->String { s.trimmingCharacters(in:.whitespacesAndNewlines) }
func amount(_ s:String, max:Double = 1000)->Double? {
    let t = clean(s).replacingOccurrences(of:",",with:".")
    guard t.allSatisfy({ "0123456789.".contains($0) }), let v = Double(t), v.isFinite, v <= max,
          v == 0 || v >= 0.001 else { return nil }
    return v
}
struct Extra: Codable, Identifiable, Equatable {
    var id = UUID(), name = "", percent = ""
    var blank:Bool { clean(name).isEmpty && clean(percent).isEmpty }
}
struct Mix {
    let grams:[Double], total:Double, flour:Double, water:Double
    var hydration:Double { water/flour*100 }
    var label:String { number(hydration)+"%" }
    var balanced:Bool { abs(grams.reduce(0,+)-total)<0.00001 }
}
struct Recipe: Codable, Identifiable, Equatable {
    var id = UUID(), name = "", count = "1", weight = "", water = "", salt = "0", starter = "0", strength = "100"
    var extras:[Extra]? = []
    var ticks:Set<String>? = []
    // Stable row keys preserve the last weighed amounts through incomplete edits.
    var pendingWeights:[String:Double]?
    var edited:Date? = Date()
    var title:String { clean(name).isEmpty ? "New loaf" : clean(name) }
    var additions:[Extra] { extras ?? [] }
    var ingredients:[Extra] { additions.filter{ !$0.blank } }
    var rows:[String] { ["Flour","Water","Salt","Starter"] + additions.map{ clean($0.name) } }
    var names:[String] { ["Flour","Water","Salt","Starter"] + ingredients.map{ clean($0.name) } }
    var keys:[String] { ["Flour","Water","Salt","Starter"] + ingredients.map{ $0.id.uuidString } }
    var rowWeights:[String:Double] {
        guard let m = mix else { return [:] }
        return Dictionary(uniqueKeysWithValues:zip(names,m.grams))
    }
    mutating func revise(_ action:(inout Recipe)->Void) {
        var prior = pendingWeights ?? [:]
        if let m = mix {
            let labels = names
            for (i,key) in keys.enumerated() where ticks?.contains(labels[i]) == true {
                prior[key] = m.grams[i]
            }
        }
        action(&self)
        guard !prior.isEmpty else { return }
        guard let m = mix else { pendingWeights = prior; return }
        let labels = names
        var kept = Set<String>()
        for (i,key) in keys.enumerated() {
            if let old = prior[key], abs(old - m.grams[i]) < 0.0000001 { kept.insert(labels[i]) }
        }
        ticks = kept
        pendingWeights = nil
    }
    var ratios:[String] { ["100",water,salt,starter]+ingredients.map(\.percent) }
    var issue:String? {
        guard let n = amount(count), n >= 1, n.rounded()==n else { return "Enter 1–1000 whole loaves." }
        guard let w = amount(weight,max:100000), w >= 1 else { return "Enter 1–100000 g per loaf." }
        guard let h = amount(strength), h > 0 else { return "Starter hydration must be 0.001–1000%." }
        guard ratios.allSatisfy({ amount($0) != nil }) else { return "Enter each percentage from 0 to 1000 (minimum step 0.001)." }
        guard !names.contains(""), Set(names.map{$0.lowercased()}).count == names.count else { return "Give each ingredient a distinct name." }
        return nil
    }
    var mix:Mix? {
        guard issue == nil, let n = amount(count), let w = amount(weight,max:100000), let h = amount(strength) else { return nil }
        let p = ratios.compactMap{ amount($0) }
        let batch = n*w
        let sum = p.reduce(0,+); let grams = p.map{ batch*$0/sum }
        let inside = grams[3]/(1+h/100)
        return Mix(grams:grams,total:batch,flour:grams[0]+inside,water:grams[1]+inside*h/100)
    }
}
struct Ledger:Codable {
    var version:Int? = 1
    var recipes:[Recipe] = []
    var current:UUID?
    var invitation:String { recipes.isEmpty ? "Add loaf":"Pick loaf" }
    var active:Recipe? { recipes.first{$0.id == current} }
    mutating func put(_ r:Recipe) {
        if let i = recipes.firstIndex(where:{$0.id == r.id}) { recipes[i] = r }
        else { recipes.insert(r,at:0) }
        current = r.id
    }
    mutating func remove(_ id:UUID) {
        recipes.removeAll{$0.id == id}
        if current == id { current = nil }
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ s:String)throws -> Ledger {
        let b = try JSONDecoder().decode(Ledger.self,from:Data(s.utf8))
        guard (b.version ?? 0)<=1, Set(b.recipes.map(\.id)).count == b.recipes.count,
              b.recipes.allSatisfy({Set($0.additions.map(\.id)).count == $0.additions.count}) else { throw CocoaError(.fileReadCorruptFile) }
        return b
    }
    static var demo:Ledger {
        var b = Ledger()
        b.put(Recipe(name:"Rye tin",weight:"850",water:"65",salt:"2",starter:"15",strength:"60"))
        b.put(Recipe(name:"Country",count:"2",weight:"970",water:"72",salt:"2",starter:"20",ticks:["Flour"]))
        return b
    }
}
final class Book:ObservableObject {
    static let shared = Book()
    @Published var data = Ledger()
    @Published var state = "Opening"
    @Published var warning = ""
    private var writing = false
    private var revision = 0
    init(){ Task { await load() } }
    @MainActor func load() async {
        state = "Opening"
        do {
            if let raw = try await DM.storageGet("ledger") { data = try Ledger.read(raw) }
            state = ""
        } catch { state = "Read error" }
    }
    func update(_ b:Ledger) {
        guard state.isEmpty else { return }
        guard let s = try? b.encode(), s.utf8.count < 495000 else { warning = "Ledger full. Shorten an entry or delete a formula."; return }
        data = b
        revision += 1
        warning = ""
        if !writing { writing = true; Task { await flush() } }
    }
    @MainActor private func flush() async {
        defer { writing = false }
        while true {
            let v = revision
            do { try await DM.storageSet("ledger",try data.encode()) }
            catch { if revision == v { warning = "Changes unsaved. Click to retry."; return } }
            if revision == v { return }
        }
    }
}
