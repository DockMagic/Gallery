import SwiftUI
import Combine
import DockMagicKit

@MainActor final class OrbitState: ObservableObject {
    static let shared = OrbitState()
    @Published var book = Ledger()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var alertError: String?
    @Published var today = Day()
    @Published var off: Set<UUID> = []
    private var loading = false
    private var writing = false
    private var dirty = false
    private var updating = false
    private var again = false
    private var calendarToken: AnyCancellable?
    private let key = "suborbit.v1"

    private init() {
        calendarToken = NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .merge(with: NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange))
            .receive(on:RunLoop.main).sink { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            }
    }
    func load() async {
        if ready { refresh(); return }
        if loading { return }
        loading = true
        failed = false
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet(key) {
                book = try JSONDecoder().decode(Ledger.self,from:Data(raw.utf8))
            }
            ready = true
            refresh()
        } catch { failed = true }
    }
    func refresh() {
        if today != Day() { today = Day() }
        guard ready else { return }
        if unsaved { save() }
        sync()
    }
    func save(syncAlerts: Bool = false) {
        guard ready else { return }
        if syncAlerts { sync() }
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    let data = try JSONEncoder().encode(book)
                    try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                    unsaved = false
                } catch { unsaved = true }
            }
        }
    }
    func sync() {
        again = true
        guard !updating else { return }
        updating = true
        Task {
            defer { updating = false }
            while again {
                again = false
                let wanted = book.alerts(now:Date())
                let before = book.scheduled
                var problem: String?
                for (id,old) in before where wanted[id] == nil {
                    do {
                        if old.at > Date() { try await DM.cancelNotification(id:id) }
                        book.scheduled[id] = nil
                    } catch { problem = "Couldn’t cancel all reminders. Retry" }
                }
                for (id,alert) in wanted.sorted(by:{ $0.value.at < $1.value.at })
                    where before[id] != alert && alert.at > Date() {
                    if again { break }
                    do {
                        try await DM.scheduleNotification(id:id,title:"Charge in two days",body:alert.body,at:alert.at)
                        book.scheduled[id] = alert
                    } catch DMError.permissionDenied {
                        problem = "Reminders off · Allow notifications, then retry"
                        break
                    } catch { problem = "Some reminders are pending. Retry"; break }
                }
                alertError = problem
                if before != book.scheduled { save() }
            }
        }
    }
}

extension Ledger {
    static func example(_ today: Day) -> Ledger {
        Ledger(plans:[
            Plan(name:"Cinema",price:1499,cycle:.monthly,start:today.plus(2),group:.media),
            Plan(name:"Cloud space",price:299,cycle:.monthly,start:today.plus(5),group:.storage),
            Plan(name:"Studio",price:2400,cycle:.monthly,start:today.plus(9),group:.tools),
            Plan(name:"Music",price:899,cycle:.monthly,start:today.plus(14),group:.media),
            Plan(name:"Yoga",price:5400,cycle:.quarterly,start:today.plus(21),group:.health),
            Plan(name:"Language lessons",price:9600,cycle:.yearly,start:today.plus(57),group:.learning),
            Plan(name:"Reading club",price:1200,cycle:.monthly,start:today.plus(28),group:.other)
        ])
    }
}
