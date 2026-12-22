import Foundation
import Combine
import DockMagicKit

struct Entry: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var expression: String
}

struct Journal: Codable, Equatable {
    var draft = "* * * * *"
    var title = ""
    var saved = [Entry]()
    var pinned: UUID?
    var sound = true
    var pin: Entry? { saved.first { $0.id == pinned } }
    var cleanTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    var match: Int? { saved.firstIndex { $0.name.lowercased() == cleanTitle.lowercased() } }
    var canSave: Bool { !cleanTitle.isEmpty && (try? Schedule(draft)) != nil }
    mutating func save() {
        guard canSave else { return }
        let text = Schedule.fields(draft).joined(separator: " ")
        if let i = match {
            saved[i].expression = text
            saved[i].name = cleanTitle
        } else {
            saved.insert(Entry(name: cleanTitle, expression: text), at: 0)
        }
        if pinned == nil { pinned = saved.first?.id }
    }
    mutating func remove(_ entry: Entry) {
        saved.removeAll { $0.id == entry.id }
        if pinned == entry.id { pinned = nil }
    }
    mutating func turn(_ i: Int, by steps: Int) {
        var fields = Schedule.fields(draft)
        guard fields.count <= 5 else { return }
        while fields.count < 5 { fields.append("*") }
        var range = Schedule.ranges[i]
        if i == 4 { range = 0...6 }
        let parsed = try? Schedule.parse(fields[i], index: i)
        let origin = parsed?.count == 1 ? parsed![0] - range.lowerBound + 1 : 0
        let n = range.count + 1
        let slot = ((origin + steps) % n + n) % n
        fields[i] = slot == 0 ? "*" : String(range.lowerBound + slot - 1)
        draft = fields.joined(separator: " ")
    }
    func encode() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func decode(_ raw: String) throws -> Journal { try JSONDecoder().decode(Journal.self, from: Data(raw.utf8)) }
}

enum Face { case ready, loading, failed }

final class Mechanism: ObservableObject {
    static let shared = Mechanism()
    @Published var book = Journal() {
        didSet { if face == .ready && book != oldValue { write() } }
    }
    @Published var face = Face.loading
    @Published var unsaved = false
    private let key = "cron-gears-v1"
    private var writing = false
    private init() { load() }
    func load() {
        face = .loading
        Task { @MainActor in
            do {
                if let raw = try await DM.storageGet(key) { book = try Journal.decode(raw) }
                face = .ready
            } catch { face = .failed }
        }
    }
    func write() {
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            repeat {
                let snapshot = book
                do {
                    try await DM.storageSet(key, snapshot.encode())
                    unsaved = false
                } catch { unsaved = true }
                if snapshot == book { break }
            } while true
        }
    }
}

struct Countdown: Equatable {
    let number: Int
    let unit: String
    init(_ seconds: Double) {
        let divisor: Double
        if seconds <= 60 { divisor = 1; unit = "sec" }
        else if seconds <= 3600 { divisor = 60; unit = "min" }
        else if seconds <= 86400 { divisor = 3600; unit = "hours" }
        else { divisor = 86400; unit = "days" }
        number = max(1, Int(ceil(seconds/divisor)))
    }
}

enum Demo {
    static let sample = Entry(name: "Standup", expression: "30 9 * * 1-5")
    static let other = Entry(name: "Nightly backup", expression: "0 2 * * *")
    static let book = Journal(draft: sample.expression, title: sample.name, saved: [sample,other], pinned: sample.id)
    static let zone = TimeZone(secondsFromGMT: 7*3600)!
    static let now = ISO8601DateFormatter().date(from:"2026-07-16T02:06:00Z")!
}

struct GearChoice {
    let title: String
    let token: String
    init(_ title: String, _ token: String) { self.title = title; self.token = token }

    static let groups: [[GearChoice]] = [
        [.init("Every minute","*"),.init("On the hour","0"),.init("Every 5 minutes","*/5"),.init("Every 10 minutes","*/10"),.init("Every 15 minutes","*/15"),.init("Every 30 minutes","*/30")],
        [.init("Every hour","*"),.init("Midnight hour","0"),.init("Noon hour","12"),.init("Every 2 hours","*/2"),.init("Every 6 hours","*/6"),.init("09 through 17","9-17")],
        [.init("Any day","*"),.init("First of the month","1"),.init("First and fifteenth","1,15"),.init("First seven days","1-7"),.init("Fifteenth","15"),.init("Twenty-eighth","28")],
        [.init("Every month","*"),.init("Every other month","*/2"),.init("Start of each quarter","1,4,7,10"),.init("January through June","1-6"),.init("July through December","7-12"),.init("December","12")],
        [.init("Any weekday or weekend","*"),.init("Weekdays","1-5"),.init("Weekends","0,6"),.init("Monday, Wednesday, Friday","1,3,5"),.init("Tuesday and Thursday","2,4"),.init("Sunday","0")]
    ]
}

extension Journal {
    mutating func select(_ token:String, for i:Int) {
        var fields = Schedule.fields(draft)
        guard fields.count <= 5 else { return }
        while fields.count < 5 { fields.append("*") }
        fields[i] = token
        draft = fields.joined(separator:" ")
    }
}
