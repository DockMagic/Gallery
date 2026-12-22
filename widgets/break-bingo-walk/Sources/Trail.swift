import DockMagicKit
import SwiftUI
import Combine

struct Trip: Codable, Equatable {
    var minutes = 30
    var end: Date?
    var quiet = false
    var from = 22
    var until = 8
    var alerts = true
    var last: Date?
    var peaks = 0
    var index = 0
    static let hints = [
        "Roll your shoulders slowly backward five times.",
        "Reach both arms overhead for two easy breaths.",
        "Open your hands wide, then relax your fingers.",
        "Gently tilt your head toward each shoulder.",
        "Stand tall and reach toward the sky.",
        "Circle each wrist slowly in both directions."
    ]
    var hint: String { Self.hints[index] }
    func today(_ now: Date, _ cal: Calendar = .current) -> Int {
        guard let last, cal.isDate(last, inSameDayAs: now) else { return 0 }
        return peaks
    }
    func seconds(_ now: Date) -> Double {
        min(Double(minutes*60),max(0,end?.timeIntervalSince(now) ?? Double(minutes*60)))
    }
    func remaining(_ now: Date) -> Int { Int(ceil(seconds(now)/60)) }
    func progress(_ now: Date) -> Double { 1 - seconds(now)/Double(minutes*60) }
    mutating func start(_ now: Date, _ cal: Calendar = .current) {
        if let end {
            guard now >= end else { return }
            peaks = today(now,cal)+1
            last = now
            index = (index+1)%Self.hints.count
        }
        end = now.addingTimeInterval(Double(minutes*60))
    }
    mutating func setMinutes(_ value: Int, at now: Date) {
        minutes = min(90,max(1,value))
        if let end, end > now { self.end = now.addingTimeInterval(Double(minutes*60)) }
    }
    func alertDate(_ cal: Calendar = .current) -> Date? {
        guard alerts, let end else { return nil }
        guard quiet else { return end }
        let h = cal.component(.hour,from:end)
        let muted = from < until ? (from..<until).contains(h) : h >= from || h < until
        return muted ? cal.nextDate(after:end,matching:DateComponents(hour:until,minute:0,second:0),matchingPolicy:.nextTime) : end
    }
    var encoded: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data:data,encoding:.utf8)
    }
    static func decode(_ s: String) -> Trip? {
        guard let t = try? JSONDecoder().decode(Self.self,from:Data(s.utf8)),
              (1...90).contains(t.minutes), (0...23).contains(t.from), (0...23).contains(t.until),
              t.from != t.until, hints.indices.contains(t.index), (0...99999999).contains(t.peaks),
              [t.end,t.last].compactMap({$0}).allSatisfy({abs($0.timeIntervalSince1970)<1e11}) else { return nil }
        return t
    }
    static func sample(_ mode: String?, _ date: Date) -> Trip {
        if mode == "Ready" { return Trip() }
        var t = Trip()
        t.end = date.addingTimeInterval(mode == "Camp" ? 0 : 738)
        t.quiet = true
        t.last = date
        t.peaks = 3
        return t
    }
}

@MainActor final class TrailLog: ObservableObject {
    static let shared = TrailLog()
    @Published var trip = Trip()
    @Published var ready = false
    @Published var warning = ""
    private let key = "stretch-trail"
    private var loading = false
    private var work: Task<Void,Never>?
    private var bag = Set<AnyCancellable>()
    private init() {
        DM.removals.filter { $0 == "stretch-trail" }.sink { _ in
            Task { @MainActor in
                let log = TrailLog.shared
                await log.load()
                log.change { $0.end = nil }
            }
        }.store(in:&bag)
        NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange).sink { _ in
            Task { @MainActor in
                let log = TrailLog.shared
                if log.ready { log.sync() }
            }
        }.store(in:&bag)
    }
    func load() async {
        guard !loading else { return }
        loading = true
        do {
            if let raw = try await DM.storageGet(key) {
                guard let saved = Trip.decode(raw) else {
                    warning = "Saved trail unreadable. Start a new climb."
                    ready = true
                    return
                }
                trip = saved
            }
            ready = true
            if trip.end != nil { sync() }
        } catch {
            warning = "Couldn’t load trail. Reopen to retry."
            loading = false
        }
    }
    func change(_ edit: (inout Trip)->Void) {
        guard ready else { return }
        var next = trip
        edit(&next)
        trip = next
        sync()
    }
    private func sync() {
        let previous = work
        let snapshot = trip
        work = Task {
            await previous?.value
            guard snapshot == trip else { return }
            var issue = ""
            do {
                if let value = snapshot.encoded { try await DM.storageSet(key,value) }
            } catch { issue = "Changes couldn’t be saved." }
            do {
                if let date = snapshot.alertDate(), date > Date() {
                    try await DM.scheduleNotification(id:key,title:"Stretch Trail · Camp reached",body:snapshot.hint,at:date)
                } else {
                    try await DM.cancelNotification(id:key)
                }
            } catch {
                if snapshot.alerts { issue = "Reminders off · Check notification access" }
                else { issue = "Couldn’t confirm reminder cancellation." }
            }
            warning = issue
        }
    }
}
