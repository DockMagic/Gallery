import DockMagicKit
import SwiftUI
import Combine

enum Phase { case loading, ready, failed }

@MainActor final class Studio: ObservableObject {
    static let shared = Studio()
    @Published private(set) var book = Book()
    @Published var phase = Phase.loading
    @Published var today = Day.today
    @Published var saveError = ""
    @Published var alertError = ""
    @Published var selected: UUID?
    @Published var monthView = false
    @Published var copied: UUID?
    var current: Job? { book.jobs.first{$0.id == selected} ?? book.next ?? book.jobs.first }
    private var subscriptions = Set<AnyCancellable>()
    private var busy = false, dirty = false, reconcile = false
    private var storage = LedgerStorage()
    private let key = "commission-book"
    private var preview = false
    private init() {
        for event in [NSNotification.Name.NSCalendarDayChanged, NSNotification.Name.NSSystemTimeZoneDidChange, NSApplication.didBecomeActiveNotification] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main)
                .sink { [weak self] _ in self?.refresh() }.store(in:&subscriptions)
        }
        Task { await load() }
    }
    func load() async {
        guard phase != .ready, !preview else { return }
        phase = .loading
        do {
            let value = try await DM.storageGet(key)
            book = try storage.read(value)
            phase = .ready
            refresh()
        } catch { phase = .failed }
    }
    func refresh() {
        guard !preview, phase == .ready else { return }
        if today != Day.today { today = Day.today }
        if !book.scheduled.isEmpty || book.jobs.contains(where:{$0.alert != nil}) {
            reconcile = true
            flush()
        }
    }
    func change(_ mutate: (inout Book)->Void) {
        guard phase == .ready, !preview else { return }
        var revised = book
        mutate(&revised)
        if revised.jobs != book.jobs {
            copied = nil
            reconcile = true
        }
        book = revised
        retry()
    }
    func retry() {
        guard phase == .ready, !preview else { return }
        dirty = true
        flush()
    }
    private func flush() {
        guard !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            while dirty || reconcile {
                if dirty {
                    dirty = false
                    do {
                        try await DM.storageSet(key,try storage.save(book))
                        saveError = ""
                    } catch {
                        if dirty { continue }
                        saveError = (error as? Problem)?.errorDescription ?? "Changes aren’t saved. Please retry."
                        break
                    }
                } else {
                    reconcile = false
                    await syncAlerts()
                }
            }
        }
    }
    private func syncAlerts() async {
        let now = Date()
        let eligible = book.jobs.filter { job in
            guard let date = job.alert else { return false }
            return date > now && date.timeIntervalSince(now) < 30*86400
        }.sorted{$0.due < $1.due}
        var targets: [String:Date] = [:]
        for job in eligible.prefix(40) { targets[job.id.uuidString] = job.alert }
        var warning = eligible.count > 40 ? "Only the first 40 upcoming alerts can be scheduled." : ""
        for (id,time) in book.scheduled where targets[id] != time {
            do {
                if time > now { try await DM.cancelNotification(id:id) }
                book.scheduled[id] = nil
                dirty = true
            } catch { warning = "Couldn’t cancel an alert. Check notification access." }
        }
        for job in eligible.prefix(40) {
            let id = job.id.uuidString
            guard let time = targets[id], book.scheduled[id] != time else { continue }
            do {
                try await DM.scheduleNotification(id:id,title:"Commissions",body:"A portrait is due in three days, on \(job.due.short). Check your rack.",at:time)
                book.scheduled[id] = time
                dirty = true
            } catch {
                warning = "Some reminders are off. Check notification access."
                break
            }
        }
        alertError = warning
    }
    func reminderNote(_ job: Job) -> String {
        guard let when = job.alert else { return "Three days before, at 9 AM" }
        if when <= Date() { return "The reminder date has passed." }
        if book.scheduled[job.id.uuidString] == when { return "Scheduled for \(Day(when).short) at 9 AM" }
        if when.timeIntervalSinceNow >= 30*86400 { return "Open within 30 days of \(Day(when).short) to schedule." }
        return alertError.isEmpty ? "Scheduling reminder…" : "Reminder off"
    }
    func copy(_ job: Job) async {
        do { try await DM.copy(job.update); copyFailed=nil; copied = job.id }
        catch { copied=nil; copyFailed = job.id }
    }
    @Published var copyFailed: UUID?

    init(state: PreviewState?, example: String?) {
        preview = true
        phase = .ready
        switch state {
        case .loading: phase = .loading; return
        case .failed: phase = .failed; return
        case .empty: return
        default: break
        }
        let names = ["Ada","Milo","June","Iris","Theo","Nora","Lou","Rose","Oli","Fern"]
        let sizes = ["18 × 24 in","24 × 30 in","12 × 16 in","16 × 20 in","24 × 24 in","30 × 24 in"]
        for (i,row) in [3,0,1,2,3,4,5,1,0,5].enumerated() {
            var job = Job(client:names[i],details:i == 0 ? "Window light • oil on linen" : "Studio portrait",size:sizes[i%6],price:i == 0 ? 85000 : 40000,deposit:i == 0 ? 30000 : 20000,due:today.adding(i == 0 && example == "Overdue" ? -2 : 3+i*2),stage:Stage.allCases[row],used:i == 0 ? 1 : 0,agreed:3)
            if row >= 4 { job.deposit = job.price }
            book.jobs.append(job)
        }
        if example == "Busy shelf" {
            book.jobs[0].client = "Alexandria Meadow"
            book.jobs[0].price = Amount.limit
            book.jobs[0].further = 1020
            book.jobs[0].due = today
            for i in 1...6 { book.jobs[i].stage = .painting }
        }
        if example == "Finished balance" || example == "Paid next" {
            var finished = book.jobs[0]
            finished.stage = .done
            var paid = book.jobs[1]
            paid.deposit = paid.price
            book.jobs = example == "Paid next" ? [paid,finished] : [finished]
        }
        monthView = example == "Month"
        if example == "Edit" { book.draft = book.next.map(Draft.init) }
    }
}
