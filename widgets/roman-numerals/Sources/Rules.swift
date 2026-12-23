import Foundation
import SwiftUI
import DockMagicKit

struct Reading {
    let year: Int
    let parts: [String]
    var inscription: String { parts.joined() }
    var standard: String { Self.groups(year).joined() }
    var note: String {
        if inscription == standard { return "" }
        return (inscription == "IIII" ? "Clock four" : "Additive spelling") + " · Standard form " + standard
    }
    static let rows = [
        ["","M","MM","MMM"],
        ["","C","CC","CCC","CD","D","DC","DCC","DCCC","CM"],
        ["","X","XX","XXX","XL","L","LX","LXX","LXXX","XC"],
        ["","I","II","III","IV","V","VI","VII","VIII","IX"]
    ]
    static let weights = [1000,100,10,1]
    static func groups(_ year: Int) -> [String] {
        guard (1...3999).contains(year) else { return [] }
        return rows.indices.map { rows[$0][year / weights[$0] % 10] }
    }
    static func clean(_ input: String) -> String {
        input.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    init?(_ input: String) {
        guard input.utf8.count <= 128 else { return nil }
        let raw = Self.clean(input)
        guard !raw.isEmpty else { return nil }
        if raw.allSatisfy({ $0.isASCII && $0.isNumber }) {
            guard let n = Int(raw), (1...3999).contains(n) else { return nil }
            year = n
            parts = Self.groups(n)
            return
        }
        guard raw.allSatisfy({ "ivxlcdmIVXLCDM".contains($0) }) else { return nil }
        var rest = raw.uppercased()[...]
        var value = 0
        var chunks = [String]()
        for (index,row) in Self.rows.enumerated() {
            var choices = Array(row.enumerated()).map { ($0.offset,$0.element) }
            if index > 0 {
                let four = String(repeating: row[1],count: 4)
                choices += [(4,four),(9,row[5]+four)]
            }
            guard let best = choices.filter({ rest.hasPrefix($0.1) }).max(by: { $0.1.count < $1.1.count }) else { return nil }
            chunks.append(best.1)
            rest = rest.dropFirst(best.1.count)
            value += best.0 * Self.weights[index]
        }
        guard rest.isEmpty, value > 0 else { return nil }
        year = value
        parts = chunks
    }
}

struct Find: Codable {
    let place: String
    let inscription: String
    var date: Date?
    var stamp: String {
        guard let date else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier:"en_US_POSIX")
        formatter.dateFormat = "d MMM yyyy"
        return formatter.string(from:date)
    }
}

struct Journal: Codable {
    var version: Int? = 2
    var input: String = ""
    var place: String = ""
    var last: String = ""
    var finds: [Find] = []
    static func read(_ raw: String?) -> Journal? {
        guard let raw else { return Journal() }
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        if let journal = try? decoder.decode(Self.self,from:data), (journal.version ?? 1) <= 2 { return journal }
        if let old = try? decoder.decode([Find].self,from:data) {
            return Journal(last:old.first?.inscription ?? "", finds:old)
        }
        return nil
    }
    func encoded() -> String? {
        guard let data = try? JSONEncoder().encode(self), data.count <= 480000 else { return nil }
        return String(data:data,encoding:.utf8)
    }
    mutating func enter(_ text: String) {
        input = String(decoding:text.utf8.prefix(129),as:UTF8.self)
        if let reading = Reading(input) { last = reading.inscription }
    }
    mutating func save(at date: Date = Date()) -> Bool {
        let name = Reading.clean(place)
        guard let r = Reading(input), !name.isEmpty, name.utf8.count <= 160 else { return false }
        finds.insert(Find(place:name,inscription:r.inscription,date:date),at:0)
        place = ""
        return true
    }
}

final class Notebook: ObservableObject {
    static let shared = Notebook()
    static let key = "cornerstone.journal"
    @Published var book = Journal()
    @Published var issue = ""
    @Published var ready = false
    private var pending: String?
    private var writing = false
    init() { Task { await load() } }
    @MainActor func load() async {
        issue = ""
        do {
            if let saved = Journal.read(try await DM.storageGet(Self.key)) {
                book = saved
                ready = true
                return
            }
        } catch {}
        issue = "Can’t read finds. Saved data is untouched."
    }
    func update(_ change: (inout Journal)->Void) {
        guard ready else { return }
        var next = book
        change(&next)
        guard let raw = next.encoded() else { issue = "Storage full. Change declined."; return }
        book = next
        pending = raw
        Task { await flush() }
    }
    @MainActor func flush() async {
        guard !writing else { return }
        writing = true
        defer { writing = false }
        while let raw = pending {
            pending = nil
            do {
                try await DM.storageSet(Self.key,raw)
                issue = ""
            } catch {
                if pending == nil { pending = raw; issue = "Changes haven’t been saved."; return }
            }
        }
    }
}
