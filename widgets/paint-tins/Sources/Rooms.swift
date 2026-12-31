import SwiftUI
import DockMagicKit

struct Rooms: Codable, Equatable {
    var version: Int? = 2
    var rooms: [Room] = []
    var selected: UUID?
    var current: Room? { rooms.first { $0.id == selected } ?? rooms.first }
    mutating func add(_ room: Room = Room()) {
        rooms.append(room)
        selected = room.id
    }
    mutating func remove(_ id: UUID) {
        rooms.removeAll { $0.id == id }
        if selected == id { selected = rooms.first?.id }
    }
    func label(_ r: Room) -> String {
        let matching = rooms.filter { $0.title == r.title }
        guard matching.count > 1, let index = matching.firstIndex(where: { $0.id == r.id }) else { return r.title }
        return "\(index+1) · " + r.title
    }
    static func edited(_ date: Date?, now: Date = Date(), calendar: Calendar = .current) -> String {
        guard let date else { return "Saved" }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day
        if days == 0 { return "Today" }
        if days == 1 { return "Yesterday" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = "d MMM yyyy"
        return f.string(from: date)
    }
}

enum StorageIssue: Error { case invalid, full, locked }
struct RoomArchive {
    private(set) var loaded = false
    mutating func read(_ value: String?) throws -> Rooms {
        loaded = false
        guard let value else { loaded = true; return Rooms() }
        let data = Data(value.utf8)
        var result: Rooms
        if let book = try? JSONDecoder().decode(Rooms.self, from: data) {
            result = book
        } else {
            let old = try JSONDecoder().decode([Room].self, from: data)
            result = Rooms(rooms: old, selected: old.first?.id)
        }
        guard (0...2).contains(result.version ?? 0),
              Set(result.rooms.map(\.id)).count == result.rooms.count,
              result.rooms.allSatisfy({ r in
                  Set(r.openings.map(\.id)).count == r.openings.count &&
                  Set(r.tins.map(\.id)).count == r.tins.count
              }) else { throw StorageIssue.invalid }
        if (result.version ?? 0) < 2 {
            // Older builds also saved generated copies. Keep lists that differ
            // from the rectangle, including edits still open at shutdown.
            for i in result.rooms.indices {
                let room = result.rooms[i]
                let last = room.customWalls ?? room.savedWalls
                result.rooms[i].savedWalls = last == room.rectangleWalls ? nil : last
            }
        }
        result.version = 2
        result.selected = result.current?.id
        loaded = true
        return result
    }
    func save(_ book: Rooms) throws -> String {
        guard loaded else { throw StorageIssue.locked }
        let bytes = try JSONEncoder().encode(book)
        guard bytes.count < 500000 else { throw StorageIssue.full }
        return String(decoding: bytes, as: UTF8.self)
    }
}

enum LoadPhase { case loading, ready, failed }

struct Display {
    var book = Rooms()
    var phase = LoadPhase.loading
    var issue: String?
    var quote: Quote?
    var savingIssue: String?
    var stroke = 0
    var previous: UInt32 = 0
    var room: Room? { book.current }

    private(set) var needs: PaintNeeds?
    private(set) var needsMeasurements = false

    func status(tiny: Bool = false) -> String {
        switch phase {
        case .loading: return "Loading"
        case .failed: return tiny ? "Error" : "Can’t load"
        case .ready:
            if room == nil { return tiny ? "Add" : "Add room" }
            if needsMeasurements { return tiny ? "Measure" : "Measure room" }
            if needs != nil && quote == nil { return "Calculating" }
            return tiny ? "Check" : "Check room"
        }
    }

    // A blank row changes the editor, but it leaves the calculation unchanged.
    // Reuse the result even for sizes that require a background search.
    @discardableResult
    mutating func calculate(deferLargeMix: Bool = false) -> PaintNeeds? {
        needsMeasurements = false
        guard let room else {
            needs = nil
            quote = nil
            issue = nil
            return nil
        }
        do {
            let plan = try PaintMath.requirements(room)
            if needs == plan, quote != nil || deferLargeMix { return nil }
            needs = plan
            if deferLargeMix && plan.sizes.contains(where: { $0 % 100 != 0 }) {
                issue = "Finding the best tin mix…"
                quote = nil
                return plan
            }
            quote = plan.quote()
            issue = nil
        } catch {
            needs = nil
            quote = nil
            let problem = error as? InputIssue
            needsMeasurements = problem?.needsMeasurements == true
            issue = problem?.message ?? "Check the measurements."
        }
        return nil
    }

    static func preview(_ state: PreviewState?, _ example: String?) -> Display {
        if state == .loading { return Display() }
        if state == .failed { return Display(phase: .failed) }
        var d = Display(phase: .ready)
        if state == .empty { return d }
        var r = Room(name: "Studio", length: "4.5", width: "3.6", height: "2.6", ceiling: true,
                     openings: [Opening(isDoor: true, width: "0.9", height: "2.1"),
                                Opening(isDoor: false, width: "1.6", height: "1.2")],
                     colour: "Sea glass", code: "SG 42", shade: "#58BBAA")
        if example == "Small room" {
            r.name = "Washroom west wing"
            r.length = "1.1"; r.width = "1"; r.height = "2.2"; r.coats = "1"
            r.ceiling = false; r.openings.removeLast(); r.shade = "#E78B70"
            r.colour = "Clay"; r.code = "C 10"
            r.tins = [Tin(size: "0.5"), Tin(size: "1")]
        }
        if example == "New room" { r = Room() }
        d.book.add(r)
        d.calculate()
        return d
    }
}

final class PaintStore: ObservableObject {
    static let shared = PaintStore()
    @Published private(set) var value = Display()
    private var archive = RoomArchive()
    private let key = "paint.rooms"
    private var reading = false
    private var writing = false
    private var pending: String?

    @MainActor func load() async {
        guard !reading, !archive.loaded else { return }
        reading = true
        defer { reading = false }
        value.phase = .loading
        do {
            let stored = try await DM.storageGet(key)
            var d = Display(book: try archive.read(stored), phase: .ready)
            d.calculate()
            value = d
        } catch { value.phase = .failed }
    }

    @MainActor func edit(_ change: (inout Room) -> Void) {
        update { book in
            guard let i = book.rooms.firstIndex(where: { $0.id == book.selected }) else { return }
            change(&book.rooms[i])
            book.rooms[i].modified = Date()
        }
    }
    @MainActor func update(_ change: (inout Rooms) -> Void) {
        guard archive.loaded else { return }
        var next = value
        change(&next.book)
        do { pending = try archive.save(next.book) }
        catch {
            value.savingIssue = "Storage full. Shorten the entry or remove an unused room."
            return
        }
        next.savingIssue = nil
        if let old = value.room, let new = next.room, old.id == new.id, old.paint != new.paint {
            next.stroke += 1
            next.previous = old.paint
        }
        if let plan = next.calculate(deferLargeMix:true) {
            Task {
                let result = await Task.detached { plan.quote() }.value
                if value.needs == plan {
                    value.quote = result
                    value.issue = nil
                }
            }
        }
        value = next
        flush()
    }

    @MainActor func flush() {
        guard !writing, archive.loaded, pending != nil else { return }
        writing = true
        Task {
            defer { writing = false }
            while let bytes = pending {
                pending = nil
                do {
                    try await DM.storageSet(key, bytes)
                    value.savingIssue = nil
                } catch {
                    if pending != nil { continue }
                    pending = bytes
                    value.savingIssue = "Changes aren’t saved. Try again."
                    return
                }
            }
        }
    }
}
