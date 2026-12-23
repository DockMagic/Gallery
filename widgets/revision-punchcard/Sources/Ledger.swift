import Foundation
import Combine
import DockMagicKit

extension String {
    var clean: String { split(whereSeparator: \.isWhitespace).joined(separator: " ") }
}

struct Entry: Codable, Equatable {
    var date: Date
    var day: String
    var change: String
    init(_ change: String, _ date: Date, zone: TimeZone = .current) {
        self.change = change.clean
        self.date = date
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "MMM d, yyyy"
        day = f.string(from: date)
    }
}

struct Quote: Codable, Equatable {
    var client = ""
    var included = 2
    mutating func adjust(_ increase:Bool) {
        included = min(9,max(1,included))
        included = min(9,max(1,included + (increase ? 1 : -1)))
    }
    var price = ""
    var currency = Locale.current.currency?.identifier ?? "USD"
    static func cents(_ raw: String, locale: Locale = .current) -> Int? {
        guard raw.utf8.count <= 24 else { return nil }
        let parts = raw.clean.components(separatedBy: locale.decimalSeparator ?? ".")
        guard parts.count <= 2 else { return nil }
        let groups = parts[0].components(separatedBy: locale.groupingSeparator ?? ",")
        func digits(_ s: String) -> Bool { !s.isEmpty && s.utf8.allSatisfy { (48...57).contains($0) } }
        guard groups.allSatisfy(digits), groups.count == 1 || (groups[0].count <= 3 && groups.dropFirst().allSatisfy { $0.count == 3 }),
              let whole = Int(groups.joined()), whole <= 999_999_999 else { return nil }
        let fraction = parts.count == 2 ? parts[1] : "00"
        guard digits(fraction), fraction.count <= 2, let minor = Int(fraction) else { return nil }
        return whole * 100 + minor * (fraction.count == 1 ? 10 : 1)
    }
    var job: Job? {
        guard !client.clean.isEmpty, client.count <= 60, (1...9).contains(included),
              Locale.Currency.isoCurrencies.contains(Locale.Currency(currency.uppercased())),
              let rate = Self.cents(price) else { return nil }
        return Job(client: client.clean, included: included, rate: rate, currency: currency.uppercased())
    }
}

struct Job: Identifiable, Codable, Equatable {
    var id = UUID()
    var client: String
    var included: Int
    var rate: Int
    var currency: String
    var entries = [Entry]()
    var draft: String?
    var finished: Bool?
    var count: Int { entries.count }
    var used: Bool { count >= included }
    var extra: Int { max(0, count - included) }
    var total: Int { extra * rate }
    var valid: Bool {
        (1...9).contains(included) && (0...99_999_999_999).contains(rate) && count <= 99 &&
        !client.clean.isEmpty && currency.count == 3 && entries.allSatisfy { !$0.day.isEmpty && !$0.change.clean.isEmpty }
    }
    var canPunch: Bool {
        let s = draft ?? ""
        return finished != true && count < 99 && !s.clean.isEmpty && s.count <= 160
    }
    mutating func punch(_ now: Date = Date()) {
        guard canPunch, let draft else { return }
        entries.append(Entry(draft, now))
        self.draft = nil
    }
    func money(_ value: Int) -> String {
        let n = Decimal(value) / 100
        return currency + " " + n.formatted(.number.precision(.fractionLength(0...2)))
    }
    var note: String {
        let list = entries.enumerated().map { i, e in
            "Round \(i+1) (\(e.day)) — \(e.change.clean)" + (".!?".contains(e.change.clean.last ?? " ") ? "" : ".")
        }.joined(separator: " ")
        let fees = extra == 0 ? "There’s no extra charge." : "The \(extra) extra \(extra == 1 ? "round comes" : "rounds come") to \(money(total)) at \(money(rate)) per round."
        return "Hi \(client.clean), thank you for your feedback! Here’s a recap of our revisions. \(list) Our quote includes \(included) \(included == 1 ? "round" : "rounds"). \(fees) Please let me know if you have any questions."
    }
}

struct Ledger: Codable, Equatable {
    var version: Int? = 1
    var jobs = [Job]()
    var quote: Quote? = Quote()
    var busiest: Job? {
        jobs.filter { $0.finished != true }.max {
            if $0.count != $1.count { return $0.count < $1.count }
            return ($0.entries.last?.date ?? .distantPast) < ($1.entries.last?.date ?? .distantPast)
        }
    }
    func encode() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ raw: String?) throws -> Ledger {
        guard let raw else { return Ledger() }
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        var result: Ledger
        if let old = try? decoder.decode([Job].self, from: data) { result = Ledger(jobs: old) }
        else { result = try decoder.decode(Ledger.self, from: data) }
        guard (0...1).contains(result.version ?? 0), result.jobs.allSatisfy(\.valid),
              Set(result.jobs.map(\.id)).count == result.jobs.count,
              (1...9).contains(result.quote?.included ?? 2) else { throw CocoaError(.fileReadCorruptFile) }
        result.version = 1
        return result
    }
}

final class Book: ObservableObject {
    static let live = Book()
    @Published private(set) var data = Ledger()
    @Published var loading = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var limit = false
    private var writing = false
    private let key = "revision.cards"
    init() { loading = true; Task { @MainActor in await load() } }
    @MainActor func load() async {
        loading = true
        do {
            data = try Ledger.read(try await DM.storageGet(key))
            failed = false
        } catch { failed = true }
        loading = false
    }
    @discardableResult func edit(_ change: (inout Ledger) -> Void) -> Bool {
        guard !loading, !failed, !unsaved else { return false }
        var next = data
        change(&next)
        guard let string = try? next.encode(), string.utf8.count < 450_000 else { limit = true; return false }
        data = next
        save()
        return true
    }
    func save() {
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            do {
                while true {
                    let snapshot = data
                    try await DM.storageSet(key, snapshot.encode())
                    if data == snapshot { break }
                }
                unsaved = false
            } catch { unsaved = true }
        }
    }
}

extension Ledger {
    static func example(_ name: String?) -> Ledger {
        var job = Job(client: "Book fair", included: 3, rate: 7500, currency: "USD")
        for (i, change) in ["Refined the cover lettering", "Adjusted the poster palette", "Updated event dates", "Added a map"].prefix(name == "Extra" ? 4 : 2).enumerated() {
            job.draft = change
            job.punch(Date(timeIntervalSince1970: 1772366400 + Double(i)*172800))
        }
        if name == "Stack" {
            var old = job
            old.id = UUID()
            old.client = "Spring catalogue"
            old.finished = true
            var poster = old
            poster.id = UUID()
            poster.client = "Festival poster"
            poster.included = 2
            return Ledger(jobs:[job,old,poster])
        }
        return Ledger(jobs: [job])
    }
}
