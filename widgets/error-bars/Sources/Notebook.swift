import DockMagicKit
import SwiftUI

struct Draft: Codable, Equatable {
    var name = ""
    var raw = ""
    var id: UUID?
    var blank: Bool { name.isEmpty && raw.isEmpty && id == nil }
}

struct Notebook: Codable, Equatable {
    var version = 1
    var groups: [Group] = []
    var bars: Bars = .sd
    var draft = Draft()
    var savedAt: Date?

    mutating func submit() throws {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw LabError.noName }
        guard !groups.contains(where: { $0.id != draft.id && $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            throw LabError.duplicate
        }
        _ = try Figures.parse(draft.raw)
        if let id = draft.id {
            guard let i = groups.firstIndex(where: { $0.id == id }) else { throw LabError.corrupt }
            groups[i] = Group(id: id, name: name, raw: draft.raw)
        } else {
            guard groups.count < 6 else { throw LabError.full }
            groups.append(Group(name: name, raw: draft.raw))
        }
        draft = Draft()
    }

    mutating func begin(_ group: Group) {
        guard draft.blank, groups.contains(group) else { return }
        draft = Draft(name: group.name, raw: group.raw, id: group.id)
    }

    mutating func deleteEdited() {
        guard let id = draft.id else { return }
        groups.removeAll { $0.id == id }
        draft = Draft()
    }

    static func decode(_ text: String?) throws -> Notebook {
        guard let text else { return Notebook() }
        let decoder = JSONDecoder()
        let data = Data(text.utf8)
        let book: Notebook
        if let current = try? decoder.decode(Notebook.self, from: data) {
            book = current
        } else {
            // Early saves stored a bare list of named arrays.
            struct Legacy: Decodable { let name: String; let values: [Double] }
            let legacy = try decoder.decode([Legacy].self, from: data)
            book = Notebook(groups: legacy.map { row in
                Group(name: row.name, raw: row.values.map { String($0) }.joined(separator: ", "))
            })
        }
        guard book.version == 1, book.groups.count <= 6,
              Set(book.groups.map(\.id)).count == book.groups.count,
              book.groups.allSatisfy({ !$0.name.isEmpty && $0.stats != nil }),
              book.draft.id.map({ id in book.groups.contains { $0.id == id } }) ?? true else { throw LabError.corrupt }
        return book
    }
}

struct LabStorage {
    var read: () async throws -> String? = { try await DM.storageGet("replicate-lab.book") }
    var write: (String) async throws -> Void = { try await DM.storageSet("replicate-lab.book", $0) }
}

enum BookState { case waiting, ready, failed }

@MainActor final class Lab: ObservableObject {
    static let shared = Lab()
    @Published private(set) var book = Notebook()
    @Published private(set) var state = BookState.waiting
    @Published private(set) var unsaved = false
    @Published var warning = ""
    private(set) var series: [Series] = []
    private let storage: LabStorage
    private var reading = false
    private var writing = false
    private var pending: String?

    init(storage: LabStorage = LabStorage()) { self.storage = storage }

    func load() async {
        guard !reading, state != .ready else { return }
        reading = true
        state = .waiting
        defer { reading = false }
        do {
            let decoded = try Notebook.decode(try await storage.read())
            series = decoded.groups.compactMap(Series.init)
            book = decoded
            state = .ready
        } catch { state = .failed }
    }

    func change(at date: Date = Date(), _ edit: (inout Notebook) throws -> Void) {
        guard state == .ready else { return }
        do {
            var next = book
            try edit(&next)
            next.savedAt = date
            let bytes = try JSONEncoder().encode(next)
            // Keep enough room for a full copy of any group while it is being edited.
            let baseBytes = try JSONEncoder().encode(next.groups).count
            let draftBytes = try JSONEncoder().encode(next.draft).count
            guard baseBytes <= 246000, draftBytes <= 247000, bytes.count < 500000 else { throw LabError.large }
            if next.groups != book.groups { series = next.groups.compactMap(Series.init) }
            warning = ""
            book = next
            pending = String(decoding: bytes, as: UTF8.self)
            Task { await flush() }
        } catch let issue as LabError { warning = issue.message }
        catch { warning = "Could not store this change." }
    }

    func flush() async {
        guard state == .ready, !writing else { return }
        writing = true
        defer { writing = false }
        while let snapshot = pending {
            pending = nil
            do {
                try await storage.write(snapshot)
                unsaved = false
            } catch {
                if pending == nil { pending = snapshot }
                unsaved = true
                return
            }
        }
    }
}

struct LabPage {
    let state: BookState
    let series: [Series]
    let bars: Bars
    let draft: Draft
    let unsaved: Bool

    @MainActor init(_ lab: Lab, _ preview: Bool, _ face: PreviewState?, _ example: String?) {
        if preview {
            state = face == .loading ? .waiting : face == .failed ? .failed : .ready
            bars = example == "SEM" ? .sem : example == "95% CI" ? .ci : .sd
            var groups = [
                Group(name: "Control", raw: "8.2 7.1 9.4 8.9 9.8 8.1 7.6 8.4"),
                Group(name: "Low dose", raw: "11.1 10.3 12.5 14.2 12.1 13 11.8"),
                Group(name: "High dose", raw: "16.2 16.8 17.5 18.4 17.1 16.9 21.8 17.6"),
                Group(name: "Washout", raw: "11.2 13.2 12.4 9.6 14.8 10.8 12 12.8")
            ]
            if example == "95% CI" {
                groups += [Group(name: "Repeat", raw: "6.2 9.4 7.2 7.8"), Group(name: "Blank", raw: "5.6")]
            }
            if example == "Large range" {
                groups = [Group(name: "Baseline",raw:"1e-30 2e-30 2e-30 4e-30"),
                          Group(name: "Extended measurement series",raw:"-1e150 -9e149 -7e149 -8e149 -5e149 -6e149")]
            }
            if example == "Small values" {
                groups = [Group(name: "Control",raw: "0.033 0.035 0.036 0.039"),
                          Group(name: "Washout",raw: "0.041 0.045 0.051")]
            }
            if face == .empty || state != .ready { groups = [] }
            series = groups.compactMap(Series.init)
            if example == "SEM", let last = groups.last {
                draft = Draft(name: last.name, raw: last.raw, id: last.id)
            } else { draft = Draft() }
            unsaved = false
        } else {
            state = lab.state
            bars = lab.book.bars
            draft = lab.book.draft
            series = lab.series
            unsaved = lab.unsaved
        }
    }
}
