import Foundation
import DockMagicKit
import Combine

struct Sip: Codable {
    let time: Date
    let kind: Int
    let mg: Int
}

struct Journal: Codable {
    static let names = ["Coffee","Espresso","Black tea","Green tea"]
    var doses = [96,63,48,29]
    var half = 5
    var target = 25
    var bedtime = 92
    var quick = 0
    var cups: [Sip] = []

    func decay(_ seconds: Double) -> Double {
        exp2(-seconds / (Double(half)*3600))
    }
    func amount(_ date: Date) -> Double {
        cups.reduce(0) { total, sip in
            total + (sip.time > date ? 0 : Double(sip.mg)*decay(date.timeIntervalSince(sip.time)))
        }
    }
    func low(_ now: Date) -> Date {
        now.addingTimeInterval(log2(max(1,amount(now)/Double(target))) * Double(half)*3600)
    }
    func bed(_ now: Date, calendar: Calendar = .current) -> Date {
        calendar.nextDate(after: now, matching: DateComponents(hour: bedtime/4, minute: bedtime%4*15), matchingPolicy: .nextTime) ?? now.addingTimeInterval(86400)
    }
    func forecast(_ now: Date, adding i: Int) -> Double {
        let night = bed(now)
        return amount(night) + Double(doses[i])*decay(night.timeIntervalSince(now))
    }
    mutating func add(_ i: Int, at date: Date) {
        cups.removeAll { date.timeIntervalSince($0.time) > 7*86400 }
        cups.append(Sip(time:date,kind:i,mg:doses[i]))
    }
    static func read(_ raw: String) throws -> Journal {
        let j = try JSONDecoder().decode(Self.self,from:Data(raw.utf8))
        guard j.doses.count == 4, j.doses.allSatisfy({(1...500).contains($0)}),
              (1...12).contains(j.half), (5...100).contains(j.target),
              (0..<96).contains(j.bedtime), (0..<4).contains(j.quick),
              j.cups.allSatisfy({ (0..<4).contains($0.kind) && (1...500).contains($0.mg) })
        else { throw CocoaError(.coderReadCorrupt) }
        return j
    }
    static var noon: Date { Calendar.current.date(bySettingHour:15,minute:0,second:0,of:Date())! }
    static func sample(_ empty: Bool) -> Journal {
        var j = Journal()
        if !empty {
            for (i,h) in [(0,-7.0),(2,-4),(1,-1.25)] { j.add(i,at:noon.addingTimeInterval(h*3600)) }
        }
        return j
    }
}

final class Book: ObservableObject {
    static let shared = Book()
    @Published var journal = Journal()
    @Published var ready = false
    @Published var failed = false
    private var action: AnyCancellable?
    private var writing = false
    private var pending = false
    private let key = "curve.v1"
    private init() {
        action = DM.tileActions.filter { $0.widget == "caffeine-curve" && $0.action == "add" }
            .receive(on:RunLoop.main).sink { [weak self] _ in
                self?.change { $0.add($0.quick,at:Date()) }
            }
        Task { await load() }
    }
    @MainActor func load() async {
        failed = false
        do {
            if let raw = try await DM.storageGet(key) { journal = try Journal.read(raw) }
            ready = true
        } catch { failed = true }
    }
    func change(_ update: (inout Journal)->Void) {
        guard ready else { return }
        update(&journal)
        pending = true
        if writing { return }
        writing = true
        Task { @MainActor in
            while pending {
                pending = false
                do {
                    let data = try JSONEncoder().encode(journal)
                    try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                    failed = false
                } catch { failed = true }
            }
            writing = false
        }
    }
}

func clockText(_ date: Date) -> String {
    let c = Calendar.current.dateComponents([.hour,.minute],from:date)
    return String(format:"%02d:%02d",c.hour!,c.minute!)
}
func relativeClock(_ date: Date, from now: Date) -> String {
    let cal = Calendar.current
    let days = cal.dateComponents([.day],from:cal.startOfDay(for:now),to:cal.startOfDay(for:date)).day ?? 0
    let prefix = days == 0 ? "" : days == 1 ? "Tomorrow " : days == -1 ? "Yesterday " : (days > 0 ? "+\(days)d " : "\(-days)d ago ")
    return prefix + clockText(date)
}
