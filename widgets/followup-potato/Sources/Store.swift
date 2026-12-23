import Combine
import SwiftUI
import DockMagicKit

enum Phase { case loading, ready, failed }
struct Flight: Equatable {
    let id = UUID()
    let potato: Potato
    let to: String
}

final class Pantry: ObservableObject {
    static let shared = Pantry()
    static let key = "hot-potato.actions"
    @Published private(set) var phase = Phase.loading
    @Published private(set) var book = Book()
    @Published private(set) var today = Day()
    @Published private(set) var problem: String?
    @Published private(set) var flight: Flight?
    private var ledger = Ledger()
    private var observers = Set<AnyCancellable>()
    private var writing = false
    private var pending: String?
    private let preview: Bool

    private init() {
        preview = false
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main)
                .sink { [weak self] _ in self?.checkDay() }.store(in:&observers)
        }
        Task { await load() }
    }
    init(sample state: PreviewState?, example:String?) {
        preview = true
        if state == .loading { return }
        if state == .failed { phase = .failed; return }
        phase = .ready
        if state == .empty { return }
        let now = Day(2026,6,18) ?? Day()
        today = now
        let offset = example == "All on track" ? 6 : 0
        book.items = [
            Potato(owner:"Sam",title:"Send the quote",meeting:"Studio check-in",due:now.plus(offset-3),
                   trail:[Handoff(from:"Jo",to:"Sam",day:now.plus(-5))]),
            Potato(owner:"Riley",title:"Confirm the print run",meeting:"Launch planning",due:now.plus(offset-1)),
            Potato(owner:"Sam",title:"Share the revised budget",meeting:"Studio check-in",due:now.plus(offset)),
            Potato(owner:"Jo",title:"Book the workshop space",meeting:"Team offsite",due:now.plus(2)),
            Potato(owner:"Sam",title:"Gather references",meeting:"Design review",due:now.plus(-1),finished:now.plus(-2))
        ]
    }
    func checkDay() {
        guard !preview else { return }
        let now = Day()
        if today != now { today = now }
    }
    @MainActor func load() async {
        guard !preview, !ledger.ready else { return }
        phase = .loading
        do {
            let value = try await DM.storageGet(Self.key)
            book = try ledger.read(value)
            checkDay()
            phase = .ready
        } catch { phase = .failed }
    }
    @discardableResult
    func change(_ update:(inout Book) -> Void) -> Bool {
        guard phase == .ready else { return false }
        var next = book
        update(&next)
        if preview { book = next; return true }
        do {
            let encoded = try ledger.save(next)
            book = next
            problem = nil
            pending = encoded
            flush()
            return true
        } catch {
            problem = (error as? Issue)?.message ?? "Could not prepare these changes."
            return false
        }
    }
    func retry() {
        if pending != nil { flush() }
        else { problem = nil }
    }
    private func flush() {
        guard !writing, ledger.ready else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while let text = pending {
                pending = nil
                do {
                    try await DM.storageSet(Self.key,text)
                    problem = nil
                } catch {
                    if pending == nil { pending = text }
                    problem = "Changes are only in memory. Retry saving before quitting."
                    return
                }
            }
        }
    }
    func toss(_ p:Potato,to name:String,reduce:Bool) {
        guard !reduce else { return }
        let event = Flight(potato:p,to:name)
        flight = event
        Task { @MainActor in
            try? await Task.sleep(for:.seconds(CatchPose.duration + 0.20))
            if flight?.id == event.id { flight = nil }
        }
    }
}
