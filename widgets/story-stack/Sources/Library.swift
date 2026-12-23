import SwiftUI
import Combine
import DockMagicKit

enum ShelfState { case loading, ready, failed }

struct StoryArchive {
    private(set) var ready = false
    private(set) var journal = Journal()

    mutating func read(_ data: Data?) throws {
        ready = false
        if let data { journal = try JSONDecoder().decode(Journal.self, from: data) }
        else { journal = Journal() }
        ready = true
    }

    mutating func stage(_ value: Journal) -> Bool {
        guard ready else { return false }
        journal = value
        return true
    }

    func save() throws -> Data {
        guard ready else { throw JournalError.invalid }
        return try journal.encoded()
    }
}

@MainActor
final class Library: ObservableObject {
    static let shared = Library()
    @Published private(set) var state = ShelfState.loading
    @Published private(set) var archive = StoryArchive()
    @Published private(set) var today = StoryRules.day(Date())
    @Published private(set) var stats = StoryStats(Journal(), today: StoryRules.day(Date()))
    @Published private(set) var issue: String?
    @Published private(set) var drop = UUID()
    private var writing = false
    private var dirty = false
    private let file = "story-stack.json"
    private var bag = Set<AnyCancellable>()
    var journal: Journal { archive.journal }

    private init() {
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.updateDay() }.store(in: &bag)
        }
        Task { await load() }
    }

    func updateDay() {
        let day = StoryRules.day(Date())
        if day != today {
            today = day
            stats = StoryStats(journal, today: day)
        }
    }

    func load() async {
        guard !archive.ready else { return }
        state = .loading
        do {
            let bytes = try await DM.dataGet(file)
            try archive.read(bytes)
            stats = StoryStats(journal, today: today)
            state = .ready
        } catch { state = .failed }
    }

    func commit(_ next: Journal, recount: Bool = true, falling: Bool = false) {
        guard archive.ready else { return }
        if next.entries.count >= journal.entries.count {
            // Reserve space for a draft even when a library is very large.
            if next.entries.count > 300, (try? next.encoded().count) ?? Int.max > 4_830_000 {
                issue = "No space for this change. Remove an older reading."
                return
            }
        }
        guard archive.stage(next) else { return }
        if recount { stats = StoryStats(next, today: today) }
        if falling { drop = UUID() }
        dirty = true
        persist()
    }

    func persist() {
        guard archive.ready, !writing, dirty else { return }
        writing = true
        Task {
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    let data = try archive.save()
                    try await DM.dataSet(file, data)
                    issue = nil
                } catch {
                    dirty = true
                    issue = "Changes aren’t saved. Keep Story Stack open and retry."
                    break
                }
            }
        }
    }
}

struct StoryFace {
    var state: ShelfState
    var journal: Journal
    var today: Int
    var stats: StoryStats
    var issue: String?

    @MainActor init(_ model: Library, preview: Bool, state requested: PreviewState?, example: String?) {
        if !preview {
            state = model.state
            journal = model.journal
            today = model.today
            stats = model.stats
            issue = model.issue
            return
        }
        today = 20260203
        state = requested == .failed ? .failed : requested == .loading ? .loading : .ready
        var sample = Journal()
        if requested != .empty && state == .ready {
            let titles = ["Fox & Fern", "The Blue Kite", "Little Ember", "A Pocket of Stars", "Moon Boat", "Little Ember", "Fox & Fern", "Moon Boat"]
            sample.goal = example == "Goal reached" ? 32 : 100
            let count = example == "First book" ? 1 : 42
            for i in (0..<count).reversed() {
                let d = StoryRules.shift(today, days: -(i < 6 ? i : i + i / 3)) ?? today
                sample.entries.append(Reading(title: titles[i % titles.count], day: d))
            }
            if count > 1 { sample.pins.insert(StoryRules.key("The Blue Kite")) }
            if example == "Edit reading", let item = sample.entries.last { sample.draft.begin(item) }
            if example == "Goal" { sample.draft.goal = "1,000" }
        }
        journal = sample
        stats = StoryStats(sample, today: today)
    }
}
