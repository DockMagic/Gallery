import Foundation
import DockMagicKit
import Combine

enum Paper: String, Codable, CaseIterable {
    case lemon, peach, rose, lilac, sky, mint
}

struct Memo: Identifiable, Codable, Equatable {
    var id = UUID()
    var text = ""
    var color: Paper
    var x: Double
    var y: Double
    var tilt: Double
    var pin: Int?
    var discarded = false

    var snippet: String {
        let words = text.split(whereSeparator: { $0.isWhitespace })
        return words.isEmpty ? "Blank note" : words.prefix(8).joined(separator: " ")
    }
}

struct ThreadLink: Codable, Equatable {
    let a, b: UUID
    func joins(_ x: UUID, _ y: UUID) -> Bool {
        (a == x && b == y) || (a == y && b == x)
    }
}

struct Board: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var notes: [Memo] = []
    var links: [ThreadLink] = []

    var visible: [Memo] { notes.filter { !$0.discarded } }
    var pinned: Memo? {
        visible.filter { $0.pin != nil }.max { ($0.pin ?? 0) < ($1.pin ?? 0) }
    }

    mutating func change(_ id: UUID, _ edit: (inout Memo) -> Void) {
        if let i = notes.firstIndex(where: { $0.id == id }) { edit(&notes[i]) }
    }
    mutating func raise(_ id: UUID) {
        if let i = notes.firstIndex(where: { $0.id == id }), i != notes.count - 1 {
            let lifted = notes.remove(at: i)
            notes.append(lifted)
        }
    }
    mutating func togglePin(_ id: UUID) {
        let next = (notes.compactMap(\.pin).max() ?? 0) + 1
        change(id) { $0.pin = $0.pin == nil ? next : nil }
    }
    mutating func toggleLink(_ a: UUID, _ b: UUID) {
        guard a != b, visible.contains(where: { $0.id == a }), visible.contains(where: { $0.id == b }) else { return }
        if let i = links.firstIndex(where: { $0.joins(a,b) }) {
            links.remove(at: i)
        } else {
            links.append(ThreadLink(a: a, b: b))
        }
    }
    mutating func add(_ id: UUID) {
        let spots: [(Double,Double)] = [(0.05,0.08),(0.50,0.16),(0.95,0.05),(0.07,0.91),(0.51,0.83),(0.93,0.94)]
        let live = visible
        let n = live.count
        let spot = spots.first { x,y in !live.contains { abs($0.x-x)<0.32 && abs($0.y-y)<0.44 } }
        let offset = Double((n/6)%4)*0.034
        let (x,y) = spots[n%6]
        let fallback = (x + (x > 0.7 ? -offset : offset), y + (y > 0.7 ? -offset : offset))
        let (px,py) = spot ?? fallback
        let shades: [Paper] = [.lemon,.mint,.rose,.sky,.peach,.lilac]
        notes.append(Memo(id: id, color: shades[n%6], x: px, y: py, tilt: [-4,3,-2.7,2,-3.2,4][n%6]))
    }
}

