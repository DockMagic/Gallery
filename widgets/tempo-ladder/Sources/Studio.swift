import Combine
import DockMagicKit
import Foundation

enum Phase { case loading, ready, unreadable, unsaved }

@MainActor
final class Studio: ObservableObject {
    static let shared = Studio()
    @Published private(set) var book = Notebook()
    @Published private(set) var phase: Phase = .loading
    @Published private(set) var playing = false
    @Published private(set) var previous: Passage?
    @Published var message: String?
    @Published var today = PracticeDay.local()
    private let track = ClickTrack()
    private var listeners = Set<AnyCancellable>()
    private var writing = false
    private var dirty = false
    private let file = "tempo-ladder.json"

    private init() {
        DM.removals.filter { $0 == "tempo-ladder" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.stop() }.store(in: &listeners)
        track.changes.receive(on: RunLoop.main).sink { [weak self] _ in
            guard let self, self.playing else { return }
            self.stop()
            self.message = "Audio output changed. Press Start when ready."
        }.store(in: &listeners)
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.dayChanged() }.store(in: &listeners)
        }
        Task { await load() }
    }

    private func dayChanged() {
        let day = PracticeDay.local()
        guard day != today else { return }
        today = day
        previous = nil
        if playing, var p = book.current {
            p.record(day)
            book.replace(p)
            save()
        }
    }

    func load() async {
        guard phase == .loading || phase == .unreadable else { return }
        phase = .loading
        do {
            book = try Notebook.read(try await DM.dataGet(file))
            phase = .ready
        } catch { phase = .unreadable }
    }

    // A single writer drains pending changes, including edits made during an await.
    func save() {
        guard phase == .ready || phase == .unsaved else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            do {
                while dirty {
                    dirty = false
                    try await DM.dataSet(file, book.encoded())
                }
                if phase == .unsaved { phase = .ready }
            } catch {
                phase = .unsaved
                stop()
            }
        }
    }

    func swing() -> Double { playing ? track.swing() : 0 }

    func stop() {
        if playing { track.stop() }
        playing = false
    }

    private func play(_ p: Passage) {
        guard let pattern = Rhythm(tempo: p.tempo, beats: p.settings.beats) else { return }
        do {
            try track.start(pattern)
            playing = true
            message = nil
        } catch {
            track.stop()
            playing = false
            message = "Audio unavailable. Check your output and retry."
        }
    }

    func toggle() {
        if playing { stop(); return }
        dayChanged()
        guard var p = book.current else { return }
        play(p)
        if playing {
            previous = nil
            p.record(today)
            book.replace(p)
            save()
        }
    }

    func rate(_ clean: Bool) {
        dayChanged()
        guard var p = book.current else { return }
        previous = p
        p.rate(clean: clean, on: today)
        apply(p)
    }

    func undo() {
        guard let p = previous else { return }
        previous = nil
        apply(p)
    }

    private func apply(_ p: Passage) {
        if playing && p.tempo != book.current?.tempo { play(p) }
        book.replace(p)
        save()
    }

    func select(_ id: UUID) {
        guard book.passages.contains(where: { $0.id == id }) else { return }
        stop()
        previous = nil
        message = nil
        book.selected = id
        save()
    }

    func form(_ value: Draft?) {
        if playing { stop() }
        message = nil
        book.draft = value
        save()
    }

    func commit() {
        previous = nil
        book.commit(book.draft ?? Draft())
        save()
    }

    static func example(_ name: String?, empty: Bool) -> Notebook {
        var book = Notebook()
        guard !empty else { return book }
        let settings = Settings(start: 60, goal: 120, step: 4, beats: 4)
        var p = Passage(name: "Spiccato · bars 17–24", settings: settings)
        let values = [68, 76, 80, 0, 92, 88, 96]
        let day = PracticeDay.local()
        p.history[PracticeDay.key(PracticeDay.offset(day, -10))] = 64
        for (i, value) in values.enumerated() where value > 0 {
            p.tempo = value
            p.record(PracticeDay.offset(day, i - 6))
        }
        p.streak = 2
        if name == "At goal" {
            p.tempo = 120
            p.streak = 0
            p.record(day)
        } else if name == "Fast tempo" {
            p.settings.goal = 300
            p.tempo = 288
            p.history = [:]
            p.record(day)
        } else if name == "Newly saved" {
            p = Passage(name: "Shifting exercise", settings: settings)
        }
        book.replace(p)
        if name == "Edit" { book.draft = Draft(p) }
        return book
    }
}
