import Foundation
import Combine
import DockMagicKit

struct Slide: Codable, Equatable, Identifiable {
    var item: Experiment
    var count: Int
    var id: String { item.notation }
}

struct Notebook: Codable, Equatable {
    var draft = Experiment()
    var saved = [Slide]()

    mutating func save(_ reading: Reading) {
        guard reading.error == nil, !draft.pattern.isEmpty else { return }
        let slide = Slide(item: draft, count: reading.count)
        saved.removeAll { $0.id == slide.id }
        saved.insert(slide, at: 0)
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func decode(_ source: String) throws -> Notebook {
        try JSONDecoder().decode(Notebook.self, from: Data(source.utf8))
    }
}

enum Panel: String, CaseIterable {
    case captures = "Captures", breakdown = "Breakdown", replace = "Replace", reference = "Cheat sheet", saved = "Saved"
}
final class Lab: ObservableObject {
    static let shared = Lab()
    enum Phase { case ready, loading, failed }
    @Published private(set) var phase = Phase.loading
    @Published private(set) var book = Notebook()
    @Published private(set) var reading = Reading()
    @Published private(set) var breakdown = Breakdown(Experiment())
    @Published private(set) var busy = false
    private(set) var previousCount = 0
    @Published var selected = 0
    @Published var panel = Panel.captures
    @Published var warning: String?
    var item: Experiment { book.draft }
    var last: Slide? { book.saved.first }
    var canSave: Bool { phase == .ready && !busy && reading.error == nil && !item.pattern.isEmpty }
    private var pendingWrite: Task<Void, Never>?
    private var search: Task<Void, Never>?
    private let key = "lens-notebook-v1"

    private init() { Task { @MainActor in await load() } }
    init(preview state: PreviewState?, example: String? = nil) {
        if state == .loading { return }
        if state == .failed { phase = .failed; return }
        phase = .ready
        if state == .empty { return }
        for sample in Experiment.samples.reversed() {
            book.draft = sample
            reading = Reading.scan(sample)
            book.save(reading)
        }
        if example == "Long pattern" {
            book.draft = Experiment(pattern: #"(?<letter>[a-z])"#, text: String(repeating: "a", count: 1234))
            reading = Reading.scan(item)
            book.save(reading)
        }
        if example == "Invalid" {
            book.draft.pattern = "[a-"
            reading = Reading.scan(item)
        }
        breakdown = Breakdown(item)
        panel = Panel(rawValue: example ?? "") ?? .captures
    }

    @MainActor func load() async {
        phase = .loading
        do {
            if let data = try await DM.storageGet(key) { book = try Notebook.decode(data) }
            phase = .ready
            analyze()
        } catch { phase = .failed }
    }

    func edit(_ value: Experiment) {
        guard phase == .ready, value != item else { return }
        guard value.pattern.utf8.count <= 2048, value.template.utf8.count <= 2048, value.text.utf8.count <= 24576 else {
            warning = "Edit too large. Use 2 KB per pattern or replacement and 24 KB of text."
            return
        }
        let old = item
        book.draft = value
        persist()
        if old.text != value.text || old.pattern != value.pattern || old.flags != value.flags { analyze() }
    }
    func toggle(_ flag: Flag) {
        var next = item
        if !next.flags.insert(flag).inserted { next.flags.remove(flag) }
        edit(next)
    }

    private func analyze() {
        search?.cancel()
        selected = 0
        if !busy { previousCount = reading.count }
        reading = Reading()
        let input = item
        breakdown = Breakdown(input)
        busy = !input.pattern.isEmpty
        guard busy else { return }
        search = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .milliseconds(65)) } catch { return }
            let worker = Task.detached(priority: .userInitiated) { Reading.scan(input, cancelled: { Task.isCancelled }) }
            let result = await withTaskCancellationHandler { await worker.value } onCancel: { worker.cancel() }
            guard !Task.isCancelled else { return }
            self?.reading = result
            self?.busy = false
        }
    }

    func step(_ delta: Int) {
        let n = reading.count
        if n > 0 { selected = (selected + delta + n) % n }
    }

    func save() {
        guard canSave else { return }
        var next = book
        next.save(reading)
        guard let size = try? next.encoded().utf8.count, size <= 290000 else {
            warning = "Library full. Remove a saved pattern or shorten the test text."
            return
        }
        book = next
        persist()
    }
    func remove(_ slide: Slide) {
        book.saved.removeAll { $0.id == slide.id }
        persist()
    }
    func retryWrite() { persist() }
    private func persist() {
        warning = nil
        // Serialize writes and coalesce edits while the previous write is in flight.
        guard pendingWrite == nil else { return }
        pendingWrite = Task { @MainActor in
            defer { pendingWrite = nil }
            do {
                while true {
                    let snapshot = book
                    try await DM.storageSet(key, try snapshot.encoded())
                    if snapshot == book { break }
                }
            } catch { warning = "Local changes could not be saved." }
        }
    }
}
