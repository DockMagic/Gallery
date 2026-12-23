import SwiftUI
import DockMagicKit
import Combine

func day(_ date: Date, calendar: Calendar = .current) -> Int {
    var local = Calendar(identifier:.gregorian)
    local.timeZone = calendar.timeZone
    let parts = local.dateComponents([.year,.month,.day], from: date)
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
    return Int((utc.date(from: parts) ?? date).timeIntervalSince1970 / 86400)
}
func dateOf(_ d: Int) -> Date {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
    let instant = Date(timeIntervalSince1970: Double(d)*86400)
    return Calendar(identifier:.gregorian).date(from: utc.dateComponents([.year,.month,.day], from: instant)) ?? instant
}
enum Units: String, Codable {
    case km, mi
    var scale: Double { self == .km ? 1 : 1.609344 }
    func number(_ km: Double) -> String {
        let n = km/scale
        if n > 0 && n < 0.005 { return "<0.01" }
        return n.formatted(.number.grouping(.never).precision(.fractionLength(0...(n >= 1000 ? 0 : n >= 100 ? 1 : 2))))
    }
    func label(_ km: Double) -> String { number(km)+" "+rawValue }
    func parse(_ s: String, locale: Locale = .current) -> Double? {
        let value = s.trimmingCharacters(in:.whitespacesAndNewlines)
        let sep = locale.decimalSeparator ?? "."
        let groups = locale.groupingSeparator ?? ","
        var parts = value.components(separatedBy:sep)
        guard value.count <= 24, parts.count <= 2 else { return nil }
        let chunks = parts[0].components(separatedBy:groups)
        if chunks.count > 1 {
            guard (1...3).contains(chunks.first?.count ?? 0), chunks.dropFirst().allSatisfy({$0.count == 3}) else { return nil }
            parts[0] = chunks.joined()
        }
        guard parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy({$0.isASCII && $0.isNumber}) }),
              let n = Double(parts.joined(separator:".")), n >= 0.01, n*scale <= 100000 else { return nil }
        return n*scale
    }
}
struct RunEntry: Codable {
    let date: Int
    let km: Double
    var daily = false
}
struct Pair: Codable, Identifiable {
    var id = UUID()
    var name: String
    var start: Int
    var limit = 600.0
    var runs: [Int:Double] = [:]
    var retired = false
    private(set) var history: [RunEntry]?
    var recent: [RunEntry] {
        history ?? runs.keys.sorted(by: >).prefix(3).map { RunEntry(date:$0,km:runs[$0] ?? 0,daily:true) }
    }
    var total: Double { runs.values.sorted().reduce(0,+) }
    var wear: Double { min(1,total/limit) }
    func weekly(_ today: Int) -> Double {
        runs.filter { $0.key <= today && $0.key > today-28 }.values.reduce(0,+)/4
    }
    func estimate(_ today: Int) -> String {
        if total >= limit { return "Retirement due" }
        let rate = weekly(today)
        guard rate > 0 else { return "No runs in the last 4 weeks" }
        let weeks = (limit-total)/rate
        if weeks < 1 { return "Under 1 week left" }
        let n = weeks.rounded()
        return n.formatted(.number.precision(.fractionLength(0))) + (n == 1 ? " week left" : " weeks left")
    }
    mutating func log(_ km: Double, on d:Int, today:Int) -> Bool {
        guard !retired, d >= start, d <= today, km >= 0.01, total+km <= 1000000 else { return false }
        history = [RunEntry(date:d,km:km)] + recent.prefix(2)
        runs[d,default:0] += km
        return true
    }
}
struct Draft: Codable {
    var name = "", target = "", distance = ""
    var start:Int?, runDay:Int?, adding:Bool?
}
struct Rack: Codable {
    var version:Int? = 1
    var pairs:[Pair] = []
    var current:UUID?
    var unit = Units.km
    var draft:Draft? = Draft()
    var active:[Pair] { pairs.filter { !$0.retired } }
    var selected:Pair? { active.first{$0.id == current} ?? active.first }
    mutating func add(_ name:String, start:Int, limit:Double, today:Int) -> Bool {
        let clean = name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !clean.isEmpty, clean.count <= 80, start <= today, start >= -719162,
              (0.01...100000).contains(limit) else { return false }
        let pair = Pair(name:clean,start:start,limit:limit)
        pairs.append(pair)
        current = pair.id
        return true
    }
    func encode() throws -> String {
        let bytes = try JSONEncoder().encode(self)
        guard bytes.count < 450000 else { throw CocoaError(.fileWriteOutOfSpace) }
        return String(decoding:bytes,as:UTF8.self)
    }
    static func read(_ text:String) throws -> Rack {
        let result = try JSONDecoder().decode(Rack.self,from:Data(text.utf8))
        guard (result.version ?? 1) == 1, Set(result.pairs.map(\.id)).count == result.pairs.count,
              result.pairs.allSatisfy({ p in
                  (-719162...2932896).contains(p.start) && (0.01...100000).contains(p.limit) &&
                  (p.history ?? []).count <= 3 && (p.history ?? []).allSatisfy { entry in
                      entry.km > 0 && entry.km <= (p.runs[entry.date] ?? 0)
                  } && p.total <= 1000001 && p.runs.allSatisfy { $0.key >= p.start && $0.key <= 2932896 && $0.value >= 0.01 }
              }), [result.draft?.start,result.draft?.runDay].compactMap({$0}).allSatisfy({(-719162...2932896).contains($0)})
        else { throw CocoaError(.fileReadCorruptFile) }
        return result
    }
    static func example(_ d:Int) -> Rack {
        Rack(pairs:[Pair(name:"River Loop",start:d-96,runs:[d-80:242,d-18:18,d-10:24,d-2:28],history:[RunEntry(date:d-2,km:28),RunEntry(date:d-10,km:24),RunEntry(date:d-18,km:18)]),
                    Pair(name:"Red Clay",start:d-240,runs:[d-60:556,d:12]),
                    Pair(name:"Sunday",start:d-9,runs:[d:24.5]),
                    Pair(name:"Old Gold",start:d-450,runs:[d-200:611],retired:true)])
    }
}
final class Bench: ObservableObject {
    static let shared = Bench()
    @Published var rack = Rack()
    @Published var ready = false; @Published var failed = false; @Published var unsaved = false
    private var loading = false, writing = false, pending:String?
    private let key = "shoe-miles"
    @MainActor func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet(key) { rack = try Rack.read(raw) }
            failed = false
            ready = true
        } catch { failed = true }
    }
    @MainActor func save(_ next:Rack) {
        guard ready else { return }
        rack = next
        do { pending = try next.encode() }
        catch { pending = nil; unsaved = true; return }
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while let value = pending {
                pending = nil
                do { try await DM.storageSet(key,value); if pending == nil { unsaved = (try? rack.encode()) == nil } }
                catch { unsaved = true }
            }
        }
    }
}
