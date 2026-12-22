import SwiftUI
import Combine
import DockMagicKit

struct WaterLog: Codable, Equatable {
    var goal = 2000, glass = 250, fish = 0, start = 9, end = 21
    var reminders = false
    var days = [String:[Int]]()
    static var calendar: Calendar { Calendar(identifier: .gregorian) }
    static func key(_ date: Date) -> String {
        let d = calendar.dateComponents([.year,.month,.day], from: date)
        return String(format:"%04d-%02d-%02d",d.year!,d.month!,d.day!)
    }
    static func week(_ date: Date) -> [Date] {
        (-6...0).compactMap { calendar.date(byAdding:.day,value:$0,to:date) }
    }
    func total(_ date: Date) -> Int { days[Self.key(date),default:[]].reduce(0,+) }
    func percent(_ date: Date) -> Int { min(100,100 * total(date) / goal) }
    mutating func record(_ date: Date, undo: Bool = false) {
        let k = Self.key(date)
        if undo { _ = days[k]?.popLast() }
        else if total(date)+glass <= 99999 {
            days[k,default:[]].append(glass)
            let keys = Set(Self.week(date).map(Self.key))
            days = days.filter { keys.contains($0.key) }
        }
    }
    var hours: Set<Int> { reminders ? Set(stride(from:start,through:end,by:3)) : [] }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func parse(_ raw: String?) throws -> Self {
        guard let raw else { return Self() }
        let v = try JSONDecoder().decode(Self.self,from:Data(raw.utf8))
        guard (100...10000).contains(v.goal), (25...1000).contains(v.glass),
              (0...3).contains(v.fish), (0...23).contains(v.start), (v.start...23).contains(v.end),
              v.days.count <= 7, v.days.values.allSatisfy({ $0.count <= 4000 && $0.allSatisfy { (25...1000).contains($0) } && $0.reduce(0,+)<=99999 })
        else { throw CocoaError(.coderReadCorrupt) }
        return v
    }
    static func sample(_ date: Date, empty: Bool, full: Bool) -> Self {
        var v = Self()
        if !empty {
            for (d,n) in zip(week(date),[3,8,6,4,9,7,full ? 8 : 5]) {
                v.days[key(d)] = Array(repeating:250,count:n)
            }
            v.reminders = true
        }
        return v
    }
}

final class Reef: ObservableObject {
    static let shared = Reef()
    @Published var log = WaterLog()
    @Published var ready = false
    @Published var error = ""
    @Published var splash = Date.distantPast
    private var bag = Set<AnyCancellable>()
    private var writing = false
    private var scheduled = Set<Int>()
    private init() {
        DM.tileActions.filter { $0.widget == "fish-hydration" && $0.action == "drink" }
            .receive(on:RunLoop.main).sink { [weak self] _ in self?.drink() }.store(in:&bag)
        NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }.store(in:&bag)
        Task { await load() }
    }
    @MainActor func load() async {
        do {
            log = try WaterLog.parse(try await DM.storageGet("reef1"))
            scheduled = log.hours
            ready = true
            error = ""
        } catch { self.error = "Couldn’t load your tank. Retry" }
    }
    func drink(_ undo: Bool = false) {
        guard ready else { return }
        log.record(Date(),undo:undo)
        if !undo { splash = Date() }
        save()
    }
    func save() {
        guard ready, !writing else { return }
        writing = true
        Task { await flush() }
    }
    @MainActor private func flush() async {
        defer { writing = false }
        error = ""
        while true {
            let snapshot = log
            do {
                for h in scheduled.subtracting(snapshot.hours) {
                    try await DM.cancelNotification(id:"reef-\(h)")
                    scheduled.remove(h)
                }
                for h in snapshot.hours.subtracting(scheduled) {
                    try await DM.scheduleDailyNotification(id:"reef-\(h)",title:"Fish Hydration",body:"Time for a glass of water?",hour:h,minute:0)
                    scheduled.insert(h)
                }
            } catch {
                log.reminders = false
                self.error = "Reminders off. Check notification access."
                for h in scheduled {
                    do { try await DM.cancelNotification(id:"reef-\(h)"); scheduled.remove(h) }
                    catch { self.error = "Couldn’t cancel reminders. Retry" }
                }
            }
            let current = log
            if current.hours != scheduled && current.reminders { continue }
            do { try await DM.storageSet("reef1",try current.encoded()) }
            catch { self.error = "Couldn’t save changes. Retry" }
            if current == log { break }
        }
    }
}
