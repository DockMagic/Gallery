import SwiftUI
import Combine
import DockMagicKit

struct Drawer: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var group = ""
    var text = ""

    var valid: Bool { !title.cleaned.isEmpty && !text.cleaned.isEmpty }
    func matches(_ terms: [String]) -> Bool {
        terms.allSatisfy { term in
            [title, group, text].contains { $0.range(of: term, options: [.diacriticInsensitive, .caseInsensitive]) != nil }
        }
    }
}

extension String {
    var cleaned: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

struct Shelf: Identifiable {
    var id: String
    var drawers: [Drawer]
}

struct Cabinet: Codable, Equatable {
    var items: [Drawer] = []
    var star: UUID?
    var last: UUID?
    var draft: Drawer?

    var favourite: Drawer? { items.first { $0.id == star } ?? items.first }
    var recent: Drawer? { items.first { $0.id == last } }

    func shelves(_ query: String) -> [Shelf] {
        let terms = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        var order = [String]()
        var groups = [String: [Drawer]]()
        for d in items where d.matches(terms) {
            if groups[d.group] == nil { order.append(d.group) }
            groups[d.group, default: []].append(d)
        }
        return order.map { Shelf(id: $0, drawers: groups[$0] ?? []) }
    }

    mutating func commit() {
        guard var d = draft, d.valid else { return }
        d.title = d.title.cleaned
        let name = d.group.cleaned.isEmpty ? "General" : d.group.cleaned
        d.group = items.first { $0.group.caseInsensitiveCompare(name) == .orderedSame }?.group ?? name
        if let i = items.firstIndex(where: { $0.id == d.id }) { items[i] = d }
        else { items.append(d) }
        star = favourite?.id
        draft = nil
    }

    mutating func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
        if last == id { last = nil }
        star = favourite?.id
        if draft?.id == id { draft = nil }
    }

    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }

    static func decode(_ data: String?) throws -> Cabinet {
        guard let data else { return Cabinet() }
        return try JSONDecoder().decode(Cabinet.self, from: Data(data.utf8))
    }

    static let example: Cabinet = {
        var book = Cabinet(items: [
            Drawer(title: "Reply", group: "Everyday", text: "Thanks for reaching out! I’ll get back to you shortly."),
            Drawer(title: "Sign-off", group: "Everyday", text: "With warm regards,"),
            Drawer(title: "Thank you", group: "Everyday", text: "Thank you for taking the time to help."),
            Drawer(title: "Meeting link", group: "Work", text: "Join the meeting at https://example.org/room"),
            Drawer(title: "Follow-up", group: "Work", text: "Just checking in. Do you have any updates?"),
            Drawer(title: "Agenda", group: "Work", text: "Progress so far\nOpen questions\nNext steps")
        ])
        book.star = book.items[3].id
        book.last = book.items[0].id
        return book
    }()
}

// Each group starts a new row, even when the preceding row is incomplete.
struct DrawerGrid {
    var shelves: [Shelf]
    var columns: Int
    var rows: [[Drawer]] {
        shelves.flatMap { shelf in
            stride(from: 0, to: shelf.drawers.count, by: columns).map { i in
                Array(shelf.drawers.dropFirst(i).prefix(columns))
            }
        }
    }
    func move(_ id: UUID?, dx: Int, dy: Int) -> UUID? {
        let grid = rows
        for (r, row) in grid.enumerated() {
            guard let col = row.firstIndex(where: { $0.id == id }) else { continue }
            let target = grid[min(max(r + dy, 0), grid.count - 1)]
            return target[min(max(col + dx, 0), target.count - 1)].id
        }
        return grid.first?.first?.id
    }
}

enum CabinetPhase { case loading, ready, failed }

final class DrawerStore: ObservableObject {
    static let shared = DrawerStore()
    static let key = "cabinet-v1"
    @Published private(set) var book = Cabinet()
    @Published private(set) var phase = CabinetPhase.loading
    @Published private(set) var saveFailed = false
    @Published private(set) var feedback: String?
    @Published private(set) var copied: CopyEvent?
    private var dismissal: Task<Void, Never>?
    private var actions: AnyCancellable?
    private var writing = false
    private var dirty = false
    private var copying = false

    private init() {
        actions = DM.tileActions.filter { $0.widget == "snippet-drawers" && $0.action == "favourite" }
            .receive(on: RunLoop.main).sink { [weak self] _ in
                guard let self, let item = self.book.favourite else { return }
                self.copy(item, from: .tile)
            }
        Task { await load() }
    }

    @MainActor func load() async {
        phase = .loading
        do {
            book = try Cabinet.decode(await DM.storageGet(Self.key))
            phase = .ready
        } catch { phase = .failed }
    }

    func update(_ change: (inout Cabinet) -> Void) {
        guard phase == .ready else { return }
        var next = book
        change(&next)
        guard next != book else { return }
        if copied?.source == .tile && next.star != book.star { copied = nil }
        book = next
        save()
    }

    // One writer coalesces edits made while the previous snapshot is in flight.
    func save() {
        guard phase == .ready else { return }
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(Self.key, book.encoded())
                    saveFailed = false
                } catch { saveFailed = true }
            }
            writing = false
        }
    }

    func copy(_ item: Drawer, from source: CopyEvent.Source) {
        guard phase == .ready, !copying else { return }
        copying = true
        Task { @MainActor in
            defer { copying = false }
            do {
                try await DM.copy(item.text)
                if book.items.contains(where: { $0.id == item.id }) {
                    update { $0.last = item.id }
                }
                flash("Copied")
                copied = CopyEvent(drawer: item.id, source: source)
            } catch { flash("Copy failed") }
        }
    }

    private func flash(_ message: String) {
        dismissal?.cancel()
        feedback = message
        dismissal = Task { @MainActor in
            do { try await Task.sleep(for: .seconds(1.4)) } catch { return }
            feedback = nil
        }
    }
}
