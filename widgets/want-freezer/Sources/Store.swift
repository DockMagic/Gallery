import Foundation
import Combine
import DockMagicKit

@MainActor final class Store: ObservableObject {
    static let shared = Store()
    @Published var f = Freezer()
    @Published var now = Date()
    @Published var loaded = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var warning = ""
    private var loading = false, writing = false, syncing = false, again = false
    private var bag = Set<AnyCancellable>()
    private let key = "want-freezer"
    init() {
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main).sink { [weak self] _ in
                Task { @MainActor in self?.tick() }
            }.store(in:&bag)
        }
    }
    func tick() {
        now = Date()
        if loaded && !writing && !unsaved { sync() }
    }
    func load() async {
        guard !loaded, !loading else { return }
        loading = true
        failed = false
        do {
            if let s = try await DM.storageGet(key) { f = try Freezer.read(s) }
            loaded = true
            tick()
        } catch { failed = true }
        loading = false
    }
    func save() {
        guard loaded, !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            do {
                while true {
                    let snapshot = f
                    let data = try snapshot.encode()
                    guard data.utf8.count < 480000 else { throw Freezer.Failure.invalid }
                    try await DM.storageSet(key,data)
                    unsaved = false
                    if snapshot == f { break }
                }
                sync()
            } catch { unsaved = true }
        }
    }
    func sync() {
        if syncing { again = true; return }
        syncing = true
        Task {
            defer {
                syncing = false
                if again { again = false; sync() }
            }
            do {
                let ledger = key + "-alerts"
                var sent = Set<String>()
                if let s = try await DM.storageGet(ledger) { sent = Set(s.split(separator:",").map(String.init)) }
                let today = Date()
                let cal = Calendar.current
                var targets = [String:Date]()
                var later = false
                if f.alerts {
                    for cube in f.cubes where cube.left(today)>0 {
                        let date = cal.startOfDay(for:cube.due)
                        if date.timeIntervalSince(today)>2592000 { later = true; continue }
                        targets["wf-\(Int(date.timeIntervalSince1970))"] = date
                    }
                }
                for id in sent.subtracting(targets.keys) {
                    if let t = Double(id.dropFirst(3)), t > today.timeIntervalSince1970 {
                        try await DM.cancelNotification(id:id)
                    }
                    sent.remove(id)
                    try await DM.storageSet(ledger,sent.sorted().joined(separator:","))
                }
                for (id,date) in targets.sorted(by:{$0.value<$1.value}) where !sent.contains(id) {
                    try await DM.scheduleNotification(id:id,title:"Want Freezer",body:"Ice has thawed. Still want it?",at:date)
                    sent.insert(id)
                    try await DM.storageSet(ledger,sent.sorted().joined(separator:","))
                }
                warning = later ? "Long waits need the widget running within 30 days of thaw." : ""
            } catch {
                warning = f.alerts ? "Some alerts are off. Check notification access or retry." : "Couldn’t confirm cancellation. Retry."
            }
        }
    }
}
