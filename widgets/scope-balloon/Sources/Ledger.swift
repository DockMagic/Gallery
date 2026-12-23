import Foundation
import SwiftUI
import DockMagicKit

enum Charge: String, Codable, CaseIterable { case free = "Free", billed = "Billed", declined = "Declined" }
struct Extra: Identifiable, Codable {
    var id = UUID()
    var name: String
    var hours: Double
    var charge: Charge
}
func digits(_ n: Double) -> String {
    String(format: "%.2f", n).replacingOccurrences(of: #"\.?0+$"#, with: "", options: .regularExpression)
}
func number(_ input: String, locale: Locale = .current) -> Double? {
    var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard s.count <= 32 else { return nil }
    let comma = locale.decimalSeparator == ","
    let group = comma ? "." : ","
    if comma && !s.contains(",") && !s.hasSuffix(".") && (s.split(separator: ".").last?.count ?? 0) <= 2 {
        s = s.replacingOccurrences(of: ".", with: ",")
    }
    let parts = s.components(separatedBy: comma ? "," : ".")
    guard parts.count <= 2, let whole = parts.first else { return nil }
    let groups = whole.components(separatedBy: group)
    if groups.count > 1 && (!(1...3).contains(groups.first?.count ?? 0) || groups.dropFirst().contains(where: {$0.count != 3})) { return nil }
    let fraction = parts.count == 2 ? parts[1] : "0"
    let raw = groups.joined()
    guard fraction.count <= 2, (raw + fraction).allSatisfy({"0123456789".contains($0)}),
          let n = Double(raw + "." + fraction), n > 0, n <= 999999999 else { return nil }
    return n
}
struct Project: Codable, Identifiable {
    var id = UUID()
    var name: String
    var price: Double
    var estimate: Double
    var currency: String?
    var extras = [Extra]()
    var free: Double { extras.reduce(0) { $0 + ($1.charge == .free ? $1.hours : 0) } }
    var ratio: Double { free / estimate }
    var percent: String { String(format:"%.0f%%", (ratio * 100).rounded()) }
    var planned: Double { price / estimate }
    var effective: Double { price / (estimate + free) }
    func money(_ n: Double) -> String { (currency ?? "USD") + " " + String(format:"%.2f",n) }
    func request(_ ids: Set<UUID>) -> String? {
        let items = extras.filter {ids.contains($0.id)}
        guard !items.isEmpty else { return nil }
        let total = items.reduce(0){$0 + $1.hours}
        let list = items.map{"• \($0.name) — \(digits($0.hours)) h"}.joined(separator:"\n")
        return "Change request — \(name)\n\(list)\n\(digits(total)) h at \(money(planned))/h · Estimated cost \(money(total * planned))\nPlease confirm approval before I proceed."
    }
}
struct Draft: Codable {
    var project: Bool
    var editing: UUID?
    var name = ""
    var amount = ""
    var hours = ""
    var currency = "USD"
    var charge = Charge.free
}
enum LedgerError: Error { case invalid }
struct Ledger: Codable {
    var version: Int? = 1
    var projects = [Project]()
    var selected: UUID?
    var draft: Draft?
    var current: Project? { projects.first{$0.id == selected} ?? projects.first }
    var worst: Project? { projects.max{$0.ratio < $1.ratio} }
    mutating func update(_ p: Project) {
        if let i = projects.firstIndex(where: {$0.id == p.id}) { projects[i] = p }
        else { projects.append(p) }
        selected = p.id
    }
    mutating func commit() -> Bool {
        guard let d = draft, let h = number(d.hours) else { return false }
        let title = d.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 200 else { return false }
        if d.project {
            let code = d.currency.uppercased()
            guard let price = number(d.amount), code.count == 3, code.allSatisfy({$0.isASCII && $0.isLetter}) else { return false }
            var p = projects.first{$0.id == d.editing} ?? Project(name:title,price:price,estimate:h)
            p.name = title
            p.currency = code
            p.price = price
            p.estimate = h
            update(p)
        } else {
            guard var p = current else { return false }
            var e = Extra(name:title,hours:h,charge:d.charge)
            if let i = p.extras.firstIndex(where: {$0.id == d.editing}) {
                e.id = p.extras[i].id
                p.extras[i] = e
            } else { p.extras.insert(e,at:0) }
            update(p)
        }
        draft = nil
        return true
    }
    mutating func deleteEditedItem() {
        guard let d = draft, let id = d.editing, var p = current else { return }
        if d.project {
            guard p.id == id else { return }
            projects.removeAll { $0.id == id }
            selected = worst?.id
        } else {
            p.extras.removeAll { $0.id == id }
            update(p)
        }
        draft = nil
    }
    func retainedSelection(_ ids: Set<UUID>, from previous: UUID?) -> Set<UUID> {
        guard let p = current, p.id == previous else { return [] }
        return ids.intersection(p.extras.map(\.id))
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 500000 else { throw LedgerError.invalid }
        return String(decoding:data,as:UTF8.self)
    }
    static func read(_ s: String) throws -> Ledger {
        let l = try JSONDecoder().decode(Ledger.self,from:Data(s.utf8))
        func valid(_ n:Double) -> Bool { (0.01...999999999).contains(n) }
        guard (l.version ?? 1) == 1, Set(l.projects.map(\.id)).count == l.projects.count,
              l.projects.allSatisfy({p in valid(p.price) && valid(p.estimate) && Set(p.extras.map(\.id)).count == p.extras.count && p.extras.allSatisfy{valid($0.hours)}}) else { throw LedgerError.invalid }
        return l
    }
    static func example(_ example: String?) -> Ledger {
        guard var p = sample.current else { return Ledger() }
        var result = Ledger()
        switch example {
        case "No creep": p.extras = p.extras.filter { $0.charge != .free }
        case "Full load": p.extras.append(Extra(name:"Store redesign", hours:28, charge:.free))
        case "Edit extra":
            if let e = p.extras.first {
                result.draft = Draft(project:false, editing:e.id, name:e.name, hours:digits(e.hours), charge:e.charge)
            }
        case "Delete project":
            result.draft = Draft(project:true, editing:p.id, name:p.name, amount:digits(p.price), hours:digits(p.estimate))
        default: break
        }
        result.update(p)
        return result
    }
    static let sample = Ledger(projects:[Project(name:"Atlas",price:3200,estimate:40,extras:[
        Extra(name:"Newsletter signup",hours:5,charge:.free),
        Extra(name:"Product filters",hours:7,charge:.free),
        Extra(name:"Gift cards",hours:4,charge:.billed),
        Extra(name:"Live chat",hours:3,charge:.declined)])])
}
@MainActor final class Store: ObservableObject {
    static let shared = Store()
    @Published var book = Ledger()
    @Published var status = "Loading"
    @Published var warning = ""
    private var pending: String?
    private var saving = false
    private let key = "scopeLedger"
    init() { load() }
    func load() {
        status = "Loading"
        Task {
            do {
                if let raw = try await DM.storageGet(key) { book = try Ledger.read(raw) }
                status = ""
            } catch { status = "Read error" }
        }
    }
    func set(_ value: Ledger) {
        guard status.isEmpty else { return }
        guard let data = try? value.encoded() else { warning = "Storage full. Shorten the entry."; return }
        warning = ""
        book = value
        pending = data
        flush()
    }
    func flush() {
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while let s = pending {
                pending = nil
                do { try await DM.storageSet(key,s); warning = "" }
                catch { pending = pending ?? s; warning = "Unsaved changes"; return }
            }
        }
    }
}
