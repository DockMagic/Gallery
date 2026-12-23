import Foundation

enum Measure: String, Codable, CaseIterable {
    case g, kg, oz, lb, ml, l, pieces
    var kind: Int {
        switch self {
        case .ml,.l: return 1
        case .pieces: return 2
        default: return 0
        }
    }
    var factor: Double {
        switch self {
        case .kg,.l: return 1000
        case .oz: return 28.349523125
        case .lb: return 453.59237
        default: return 1
        }
    }
    var base: String { ["g","ml","pieces"][kind] }
    var label: String { ["100 g","100 ml","piece"][kind] }
    var size: Double { self == .pieces ? 1 : 100 }
}
func number(_ s: String, locale: Locale = .current) -> Double? {
    var v = s.trimmingCharacters(in: .whitespacesAndNewlines)
    let sep = locale.decimalSeparator ?? "."
    if sep == "," && (v.contains(",") || v.range(of: #"^[1-9][0-9]{0,2}(\.[0-9]{3})+$"#, options:.regularExpression) != nil) {
        if v.contains(".") {
            guard v.range(of: #"^[0-9]{1,3}(\.[0-9]{3})+(,[0-9]+)?$"#, options:.regularExpression) != nil else { return nil }
            v = v.replacingOccurrences(of:".",with:"")
        }
        v = v.replacingOccurrences(of:",",with:".")
    } else if v.contains(",") {
        guard v.range(of: #"^[0-9]{1,3}(,[0-9]{3})+(\.[0-9]+)?$"#, options:.regularExpression) != nil else { return nil }
        v = v.replacingOccurrences(of:",",with:"")
    }
    guard v.count <= 24, v.allSatisfy({ "0123456789.".contains($0) }), let n = Double(v), n <= 1e12, n == 0 || n >= 0.000001 else { return nil }
    return n
}
func money(_ n: Double) -> String {
    if n > 0 && n < 0.005 { return "<$0.01" }
    return "$" + String(format:"%.2f",n)
}
struct Pack: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var price = ""
    var quantity = ""
    var unit = Measure.g
    var take = "1"
    var pay = "1"
    var waste = "0"
    var note = ""
    var cost: Double? {
        guard let p = number(price), p > 0, let t = Int(take), let b = Int(pay),
              (1...9999).contains(t), (1...t).contains(b) else { return nil }
        return p * Double(b)
    }
    var rate: Double? {
        guard let cost, let t = Int(take), let q = number(quantity), q > 0,
              unit != .pieces || q.rounded() == q,
              let w = number(waste), w < 100 else { return nil }
        return cost * unit.size / (q * unit.factor * Double(t) * (1 - w/100))
    }
    var title: String { name.trimmingCharacters(in:.whitespacesAndNewlines) }
}
struct Row: Identifiable {
    let pack: Pack
    let rate: Double
    let index: Int
    var id: UUID { pack.id }
    var title: String { pack.title.isEmpty ? "Pack \(index+1)" : pack.title }
}
struct Product: Codable, Identifiable {
    var id = UUID()
    var name = ""
    var amount = "1000"
    var packs = [Pack(), Pack()]
    var saved: [Pack]?
    var date: Date?
    var basis: Measure { packs.first?.unit ?? .g }
    var title: String { name.trimmingCharacters(in:.whitespacesAndNewlines) }
    var issue: String? {
        if !(2...5).contains(packs.count) { return "Use two to five options." }
        if packs.contains(where: {$0.unit.kind != basis.kind}) { return "Keep weight, volume and pieces separate." }
        guard let a = number(amount), a > 0, basis != .pieces || a.rounded() == a else { return "Enter a positive amount in \(basis.base). Use whole pieces." }
        for (i,p) in packs.enumerated() where p.rate == nil {
            if p.price.isEmpty || p.quantity.isEmpty { return "Enter the price and size of pack \(i+1)." }
            return "Check pack \(i+1). Use positive prices and sizes, whole counts, pay ≤ take and waste below 100%."
        }
        return nil
    }
    var ranked: [Row] {
        guard issue == nil else { return [] }
        return packs.enumerated().compactMap { i,p in p.rate.map { Row(pack:p,rate:$0,index:i) } }.sorted { $0.rate < $1.rate }
    }
    var savings: Double {
        let r = ranked
        guard r.count >= 2 else { return 0 }
        return (r[1].rate-r[0].rate)*(number(amount) ?? 0)/basis.size
    }
    mutating func record(at now: Date) { if issue == nil && !title.isEmpty { saved = packs; date = now } }
    func change(_ p: Pack) -> String? {
        guard let old = saved?.first(where: {$0.id == p.id}), old.unit.kind == p.unit.kind,
              let a = old.rate, let b = p.rate else { return nil }
        return (abs(a-b) < a*1e-12 ? "Same" : b>a ? "Up" : "Down") + " vs " + money(a)
    }
    var stamp: String {
        guard let date else { return "No prices recorded" }
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US")
        f.dateFormat = "MMM d, yyyy"
        return f.string(from:date)
    }
}
struct Book: Codable {
    var products = [Product]()
    var version: Int? = 1
    static func read(_ s: String?) throws -> Book {
        guard let s else { return Book() }
        let b = try JSONDecoder().decode(Book.self,from:Data(s.utf8))
        guard (b.version ?? 0) <= 1, Set(b.products.map(\.id)).count == b.products.count,
              b.products.allSatisfy({ (2...5).contains($0.packs.count) && Set($0.packs.map(\.id)).count == $0.packs.count }) else { throw CocoaError(.fileReadCorruptFile) }
        return b
    }
    func string() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 450000 else { throw CocoaError(.fileWriteOutOfSpace) }
        return String(decoding:data,as:UTF8.self)
    }
    static func example(_ name:String?) -> Book {
        var b = demo
        if name == "Five packs" {
            b.products[0].packs += [Pack(name:"Bag",price:"4.50",quantity:"750"),Pack(name:"Box",price:"2.80",quantity:"500")]
        }
        return b
    }
    static var demo: Book {
        let a = Pack(name:"Small",price:"2.40",quantity:"400")
        let b = Pack(name:"Family",price:"6.30",quantity:"1",unit:.kg,take:"3",pay:"2",waste:"10",note:"Last bowl goes stale")
        var p = Product(name:"Oats",packs:[a,b,Pack(name:"Bulk",price:"11.00",quantity:"2",unit:.kg)])
        p.record(at:Date(timeIntervalSince1970:1754006400))
        p.packs[0].price = "2.60"
        return Book(products:[p])
    }
}
