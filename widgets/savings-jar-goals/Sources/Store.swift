import SwiftUI
import DockMagicKit
import Combine

struct Drop: Identifiable {
    let id = UUID()
    let jar: UUID
    let start: Double
    let deposit: Bool
    let finish: Bool
    let time = Date()
}

final class JarStore: ObservableObject {
    static let shared = JarStore()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    @Published var book = Ledger() {
        didSet { if ready && !preview { save() } }
    }
    @Published var drop: Drop?
    private let preview: Bool
    private var writing = false
    private var dirty = false
    private let key = "jars.json"

    private init() {
        preview = false
        Task { await load() }
    }
    @MainActor func load() async {
        guard !ready else { return }
        failed = false
        do {
            if let data = try await DM.dataGet(key) { book = try Ledger.read(data) }
            ready = true
        } catch { failed = true }
    }
    // Coalesce keystrokes during a write. Only one snapshot is ever in flight.
    func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    try await DM.dataSet(key, book.encoded())
                    unsaved = false
                } catch { unsaved = true }
            }
        }
    }
    func submit() {
        var next = book
        let before = book.focus
        let deposit = book.draft.page == .deposit
        guard next.apply() else { return }
        if let jar = next.focus, before?.id == jar.id, let old = before {
            let finish = old.fill < 1 && jar.fill == 1
            if deposit || finish || book.draft.page == .withdraw {
                drop = Drop(jar: jar.id, start: old.fill, deposit: deposit, finish: finish)
            }
        }
        book = next
    }

    init(state: PreviewState, example: String?) {
        preview = true
        failed = state == .failed
        ready = !failed && state != .loading
        guard ready && state != .empty else { return }
        let now = Date()
        func due(_ days: Int) -> Day { Day(Day.calendar.date(byAdding: .day, value: days, to: now) ?? now) }
        var trip = Jar(label: "Kyoto trip", target: 250000, due: due(84))
        var camera = Jar(label: "Film camera", target: 80000, due: due(70))
        var bike = Jar(label: "City bike", target: 65000)
        _ = trip.record(140000, at: now.addingTimeInterval(-345600))
        _ = camera.record(30000, at: now.addingTimeInterval(-259200))
        _ = bike.record(65000, at: now.addingTimeInterval(-172800))
        _ = camera.record(-2000, at: now.addingTimeInterval(-86400))
        _ = trip.record(20000, at: now)
        book = Ledger(jars: [trip,camera,bike], selected: trip.id)
        switch example {
        case "History": book.open(.history)
        case "Full": book.selected = bike.id
        case "Deposit": book.open(.deposit); book.draft.number = "75"
        case "Edit": book.open(.edit)
        default: break
        }
    }
}
