import Foundation
import Combine
import DockMagicKit

let inputs = ["Cost","Price","Margin","Markup"]
func fixed(_ v: Double) -> String {
    String(format:"%.2f", locale: Locale(identifier:"en_US_POSIX"), v)
}
func money(_ v: Double) -> String { (v < 0 ? "−" : "") + "$" + fixed(abs(v)) }
func percent(_ v: Double) -> String {
    let s = fixed(v)
    return (s.hasSuffix(".00") ? String(s.dropLast(3)) : s.hasSuffix("0") ? String(s.dropLast()) : s) + "%"
}
struct Issue: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
struct Quote {
    let cost, price, fees, tax: Double
    var profit: Double { cents(price-cost-fees) }
    var margin: Double { (price-cost)/price*100 }
    var markup: Double { (price-cost)/cost*100 }
    func display(_ k:String) -> String {
        switch k {
        case "Cost": return money(cost)
        case "Price": return money(price)
        case "Margin": return percent(margin)
        default: return percent(markup)
        }
    }
}
func cents(_ x:Double) -> Double { (x*100 + 0.000001).rounded()/100 }
struct Tag: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var fields = [String:String]()
    var date = Date()
    var keys: [String] { inputs.filter { !(fields[$0] ?? "").isEmpty } }
    static func parse(_ raw:String, _ key:String) throws -> Double {
        let s = raw.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".").replacingOccurrences(of:"−",with:"-")
        let parts = s.components(separatedBy:".")
        guard s.count <= 24, parts.count <= 2, parts.count == 1 || parts[1].count <= 2,
              s.allSatisfy({ "0123456789.-".contains($0) }), let n = Double(s), n.isFinite, abs(n)<=999999999
        else { throw Issue("Check \(key.lowercased()) · up to 9 digits and 2 decimals.") }
        return n
    }
    func solve() throws -> Quote {
        var v = [String:Double]()
        for k in inputs + ["Market","Fixed","Tax"] {
            if let s = fields[k], !s.isEmpty { v[k] = try Self.parse(s,k) }
        }
        let f = v["Market"] ?? 0, t = v["Tax"] ?? 0, flat = v["Fixed"] ?? 0
        guard (0...100).contains(f), (0...100).contains(t), flat >= 0 else { throw Issue("Use 0–100% for fees and tax, and a positive fixed fee or zero.") }
        guard v["Cost"] != nil || v["Price"] != nil else {
            throw Issue(keys.count == 2 ? "Clear a percentage and enter cost or price." : "Enter cost or price and one other value.")
        }
        guard keys.count == 2 else { throw Issue("Enter one more value to finish the tag.") }
        let factor:Double
        if let m = v["Margin"] {
            guard m < 100 else { throw Issue("Margin must be below 100%.") }
            factor = 100/(100-m)
        } else {
            factor = 1 + (v["Markup"] ?? 0)/100
            guard factor > 0 else { throw Issue("Markup must be above −100%.") }
        }
        let cost = cents(v["Cost"] ?? ((v["Price"] ?? 0)/factor))
        let price = cents(v["Price"] ?? cost*factor)
        guard cost >= 0.01, price >= 0.01, max(cost,price)<=999999999 else { throw Issue("Cost and price must be $0.01–$999,999,999.") }
        return Quote(cost:cost,price:price,fees:cents(price*f/100)+flat,tax:cents(price*t/100))
    }
    mutating func slide(_ price:Double, cost:Double) {
        fields["Margin"]=nil
        fields["Markup"]=nil
        fields["Price"]=fixed(max(0.01,cents(price)))
        fields["Cost"]=fixed(cost)
    }
}
struct Book: Codable {
    var version = 1
    var draft = Tag()
    var tags = [Tag]()
    var previous: Tag?
    static func read(_ raw:String?) throws -> Book {
        guard let raw else { return Book() }
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        let book:Book
        if let old = try? decoder.decode([Tag].self,from:data) { book = Book(tags:old) }
        else { book = try decoder.decode(Book.self,from:data) }
        guard book.version == 1, Set(book.tags.map(\.id)).count == book.tags.count,
              book.tags.allSatisfy({ (try? $0.solve()) != nil }) else { throw Issue("Unreadable tags") }
        return book
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 470000 else { throw Issue("Storage full. Remove a saved tag.") }
        return String(decoding:data,as:UTF8.self)
    }
    mutating func save(at date: Date = Date()) {
        guard (try? draft.solve()) != nil else { return }
        draft.date = date
        if draft.name.trimmingCharacters(in:.whitespaces).isEmpty { draft.name = "Untitled" }
        tags.removeAll { $0.id == draft.id }
        tags.insert(draft,at:0)
        draft = Tag()
        previous = nil
    }
    mutating func open(_ tag:Tag) {
        previous = draft
        draft = tag
    }
}
final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published var book = Book()
    @Published var ready = false
    @Published var failure = ""
    private var writing = false
    private var pending = false
    private let key = "margin-tags"
    init() { Task { await load() } }
    @MainActor func load() async {
        failure = ""
        do {
            book = try Book.read(try await DM.storageGet(key))
            ready = true
        } catch { failure = "Couldn’t read your tags. Stored data is untouched." }
    }
    func change(_ block:(inout Book)->Void) {
        guard ready else { return }
        var next = book
        block(&next)
        book = next
        pending = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while pending {
                pending = false
                do {
                    try await DM.storageSet(key,try book.encoded())
                    failure = ""
                } catch { failure = (error as? Issue)?.message ?? "Changes haven’t been saved." }
            }
            writing = false
        }
    }
}
