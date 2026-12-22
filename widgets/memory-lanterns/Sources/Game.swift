import SwiftUI
import DockMagicKit

struct RoundState: Codable {
    var cards: [Int]
    var order: [Int]
    var found = Set<Int>()
    var first: Int?
    var tries = 0
    var best = [Int:Int]()
    var won: Bool { found.count * 2 == cards.count }
    init(_ count: Int = 12) {
        cards = (0..<count).map { $0/2 }.shuffled()
        order = Array(0..<count)
    }
    mutating func start(_ count: Int) {
        let records = best
        self = RoundState(count)
        best = records
    }
    // Card IDs stay fixed while their positions change.
    mutating func pick(_ id: Int) -> [Int] {
        guard cards.indices.contains(id), !found.contains(cards[id]), id != first else { return [] }
        guard let other = first else { first = id; return [] }
        first = nil
        tries += 1
        if cards[id] != cards[other] { return [other,id] }
        found.insert(cards[id])
        if won { best[cards.count] = min(tries, best[cards.count] ?? tries) }
        return []
    }
    func breeze() -> [Int] {
        let pairs = order.indices.filter { i in
            i % 4 != 3 && !found.contains(cards[order[i]]) &&
            !found.contains(cards[order[i+1]]) && cards[order[i]] != cards[order[i+1]]
        }
        guard let i = pairs.randomElement() else { return [] }
        return [order[i],order[i+1]]
    }
    var encoded: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func decode(_ raw: String) -> Self? {
        guard let s = try? JSONDecoder().decode(Self.self, from: Data(raw.utf8)),
              [8,12,16].contains(s.cards.count),
              s.cards.sorted() == s.cards.indices.map({ $0/2 }),
              s.order.sorted() == Array(s.cards.indices),
              s.found.isSubset(of: Set(s.cards)), (s.found.count...999999999).contains(s.tries),
              s.best.allSatisfy({ [8,12,16].contains($0.key) && ($0.key/2...999999999).contains($0.value) })
        else { return nil }
        if let id = s.first, !s.cards.indices.contains(id) || s.found.contains(s.cards[id]) { return nil }
        return s
    }
}

@MainActor final class EchoGame: ObservableObject {
    static let shared = EchoGame()
    @Published var board = RoundState()
    @Published var miss = [Int]()
    @Published var moving = [Int]()
    @Published var locked = false
    @Published var ready = false
    @Published var error = false
    @Published var taps = Array(repeating: 0, count: 16)
    private var writing: Task<Void,Never>?
    private let key = "lantern-echo.board"
    init() {
        Task {
            do {
                if let raw = try await DM.storageGet(key) {
                    if let saved = RoundState.decode(raw) { board = saved }
                    else { error = true }
                }
            } catch { self.error = true }
            ready = true
        }
    }
    func save() {
        let previous = writing
        guard let value = board.encoded else { return }
        writing = Task {
            await previous?.value
            do { try await DM.storageSet(key,value); error = false }
            catch { self.error = true }
        }
    }
    func start(_ n: Int) {
        guard ready, !locked else { return }
        board.start(n)
        save()
    }
    func tap(_ id: Int, reduced: Bool) {
        guard ready, !locked, board.first != id, !board.found.contains(board.cards[id]) else { return }
        if !reduced { taps[id] += 1 }
        miss = board.pick(id)
        save()
        guard !miss.isEmpty else { return }
        locked = true
        Task {
            try? await Task.sleep(for: .milliseconds(960))
            miss = []
            if board.tries.isMultiple(of: 3) {
                moving = board.breeze()
                if moving.count == 2 {
                    try? await Task.sleep(for: .milliseconds(420))
                    let slots = moving.compactMap { board.order.firstIndex(of: $0) }
                    withAnimation(reduced ? nil : .easeInOut(duration: 1.05)) {
                        board.order.swapAt(slots[0], slots[1])
                    }
                    save()
                    try? await Task.sleep(for: .milliseconds(1150))
                    moving = []
                }
            }
            locked = false
        }
    }
}
