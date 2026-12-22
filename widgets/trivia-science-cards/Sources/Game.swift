import Foundation
import Combine
import DockMagicKit

struct Game: Codable {
    var custom = [Claim]()
    var queue = [0] + Array(1..<Claim.deck.count).shuffled()
    var draft = Claim()
    var editing = false
    var guess: Bool?
    var day = ""
    var count = 0
    var streak = 0
    var cards: [Claim] { Claim.deck + custom }
    var current: Claim { cards[queue[0]] }

    static func key(_ date: Date, _ zone: TimeZone) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let d = cal.dateComponents([.year,.month,.day], from: date)
        return "\(d.year!)-\(d.month!)-\(d.day!)"
    }
    func today(_ date: Date = Date(), _ zone: TimeZone = .current) -> Int {
        day == Self.key(date, zone) ? count : 0
    }
    mutating func answer(_ value: Bool, at date: Date = Date(), zone: TimeZone = .current) {
        guard guess == nil else { return }
        guess = value
        count = today(date,zone) + 1
        day = Self.key(date,zone)
        streak = value == current.fact ? streak + 1 : 0
    }
    mutating func next() {
        guard guess != nil else { return }
        guess = nil
        let last = queue.removeFirst()
        if queue.isEmpty {
            queue = cards.indices.shuffled()
            if queue.first == last { queue.swapAt(0,1) }
        }
    }
    static func clean(_ s: String) -> String {
        s.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ")
    }
    var problem: String? {
        let title = Self.clean(draft.title)
        if custom.count >= 200 { return "Your deck has reached 200 custom claims." }
        if title.isEmpty || Self.clean(draft.why).isEmpty { return "Fill in both fields to add a claim." }
        if cards.contains(where: { $0.title.lowercased() == title.lowercased() }) { return "That claim is already in the deck." }
        return nil
    }
    mutating func add() {
        guard problem == nil else { return }
        draft.title = Self.clean(draft.title)
        draft.why = Self.clean(draft.why)
        queue.insert(cards.count, at: 1)
        custom.append(draft)
        draft = Claim()
        editing = false
    }
    static func decode(_ s: String) throws -> Game {
        let g = try JSONDecoder().decode(Game.self, from: Data(s.utf8))
        guard !g.queue.isEmpty, g.queue.allSatisfy(g.cards.indices.contains),
              (0..<Int.max).contains(g.count), (0..<Int.max).contains(g.streak)
        else { throw CocoaError(.coderReadCorrupt) }
        return g
    }
    func encode() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
}

@MainActor final class Press: ObservableObject {
    static let shared = Press()
    @Published var game = Game()
    @Published var ready = false
    @Published var failed = false
    private var revision = 0
    private var saving = false
    init() { load() }
    func load() {
        failed = false
        Task {
            do {
                if let str = try await DM.storageGet("edition") { game = try Game.decode(str) }
                ready = true
            } catch { failed = true }
        }
    }
    func save() {
        guard ready else { return }
        revision += 1
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            do {
                repeat {
                    let version = revision
                    try await DM.storageSet("edition", game.encode())
                    failed = false
                    if version == revision { break }
                } while true
            } catch { failed = true }
        }
    }
}
