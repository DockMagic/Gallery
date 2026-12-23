import Foundation
import SwiftUI
import DockMagicKit
import Combine

struct Reading: Codable, Equatable {
    let top, bottom, pulse: Int
    var fields: [String] { [String(top),String(bottom),String(pulse)] }
    var valid: Bool { top > bottom && top <= 999 && bottom > 0 && (1...999).contains(pulse) }
    static func parse(_ fields: [String]) -> Self? {
        let n = fields.compactMap { raw -> Int? in
            let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard s.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
            return Int(s)
        }
        guard fields.count == 3, n.count == 3 else { return nil }
        let r = Self(top:n[0], bottom:n[1], pulse:n[2])
        return r.valid ? r : nil
    }
}
struct Book: Codable {
    var version: Int? = 1
    var start: String?
    var rows: [Int:Reading] = [:]
    var drafts: [Int:[String]]?
    static var cal: Calendar { Calendar(identifier:.gregorian) }
    static func key(_ d:Date) -> String {
        let c = cal.dateComponents([.year,.month,.day], from:d)
        return String(format:"%04d-%02d-%02d",c.year ?? 0,c.month ?? 0,c.day ?? 0)
    }
    static func date(_ key:String) -> Date? {
        let n = key.split(separator:"-").compactMap { Int($0) }
        guard n.count == 3, (1...9999).contains(n[0]), (1...12).contains(n[1]), (1...31).contains(n[2]),
              let d = cal.date(from:DateComponents(year:n[0],month:n[1],day:n[2])), Self.key(d) == key else { return nil }
        return d
    }
    func day(_ i:Int, now:Date) -> Date {
        let origin = start.flatMap(Self.date) ?? Self.cal.startOfDay(for:now)
        return Self.cal.date(byAdding:.day,value:i,to:origin) ?? origin
    }
    func index(_ now:Date) -> Int {
        Self.cal.dateComponents([.day],from:day(0,now:now),to:Self.cal.startOfDay(for:now)).day ?? 0
    }
    func missing(_ now:Date) -> Int {
        let i = index(now)
        return (0..<7).contains(i) ? 4 - rows.keys.filter{$0/4 == i}.count : 0
    }
    func mean(_ range:Range<Int> = 4..<28) -> [Int] {
        let values = rows.filter{range.contains($0.key)}.values
        guard !values.isEmpty else { return [] }
        return [values.map(\.top),values.map(\.bottom)].map { ($0.reduce(0,+) + values.count/2)/values.count }
    }
    var average:String { mean().map{String($0)}.joined(separator:"/") }
    func fields(_ i:Int) -> [String] { drafts?[i] ?? rows[i]?.fields ?? ["","",""] }
    mutating func edit(_ i:Int, fields:[String], now:Date) {
        if start == nil { start = Self.key(now) }
        if drafts == nil { drafts = [:] }
        drafts?[i] = fields == (rows[i]?.fields ?? ["","",""]) ? nil : fields
        if rows.isEmpty && drafts?.isEmpty == true { start = nil }
    }
    mutating func commit(_ i:Int) -> Bool {
        guard (0..<28).contains(i), start != nil, let r = Reading.parse(fields(i)) else { return false }
        rows[i] = r
        drafts?[i] = nil
        return true
    }
    mutating func startNewWeek(_ date:Date) {
        self = Book(start:Self.key(date))
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ raw:String) throws -> Book {
        let b = try JSONDecoder().decode(Self.self,from:Data(raw.utf8))
        guard (b.version ?? 1) == 1,
              b.start.map({date($0) != nil}) ?? (b.rows.isEmpty && (b.drafts ?? [:]).isEmpty),
              b.rows.allSatisfy({(0..<28).contains($0.key) && $0.value.valid}),
              (b.drafts ?? [:]).allSatisfy({(0..<28).contains($0.key) && $0.value.count == 3}) else { throw CocoaError(.fileReadCorruptFile) }
        return b
    }
    static func slot(_ i:Int) -> String { (i%4 < 2 ? "Morning " : "Evening ") + String(i%2+1) }
    func report(_ now:Date) -> String {
        var lines = ["Cuff Diary   \(Self.key(day(0,now:now))) to \(Self.key(day(6,now:now)))",
                     "Average (days 2–7, \(rows.keys.filter{$0>=4}.count) readings): \(average.isEmpty ? "—" : average) mmHg",
                     "Day 1 is excluded from the average. Saved readings only.",
                     "Date\tSession\tSystolic (mmHg)\tDiastolic (mmHg)\tPulse (bpm)"]
        for i in rows.keys.sorted() {
            if let r = rows[i] { lines.append(([Self.key(day(i/4,now:now)),Self.slot(i)] + r.fields).joined(separator:"\t")) }
        }
        return lines.joined(separator:"\n") + "\n"
    }
}

@MainActor final class Diary: ObservableObject {
    static let shared = Diary()
    @Published var book = Book()
    @Published var loading = true
    @Published var failed = false
    @Published var unsaved = false
    @Published var now = Date()
    @Published var rise = -1
    private var dayChange: AnyCancellable?
    private var writing = false
    private var revision = 0
    private let key = "cuff-diary"
    init() {
        dayChange = NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink { [weak self] _ in self?.now = Date() }
        load()
    }
    func load() {
        loading = true
        Task {
            do {
                if let raw = try await DM.storageGet(key) { book = try Book.read(raw) }
                failed = false
            } catch { failed = true }
            loading = false
        }
    }
    func persist() {
        revision += 1
        guard !writing else { return }
        writing = true
        Task {
            while true {
                let r = revision
                do { try await DM.storageSet(key,try book.encoded()); unsaved = false }
                catch { unsaved = true }
                if revision == r { break }
            }
            writing = false
        }
    }
    func example(_ state:PreviewState?) -> Book {
        var b = Book()
        guard state != .empty && state != .loading && state != .failed else { return b }
        b.start = Book.key(b.day(-5,now:now))
        for i in 0..<22 {
            let v = [8,0,5,-4,3,-2][i/4]
            b.rows[i] = Reading(top:120+v+i%4,bottom:76+v/2+i%3,pulse:68+i%7)
        }
        return b
    }
}
