import Foundation
import Combine
import DockMagicKit

enum Lane: String, Codable, CaseIterable {
    case parked = "Parked", follow = "Follow-up", resolved = "Resolved", dropped = "Dropped"
}

func clean(_ s:String) -> String {
    s.components(separatedBy: .newlines.union(.controlCharacters)).joined(separator:" ").trimmingCharacters(in:.whitespacesAndNewlines)
}

struct Car: Codable, Identifiable, Equatable {
    var id = UUID()
    var topic: String
    var speaker: String
    var date: Date
    var lane: Lane = .parked
    var owner: String?
    var changed: Date?
    var paintIndex:Int?
    var paint:Int { (paintIndex ?? Int(id.uuid.0)) % 8 }
    var decision: String {
        if lane == .parked { return lane.rawValue }
        let plan = owner.map { "Assigned to " + $0 } ?? "Discuss next time"
        return lane == .follow ? plan : lane.rawValue + (owner == nil ? "" : " · " + plan)
    }
    func days(_ now:Date, _ calendar:Calendar = .current) -> Int {
        max(0, calendar.dateComponents([.day], from:date,to:now).day ?? 0)
    }
    func ticket(_ now: Date, _ calendar:Calendar = .current) -> Bool {
        lane == .parked && now > (calendar.date(byAdding:.day,value:14,to:date) ?? .distantFuture)
    }
    func age(_ now:Date) -> String {
        let n = days(now)
        if n == 0 { return "Today" }
        if n >= 730 { return "\(n / 365) years" }
        return n == 1 ? "1 day" : "\(n) days"
    }
}

struct Lot: Codable, Equatable {
    var cars:[Car] = []
    var topic = ""
    var speaker = ""
    var assigning:UUID?
    var recipient:String?
    var parked:[Car] { cars.filter { $0.lane == .parked } }
    // Keep the oldest space visible, plus the most recent arrivals.
    func spaces(_ capacity:Int) -> [Car] {
        guard capacity > 0 else { return [] }
        let ordered = parked.sorted { $0.date < $1.date }
        guard ordered.count > capacity, let first = ordered.first else { return ordered }
        return [first] + ordered.suffix(capacity - 1)
    }
    var oldest:Car? { parked.min { $0.date < $1.date } }
    var valid:Bool { !clean(topic).isEmpty && !clean(speaker).isEmpty }
    mutating func park(_ now:Date) -> UUID? {
        guard valid else { return nil }
        let used = Set(parked.map(\.paint))
        let visible = Set(spaces(4).map(\.paint))
        let paint = (0..<8).first { !used.contains($0) } ?? (0..<8).first { !visible.contains($0) } ?? 0
        let car = Car(topic:clean(topic),speaker:clean(speaker),date:now,paintIndex:paint)
        cars.insert(car,at:0)
        topic = ""
        speaker = ""
        return car.id
    }
    mutating func move(_ id:UUID, to lane:Lane, owner:String? = nil, now:Date = Date()) {
        guard let i = cars.firstIndex(where:{$0.id == id}), owner.map({!clean($0).isEmpty}) ?? true else { return }
        cars[i].lane = lane
        cars[i].changed = now
        if lane == .follow || lane == .parked { cars[i].owner = owner.map(clean) }
        if lane == .parked { cars[i].date = now }
        if assigning == id { assigning = nil; recipient = nil }
    }
    func report(_ now:Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier:"en_US_POSIX")
        fmt.dateFormat = "MMM d, yyyy"
        return (["Side Lot · " + fmt.string(from:now)] + Lane.allCases.compactMap { lane -> String? in
            let lines = cars.filter{$0.lane == lane}.map { car in
                let end = car.changed.map { " (\(fmt.string(from:$0)))" } ?? ""
                return "• \(car.topic) — \(car.speaker) · \(fmt.string(from:car.date)) · \(car.decision)" + end + (car.ticket(now) ? " · Over two weeks" : "")
            }
            return lines.isEmpty ? nil : lane.rawValue + "\n" + lines.joined(separator:"\n")
        }).joined(separator:"\n\n")
    }
    func encode() throws -> String {
        String(decoding:try JSONEncoder().encode(self),as:UTF8.self)
    }
    static func read(_ raw:String?) throws -> Lot {
        guard let raw else { return Lot() }
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        var lot:Lot
        if let old = try? decoder.decode([Car].self,from:data) { lot = Lot(cars:old) }
        else { lot = try decoder.decode(Lot.self,from:data) }
        guard Set(lot.cars.map(\.id)).count == lot.cars.count,
              lot.cars.allSatisfy({ !clean($0.topic).isEmpty && !clean($0.speaker).isEmpty &&
                $0.date >= Date.distantPast && $0.date <= Date.distantFuture &&
                abs($0.changed?.timeIntervalSince1970 ?? 0) < 1e12 }) else { throw Problem.invalid }
        var assigned = Set(lot.cars.compactMap(\.paintIndex))
        for i in lot.cars.indices where lot.cars[i].paintIndex == nil {
            let paint = (0..<8).first { !assigned.contains($0) } ?? i % 8
            lot.cars[i].paintIndex = paint
            assigned.insert(paint)
        }
        return lot
    }
    enum Problem:Error { case invalid }
    static func fits(_ raw:String) -> Bool { raw.utf8.count <= 490000 }
}

