import SwiftUI
import Combine
import DockMagicKit

@MainActor
final class Notebook: ObservableObject {
    static let shared = Notebook()
    @Published private(set) var book = Book()
    @Published var ready = false
    @Published var storageIssue = ""
    @Published var alertIssue = ""
    private let key = "block-ruler-v1"
    private var loading = false
    private let typedName = PassthroughSubject<Void,Never>()
    private var awaitingName = false
    private var writing = false
    private var dirty = false
    private var observing = Set<AnyCancellable>()
    private var pendingDay = ""
    private var limited = false
    private var preview = false

    init(example: Book? = nil) {
        if let example {
            preview = true
            book = example
            ready = true
            return
        }
        typedName.debounce(for:.milliseconds(550),scheduler: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.awaitingName else { return }
                    self.update { _ in }
                }
            }.store(in:&observing)
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for: event).receive(on: RunLoop.main)
                .sink { [weak self] _ in Task { @MainActor in self?.refresh(force: true) } }
                .store(in: &observing)
        }
    }

    func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet(key) { book = try Book.decode(raw) }
            ready = true
            storageIssue = ""
            refresh(force: true)
        } catch {
            storageIssue = "Couldn’t open saved plans. Reopen to retry."
        }
    }

    func refresh(force: Bool = false) {
        guard ready, !preview else { return }
        let today = Scale.key(.now)
        if force || today != pendingDay || (limited && book.scheduled.values.contains { $0.at <= Date() }) {
            pendingDay = today
            update { $0.days = $0.days.filter { $0.key >= today } }
        }
    }

    func update(typing: Bool = false, _ change: (inout Book) -> Void) {
        guard ready else { return }
        var next = book
        change(&next)
        book = next
        guard !preview else { return }
        awaitingName = typing
        if typing { typedName.send() }
        dirty = true
        guard !writing else { return }
        writing = true
        Task { await flush() }
    }

    // Serialize snapshots so rapid edits cannot overwrite a later keystroke.
    private func flush() async {
        defer { writing = false }
        while dirty {
            dirty = false
            do {
                try await DM.storageSet(key, book.encoded())
                storageIssue = ""
                if dirty || awaitingName { continue }
                try await syncAlerts()
            } catch {
                storageIssue = "Changes not saved. Edit again to retry."
            }
        }
    }

    private func syncAlerts() async throws {
        let now = Date()
        let all = book.reminders(at: now)
        limited = all.count > 40
        let wanted = Dictionary(uniqueKeysWithValues: all.prefix(40).map { ($0.id, $0) })
        let old = book.scheduled
        var actual = old
        var issue = ""
        do {
            for (id, item) in old where wanted[id] != item {
                if item.at > now { try await DM.cancelNotification(id: id) }
                actual[id] = nil
            }
            for item in all.prefix(40) where actual[item.id] == nil {
                if dirty { break }
                try await DM.scheduleNotification(id: item.id, title: item.title, body: item.body, at: item.at)
                actual[item.id] = item
            }
        } catch {
            issue = book.alerts ? "Some alerts are off. Check notification access." : "Couldn’t cancel alerts. Check access."
        }
        if actual != old {
            book.scheduled = actual
            try await DM.storageSet(key, book.encoded())
        }
        alertIssue = issue.isEmpty && limited ? "Only the next 40 alerts are queued." : issue
    }
}

extension Book {
    static var sampleTime: Date { Scale.instant("2026-06-18", 15)! }
    static func example(empty: Bool, next: Bool) -> Book {
        if empty { return Book() }
        let blocks = [
            Block(start: 3, end: 7, name: "Walk", kind: .personal),
            Block(start: 8, end: 11, name: "Sync", kind: .meeting),
            Block(start: 12, end: 22, name: "Sketch studies"),
            Block(start: 23, end: 28, name: "Lunch", kind: .pause),
            Block(start: 32, end: 39, name: "Desk crit", kind: .meeting),
            Block(start: 40, end: 49, name: "Draw plans"),
            Block(start: 51, end: 55, name: "Run", kind: .pause),
            Block(start: 56, end: 62, name: "Reading", kind: .personal)
        ]
        var book = Book()
        book.days[Scale.key(sampleTime)] = next ? Array(blocks.dropFirst(3)) : blocks
        book.sheets = [Sheet(name: "Studio day", blocks: blocks),
                       Sheet(name: "Quiet morning", blocks: Array(blocks.prefix(3)))]
        book.days[Scale.key(sampleTime,1)] = blocks.prefix(4).map { $0.copy() }
        return book
    }
}
