import Foundation
import Combine
import DockMagicKit

struct Recipe: Codable, Equatable {
    static let concentrations = ["M","mM","µM","mg/mL"]
    static let volumes = ["µL","mL","L"]
    var stock = "", target = "", volume = ""
    var from = "mM", to = "mM", unit = "mL"
    var weight: String?
    var solvent: String?
    var liquid: String { solvent == "Buffer" ? "Buffer" : "Water" }
    var mixed: Bool { (from == "mg/mL") != (to == "mg/mL") }
    var title: String {
        "\(stock) \(from) → \(target) \(to) · \(volume) \(unit)" + (mixed ? " · MW \(weight ?? "") g/mol" : "")
    }
    static func number(_ raw: String) -> Decimal? {
        let s = raw.trimmingCharacters(in:.whitespaces).replacingOccurrences(of:",",with:".")
        guard !s.contains(where: { $0.isNewline }), s.count <= 48, s.range(of:#"^[+]?(?:[0-9]+\.?[0-9]*|\.[0-9]+)(?:[eE][+-]?[0-9]{1,2})?$"#, options:.regularExpression) != nil,
              s.prefix(while: { $0 != "e" && $0 != "E" }).filter({$0.isNumber}).count <= 15,
              let d = Decimal(string:s,locale:Locale(identifier:"en_US_POSIX")), d >= Decimal(string:"0.000000000001") ?? 1, d <= 1000000000000 else {return nil}
        return d
    }
    var evaluation: (mix: Mix?, note: String) {
        let factors: [String:Decimal] = ["M":1000000,"mM":1000,"µM":1,"mg/mL":1000000]
        let volumes: [String:Decimal] = ["µL":1,"mL":1000,"L":1000000]
        guard var a = factors[from], var b = factors[to], let v = volumes[unit] else {return (nil,"Choose the units again.")}
        if mixed {
            guard let w = Self.number(weight ?? "") else {return (nil,"Enter molecular weight in g/mol to compare these units.")}
            if from == "mg/mL" { b *= w } else { a *= w }
        }
        if [stock,target,volume].contains("") {return (nil,"Enter both concentrations and a final volume.")}
        guard let s = Self.number(stock), let t = Self.number(target), let q = Self.number(volume) else {
            return (nil,"Use positive numbers from 1e−12 to 1e12, up to 15 digits.")}
        let start = s*a, end = t*b, total = q*v
        guard end <= start else {return (nil,"Target is stronger than stock. Choose a lower target or stronger stock.")}
        let part = total*end/start
        let rest = total*(start-end)/start
        return (Mix(stock:part,water:rest,ratio:NSDecimalNumber(decimal:end/start).doubleValue),
                part < 1 ? "Stock is under 1 µL. Consider a two-step serial dilution." : "Measure stock, then add \(liquid.lowercased()) to the final volume.")
    }
    var line: String {
        guard let m = evaluation.mix else {return title}
        return "\(title) · \(m.first) stock + \(m.second) \(liquid.lowercased())" + (m.stock < 1 ? " · \(evaluation.note)" : "")
    }
}

struct Mix {
    let stock, water: Decimal
    let ratio: Double
    static func display(_ amount: Decimal) -> String {
        let n = NSDecimalNumber(decimal:amount).doubleValue
        let scale: Double = n >= 1e6 ? 1e6 : n >= 1000 ? 1000 : 1
        let value = String(format:"%.4g",n/scale).replacingOccurrences(of:"e+",with:"e")
        return value + (scale == 1 ? " µL" : scale == 1000 ? " mL" : " L")
    }
    var first: String { Self.display(stock) }
    var second: String { Self.display(water) }
}

struct Book: Codable {
    var draft = Recipe()
    var last: Recipe?
    var saved = [Recipe]()
    var updated: Date?
    mutating func edit(_ r: Recipe, now:Date = Date()) {
        draft = r
        if r.evaluation.mix != nil { last = r; updated = now }
    }
    mutating func save() {
        guard draft.evaluation.mix != nil else {return}
        saved.removeAll { $0 == draft }
        saved.insert(draft,at:0)
    }
    func encoded() throws -> String {
        String(decoding:try JSONEncoder().encode(self),as:UTF8.self)
    }
    static func read(_ s:String) throws -> Book {
        let data = Data(s.utf8)
        if let old = try? JSONDecoder().decode([Recipe].self,from:data) {
            var book = Book()
            book.saved = old
            if let r = old.first {book.edit(r)}
            return book
        }
        return try JSONDecoder().decode(Book.self,from:data)
    }
}

@MainActor final class BenchStore: ObservableObject {
    static let shared = BenchStore()
    @Published var book = Book()
    @Published var ready = false
    @Published var error = ""
    private var busy = false
    private var revision = 0
    private let key = "dilution.book"
    func load() async {
        guard !ready, !busy else {return}
        busy = true
        defer {busy = false}
        do {
            if let raw = try await DM.storageGet(key) { book = try Book.read(raw) }
            ready = true
            error = ""
        } catch {self.error = "Couldn’t read recipes. Stored data is unchanged."}
    }
    func commit(_ next:Book) {
        guard ready else {return}
        book = next
        revision &+= 1
        guard !busy else {return}
        busy = true
        Task {
            defer {busy = false}
            while true {
                let current = revision
                do {
                    let data = try book.encoded()
                    guard data.utf8.count < 500000 else {error = "Storage full. Shorten inputs or remove a recipe."; return}
                    try await DM.storageSet(key,data)
                    error = ""
                } catch {self.error = "Changes haven’t been stored."}
                if current == revision {break}
            }
        }
    }
}
