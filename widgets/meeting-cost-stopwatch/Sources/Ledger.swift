import SwiftUI
import DockMagicKit
import Combine

struct Trip: Codable, Identifiable {
    var id = UUID()
    var date: Date
    var seconds = 0.0
    var cost = 0.0

    var stamp: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = "MMM d, yyyy · h:mm a"
        return f.string(from: date)
    }
    var money: String { String(format: "%.2f", cost) }
    var clock: String {
        let s = Int(seconds)
        return String(format: "%02d:%02d:%02d", s/3600, s/60%60, s%60)
    }
}

struct Ledger: Codable {
    var people = "4"
    var rate = "60"
    var active: Trip?
    var history: [Trip] = []
    var tick: Double?
    enum CodingKeys: CodingKey { case people, rate, active, history }

    static func parse(_ raw: String, locale: Locale = .current) -> Double? {
        var s = raw.trimmingCharacters(in: .whitespaces)
        if let group = locale.groupingSeparator, let decimal = locale.decimalSeparator,
           !group.isEmpty, s.contains(group) {
            let pieces = s.components(separatedBy: decimal)
            let blocks = pieces[0].components(separatedBy: group)
            if (1...3).contains(blocks[0].count), blocks.count > 1,
               blocks.dropFirst().allSatisfy({ $0.count == 3 && $0.allSatisfy(\.isNumber) }),
               !pieces.dropFirst().contains(where: { $0.contains(group) }) {
                s = s.replacingOccurrences(of: group, with: "")
            }
        }
        s = s.replacingOccurrences(of: ",", with: ".")
        let parts = s.components(separatedBy: ".")
        guard parts.count <= 2, parts[0].count > 0,
              parts.count == 1 || parts[1].count <= 2,
              parts.joined().utf8.allSatisfy({ (48...57).contains($0) }),
              let value = Double(s), value > 0, value <= 99999 else { return nil }
        return value
    }
    var count: Int? {
        guard let n = Int(people), (1...999).contains(n) else { return nil }
        return n
    }
    var hourly: Double? {
        guard let n = count, let r = Self.parse(rate) else { return nil }
        return Double(n)*r
    }
    mutating func settle(_ now: Double) {
        guard let t = tick, let h = hourly, var trip = active, now >= t else { return }
        trip.seconds += now-t
        trip.cost += (now-t)*h/3600
        active = trip
        tick = now
    }
    mutating func toggle(_ now: Double, date: Date = Date()) {
        guard hourly != nil else { return }
        if tick != nil { settle(now); tick = nil }
        else {
            if active == nil { active = Trip(date: date) }
            tick = now
        }
    }
    mutating func adjust(_ delta: Int, at now: Double) {
        settle(now)
        people = String(min(999,max(1,(count ?? 0)+delta)))
    }
    mutating func end(_ now: Double) {
        settle(now)
        if let trip = active {
            history = Array(([trip]+history).prefix(500))
        }
        active = nil
        tick = nil
    }
    static func sample(_ paused: Bool) -> Ledger {
        let day = Calendar.current.date(from: DateComponents(year: 2026,month: 6,day: 16,hour: 10))!
        var l = Ledger()
        l.active = Trip(date: day,seconds: 1122,cost: 74.80)
        l.tick = paused ? nil : 0
        l.history = [Trip(date: day.addingTimeInterval(-86400),seconds: 1890,cost: 126),
                     Trip(date: day.addingTimeInterval(-172800),seconds: 720,cost: 36),
                     Trip(date: day.addingTimeInterval(-259200),seconds: 4080,cost: 340)]
        return l
    }
}

func uptime() -> Double { Double(DispatchTime.now().uptimeNanoseconds)/1e9 }

final class MeterStore: ObservableObject {
    static let shared = MeterStore()
    @Published var book = Ledger()
    @Published var ready = false
    @Published var warning = ""
    private var pending: Task<Void,Never>?
    private let key = "meeting-meter.v1"
    init() { Task { await load() } }
    @MainActor func load() async {
        do {
            if let s = try await DM.storageGet(key) {
                book = try JSONDecoder().decode(Ledger.self,from: Data(s.utf8))
            }
            ready = true
            warning = ""
        } catch { warning = "Couldn’t load meetings" }
    }
    func edit(_ change: (inout Ledger) -> Void) {
        guard ready else { return }
        change(&book)
        let snapshot = book
        let previous = pending
        pending = Task { @MainActor in
            await previous?.value
            do {
                let data = try JSONEncoder().encode(snapshot)
                try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                warning = ""
            } catch { warning = "Changes not saved" }
        }
    }
}
