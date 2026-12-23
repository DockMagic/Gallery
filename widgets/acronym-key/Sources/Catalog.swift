import Foundation
import Combine
import DockMagicKit

struct Card: Codable, Identifiable, Equatable {
    var id = UUID()
    var term = "", words = "", note = "", team = ""
    var misses: Int? = 0
    var pending: Bool? = false
    var unknown: Bool { pending == true || words.clean.isEmpty }
    var group: String { team.clean.isEmpty ? "Team unknown" : team.clean }
    var score: Int { max(0, misses ?? 0) }
    mutating func miss() { misses = min(Int.max - 1, score) + 1 }
    func filed(_ later: Bool) -> Card? {
        var copy = self
        copy.term = term.clean
        copy.words = words.clean
        copy.note = note.clean
        copy.team = team.clean
        copy.pending = later
        guard !copy.term.isEmpty, later || (!copy.unknown && !copy.note.isEmpty && !copy.team.isEmpty) else { return nil }
        return copy
    }
}
extension String {
    var clean: String { split(whereSeparator: { $0.isWhitespace }).joined(separator: " ") }
    var normalized: String { clean.folding(options: [.caseInsensitive,.diacriticInsensitive], locale: Locale(identifier:"en_US")) }
}
struct Catalog: Codable, Equatable {
    var cards: [Card] = []
    var draft: Card?
    var version: Int? = 1
    var known: [Card] { cards.filter { !$0.unknown } }
    var waiting: Int { cards.filter(\.unknown).count }
    var quiz: [Card] { Array(known.sorted { $0.score > $1.score }.prefix(5)) }
    func today(_ date: Date, _ cal: Calendar = .current) -> Card? {
        let pool = known
        guard !pool.isEmpty else { return nil }
        let day = cal.dateComponents([.day], from: cal.startOfDay(for: Date(timeIntervalSince1970:0)), to: cal.startOfDay(for:date)).day ?? 0
        return pool[((day % pool.count) + pool.count) % pool.count]
    }
    func groups(_ query: String, later: Bool, first: Card?) -> [[Card]] {
        let q = query.normalized
        let matches = cards.filter { card in
            (!later || card.unknown) && (q.isEmpty || [card.term,card.words,card.note,card.team].contains { $0.normalized.contains(q) })
        }
        let focus = q.isEmpty ? first?.term.normalized : q
        func rank(_ card: Card) -> Int {
            let t = card.term.normalized
            if t == focus { return 0 }
            if q.isEmpty { return 3 }
            return t.hasPrefix(q) ? 1 : t.contains(q) ? 2 : 3
        }
        return Dictionary(grouping: matches, by: { $0.group.normalized }).values.map { group in
            group.sorted { (q.isEmpty && $0.id == first?.id ? -1 : rank($0),$0.term) < (q.isEmpty && $1.id == first?.id ? -1 : rank($1),$1.term) }
        }.sorted { a,b in
            guard let x = a.first, let y = b.first else { return false }
            if q.isEmpty {
                if a.contains(where: { $0.id == first?.id }) { return true }
                if b.contains(where: { $0.id == first?.id }) { return false }
            }
            return (rank(x),x.group) < (rank(y),y.group)
        }
    }
    mutating func put(_ card: Card) {
        if let i = cards.firstIndex(where: { $0.id == card.id }) { cards[i] = card }
        else { cards.append(card) }
    }
    func encoded() -> String? {
        guard let data = try? JSONEncoder().encode(self), data.count <= 500000 else { return nil }
        return String(data:data, encoding:.utf8)
    }
    static func read(_ raw: String) -> Catalog? {
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        let old = try? decoder.decode([Card].self, from:data)
        guard let result = old.map({ Catalog(cards:$0) }) ?? (try? decoder.decode(Self.self, from:data)),
              (result.version ?? 1) <= 1, Set(result.cards.map(\.id)).count == result.cards.count else { return nil }
        return result
    }
}
@MainActor final class Cabinet: ObservableObject {
    static let shared = Cabinet()
    @Published var book = Catalog()
    @Published var date = Date()
    @Published var failed = false
    @Published var warning = ""
    let key = "acronym-key"
    @Published var loading = true
    var writing = false
    var queued: String?
    var change: AnyCancellable?
    init() {
        reload()
        change = NotificationCenter.default.publisher(for:.NSCalendarDayChanged).sink { [weak self] _ in
            Task { @MainActor in self?.date = Date() }
        }
    }
    func reload() {
        loading = true
        Task {
            defer { loading = false }
            do {
                if let raw = try await DM.storageGet(key) {
                    guard let saved = Catalog.read(raw) else { failed = true; return }
                    book = saved
                }
                failed = false
            } catch { failed = true }
        }
    }
    func flush() {
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while let value = queued {
                queued = nil
                do { try await DM.storageSet(key,value); warning = "" }
                catch {
                    if queued == nil { queued = value }
                    warning = "Changes in memory only."
                    return
                }
            }
        }
    }
    @discardableResult func save(_ next: Catalog) -> Bool {
        guard !failed, let raw = next.encoded() else { warning = "Drawer full. Shorten the draft or remove a card."; return false }
        queued = raw
        flush()
        book = next
        warning = ""
        return true
    }
    func display(_ preview: Bool, _ state: PreviewState?) -> Catalog {
        guard preview else { return book }
        if state == .empty || state == .loading || state == .failed { return Catalog() }
        return Self.example
    }
    private static let example = Catalog(cards:[
            Card(term:"ETA",words:"Estimated time of arrival",note:"When the shipment should reach us.",team:"Logistics",misses:3),
            Card(term:"ETA",words:"Estimated time available",note:"How much time we have left for a task.",team:"Planning"),
            Card(term:"WIP",team:"Studio",pending:true)])
}