struct Wall: Codable, Equatable {
    var boards = [Board(name: "My board")]
    var current = 0
    var board: Board {
        get { boards[current] }
        set { boards[current] = newValue }
    }
    var binCount: Int { boards.reduce(0) { $0 + $1.notes.filter(\.discarded).count } }
    mutating func newBoard() {
        var n = boards.count + 1
        while boards.contains(where: { $0.name == "Board \(n)" }) { n += 1 }
        boards.append(Board(name: "Board \(n)"))
        current = boards.count - 1
    }
    mutating func restore(_ id: UUID, to index: Int) {
        current = index
        board.change(id) { $0.discarded = false }
        board.raise(id)
    }
    mutating func emptyBin() {
        for i in boards.indices {
            boards[i].notes.removeAll(where: \.discarded)
            let ids = Set(boards[i].notes.map(\.id))
            boards[i].links.removeAll { !ids.contains($0.a) || !ids.contains($0.b) }
        }
    }
    func results(_ query: String, inBin: Bool, currentOnly: Bool) -> [(Int, Memo)] {
        let key = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return boards.indices.filter { !currentOnly || $0 == current }.flatMap { i in
            boards[i].notes.reversed().filter {
                $0.discarded == inBin && (key.isEmpty || $0.text.localizedStandardContains(key) ||
                    boards[i].name.localizedStandardContains(key))
            }.map { (i, $0) }
        }
    }

    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ raw: String?) throws -> Wall {
        guard let raw else { return Wall() }
        let wall = try JSONDecoder().decode(Wall.self, from: Data(raw.utf8))
        guard wall.boards.indices.contains(wall.current),
              Set(wall.boards.map(\.id)).count == wall.boards.count else { throw CocoaError(.coderReadCorrupt) }
        let all = wall.boards.flatMap(\.notes)
        guard Set(all.map(\.id)).count == all.count,
              all.allSatisfy({ (0...1).contains($0.x) && (0...1).contains($0.y) && abs($0.tilt)<=5 && ($0.pin ?? 0)<Int.max-1 })
        else { throw CocoaError(.coderReadCorrupt) }
        return wall
    }

    static let sample: Wall = {
        var b = Board(name: "Road trip")
        b.notes = [
            Memo(text: "Lake cabin\nBook Friday &\nSaturday", color: .lemon, x: 0.05, y: 0.09, tilt: -4.3, pin: 2),
            Memo(text: "Packing list\nCamera, film,\nmap & snacks", color: .mint, x: 0.49, y: 0.15, tilt: 3.4),
            Memo(text: "Meet at 8\nCoffee first!", color: .rose, x: 0.95, y: 0.06, tilt: -3.3, pin: 1),
            Memo(text: "Hike ideas\nPine Ridge\nWaterfall trail", color: .sky, x: 0.10, y: 0.93, tilt: 3.6),
            Memo(text: "Sunday lunch\nPicnic on the\nway home", color: .peach, x: 0.51, y: 0.92, tilt: -3.1),
            Memo(text: "Sunset spot\nWest pier\nby 6:30", color: .lilac, x: 0.96, y: 0.85, tilt: 4.3)
        ]
        b.toggleLink(b.notes[0].id,b.notes[1].id)
        b.toggleLink(b.notes[1].id,b.notes[5].id)
        b.notes.append(Memo(text: "Find a trail map", color: .lemon, x: 0.3, y: 0.4, tilt: 3, discarded: true))
        return Wall(boards: [b,Board(name:"Ideas"),Board(name:"Home")])
    }()
}

enum WallPhase { case loading, ready, failed }

final class WallStore: ObservableObject {
    static let shared = WallStore()
    @Published private(set) var wall = Wall()
    @Published private(set) var phase = WallPhase.loading
    @Published var saveIssue = false
    private let key = "wall-v1"
    private var writing = false
    private var dirty = false

    private init() { Task { await load() } }

    @MainActor func load() async {
        guard phase != .ready else { return }
        phase = .loading
        do {
            wall = try Wall.read(try await DM.storageGet(key))
            phase = .ready
        } catch { phase = .failed }
    }

    // Keep a single writer alive across popup dismissal. Coalesce edits during each write.
    @MainActor func update(_ change: (inout Wall) -> Void) {
        guard phase == .ready else { return }
        change(&wall)
        save()
    }
    @MainActor func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while dirty {
                dirty = false
                do {
                    let value = try wall.encoded()
                    try await DM.storageSet(key, value)
                    saveIssue = false
                } catch { saveIssue = true }
            }
        }
    }
}

struct BoardSpace {
    let size: CGSize
    var width: CGFloat { size.width * 0.254 }
    var height: CGFloat { min(width * 0.94, size.height * 0.383) }
    var dx: CGFloat { max(1, size.width - width - 46) }
    var dy: CGFloat { max(1, size.height - height - 50) }
    func center(_ note: Memo) -> CGPoint {
        CGPoint(x: 23+width/2+dx*note.x, y: 25+height/2+dy*note.y)
    }
    func move(_ note: inout Memo, by delta: CGSize) {
        note.x = min(1,max(0,note.x + delta.width/dx))
        note.y = min(1,max(0,note.y + delta.height/dy))
    }
}
