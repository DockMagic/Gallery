import DockMagicKit
import SwiftUI

struct Quote: Codable {
    let date, base, quote: String
    let rate: Double
}
struct Point: Equatable {
    let day: String
    let rate: Double
}
struct Book: Codable {
    static let quotes = "AED,AUD,BRL,CAD,CHF,CNY,CZK,DKK,EGP,GBP,HKD,HUF,IDR,ILS,INR,ISK,JPY,KRW,MXN,MYR,NOK,NZD,PHP,PLN,RON,SEK,SGD,THB,TRY,TWD,USD,VND,ZAR"
    static let codes = (quotes.components(separatedBy: ",") + ["EUR"]).sorted()
    var from = "USD", to = "EUR", input = "100"
    var rows = [Quote]()
    var checked = Date.distantPast

    static func formatter(_ pattern: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Europe/Paris")
        f.dateFormat = pattern
        return f
    }
    static func day(_ now: Date, back: Int = 0) -> String {
        let f = formatter("yyyy-MM-dd")
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = f.timeZone
        return f.string(from: cal.date(byAdding: .day, value: -back, to: now) ?? now)
    }
    static func label(_ day: String) -> String {
        guard let d = formatter("yyyy-MM-dd").date(from: day) else { return day }
        return formatter("MMM d").string(from: d)
    }
    static func parse(_ data: Data, now: Date) throws -> [Quote] {
        let f = formatter("yyyy-MM-dd")
        let first = day(now, back: 29), last = day(now)
        let raw = try JSONDecoder().decode([Quote].self, from: data)
        let valid = Set(Set(raw.map(\.date)).filter { key in
            guard first <= key, key <= last, let d = f.date(from:key), f.string(from:d) == key else { return false }
            return !f.calendar.isDateInWeekend(d)
        })
        let result = raw.filter { valid.contains($0.date) && $0.base == "EUR" && codes.contains($0.quote) && $0.rate > 0 && $0.rate.isFinite }
        guard !result.isEmpty else { throw URLError(.badServerResponse) }
        return result
    }
    var points: [Point] {
        var daily = [String:[String:Double]]()
        for row in rows {
            daily[row.date, default: ["EUR":1]][row.quote] = row.rate
        }
        return daily.keys.sorted().compactMap { day in
            guard let a = daily[day]?[from], let b = daily[day]?[to], a > 0, b > 0, (b/a).isFinite else { return nil }
            return Point(day:day, rate:b/a)
        }
    }
    static func amount(_ input: String, locale: Locale = .current) -> Double? {
        var s = input.trimmingCharacters(in:.whitespacesAndNewlines)
        let decimal = locale.decimalSeparator ?? "."
        let group = locale.groupingSeparator ?? ","
        if s.contains(group) {
            let whole = s.components(separatedBy:decimal)[0]
            let parts = whole.components(separatedBy:group)
            if parts.count > 1 && (1...3).contains(parts[0].count) && parts.dropFirst().allSatisfy({$0.count == 3}) {
                s = parts.joined() + String(s.dropFirst(whole.count))
            }
        }
        s = s.replacingOccurrences(of:decimal, with:".")
        guard s.allSatisfy({ "0123456789.".contains($0) }), let n = Double(s), n <= 999999999 else { return nil }
        return n
    }
    mutating func reverse() { (from,to) = (to,from) }
    static func restore(_ data: Data) -> Book {
        guard let b = try? JSONDecoder().decode(Book.self,from:data), codes.contains(b.from), codes.contains(b.to), b.from != b.to else { return Book() }
        return b
    }
    static func preview(_ state: PreviewState?,example:String? = nil) -> Book {
        var b = Book()
        if state == .empty || state == .failed || state == .loading { return b }
        let values = [918,922,921,926,924,929,932,928,926,929,923,920,921,917,922,925,924,929,927,930,928]
        b.rows = values.enumerated().map { i,v in
            Quote(date:String(format:"2026-06-%02d",1+i+i/5*2),base:"EUR",quote:"USD",rate:1000/Double(v))
        }
        if example == "Large conversion" || example == "Small rate" {
            b.input = "999999999"
            b.from = "EUR"
            b.to = "VND"
            b.rows = b.rows.map { Quote(date:$0.date,base:"EUR",quote:"VND",rate:$0.rate*25000) }
            if example == "Small rate" { b.reverse() }
        }
        return b
    }
}
@MainActor final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published var book = Book()
    @Published var loading = false
    @Published var failed = false
    @Published var ready = false
    private var saving = false, dirty = false
    func save() {
        dirty = true
        guard !saving else { return }
        saving = true
        Task {
            while dirty {
                dirty = false
                if let data = try? JSONEncoder().encode(book) {
                    try? await DM.storageSet("ledger",String(decoding:data,as:UTF8.self))
                }
            }
            saving = false
        }
    }
    func load(force: Bool = false) async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        if !ready {
            if let saved = try? await DM.storageGet("ledger") {
                book = Book.restore(Data(saved.utf8))
            }
            ready = true
        }
        let now = Date()
        if !force && !failed && now.timeIntervalSince(book.checked) < 900 && now >= book.checked { return }
        do {
            let url = "https://api.frankfurter.dev/v2/rates?base=EUR&quotes=\(Book.quotes)&from=\(Book.day(now, back:29))"
            let response = try await DM.http(url)
            guard response.status == 200 else { throw URLError(.badServerResponse) }
            let rows = try Book.parse(response.body, now:now)
            var next = book
            next.rows = rows
            guard !next.points.isEmpty else { throw URLError(.badServerResponse) }
            next.checked = now
            book = next
            failed = false
            save()
        } catch {
            failed = true
            DM.retryRefresh("rate-scales")
        }
    }
}