@MainActor final class Store: ObservableObject {
    static let shared = Store()
    @Published var lot = Lot()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var arrival:UUID?
    var checkLot:Bool { failed || unsaved }
    @Published var warning = ""
    private let key = "side-lot"
    private var writing = false
    private var pending:String?
    init() { load() }
    func load() {
        failed = false
        Task {
            do {
                lot = try Lot.read(try await DM.storageGet(key))
                ready = true
            } catch { failed = true }
        }
    }
    func edit(_ action:(inout Lot)->Void) {
        guard ready else { return }
        var next = lot
        action(&next)
        guard let raw = try? next.encode(), Lot.fits(raw) else {
            warning = "Change declined. Shorten the entry or remove closed items."
            return
        }
        if next.cars != lot.cars {
            let previous = Set(lot.parked.map(\.id))
            if let added = next.parked.first(where:{ !previous.contains($0.id) }) {
                arrival = added.id
            }
        }
        lot = next
        warning = ""
        pending = raw
        flush()
    }
    func flush() {
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while let raw = pending {
                pending = nil
                do { try await DM.storageSet(key,raw) }
                catch {
                    if pending == nil { pending = raw }
                    unsaved = true
                    return
                }
            }
            unsaved = false
        }
    }
}

extension Lot {
    static func sample(_ now:Date) -> Lot {
        Lot(cars:[
            Car(topic:"Can we share the workshop recording?",speaker:"Host",date:now,paintIndex:0),
            Car(topic:"Who owns the launch checklist?",speaker:"Design",date:now.addingTimeInterval(-262800),paintIndex:1),
            Car(topic:"Set a budget for the team day",speaker:"Operations",date:now.addingTimeInterval(-1386000),paintIndex:2),
            Car(topic:"Review the onboarding guide",speaker:"Support",date:now,lane:.follow,owner:"Design",paintIndex:3),
            Car(topic:"Pick a demo time",speaker:"Host",date:now,lane:.resolved,changed:now,paintIndex:4)
        ])
    }
}

extension Car {
    func nextChange(after now:Date, calendar:Calendar = .current) -> Date? {
        guard lane == .parked else { return nil }
        let elapsed = days(now,calendar)
        if elapsed == 14 && !ticket(now,calendar) {
            return calendar.date(byAdding:.day,value:14,to:date)?.addingTimeInterval(0.1)
        }
        let next = elapsed < 730 ? elapsed + 1 : (elapsed / 365 + 1) * 365
        guard let boundary = calendar.date(byAdding:.day,value:next,to:date),
              boundary > now else { return nil }
        return boundary
    }
}

func drivePosition(elapsed:TimeInterval, leaving:Bool) -> CGFloat {
    let fraction = min(1,max(0,elapsed / (leaving ? 0.38 : 0.42)))
    let distance = leaving ? fraction : 1 - fraction
    return CGFloat(distance * distance)
}
