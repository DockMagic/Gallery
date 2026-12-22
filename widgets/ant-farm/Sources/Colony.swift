import Combine
import DockMagicKit
import Foundation

// All times are elapsed seconds, so a time zone or daylight saving change
// doesn't move a worker or cause a chamber to be dug twice.
struct Colony: Codable, Equatable {
    static let journey = 11.0
    static let opening = [180.0, 1800, 7200, 21600]
    static let shift = 21600.0
    let founded: Double
    private(set) var stored = 0
    private(set) var trips: [Double] = []
    private(set) var firstDrop: Double?
    private(set) var latestDrop: Double?

    func encode() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }

    static func decode(_ text: String) throws -> Colony {
        let value = try JSONDecoder().decode(Self.self, from: Data(text.utf8))
        let dates = [value.firstDrop, value.latestDrop].compactMap { $0 } + value.trips
        guard (0...1e11).contains(value.founded), (0...1_000_000_000).contains(value.stored),
              value.trips.count <= 3, value.trips == value.trips.sorted(),
              dates.allSatisfy({ $0 >= value.founded && $0 < 1e11 }),
              (value.stored + value.trips.count == 0) == (value.firstDrop == nil),
              (value.stored == 0) == (value.latestDrop == nil)
        else { throw CocoaError(.fileReadCorruptFile) }
        return value
    }

    func age(_ now: Double) -> Double { max(0, min(1e11, now - founded)) }

    func settled(at now: Double) -> Colony {
        var copy = self
        while let first = copy.trips.first, now >= first + Self.journey {
            copy.stored += 1
            copy.latestDrop = copy.trips.removeFirst()
        }
        return copy
    }

    mutating func feed(at now: Double) {
        self = settled(at: now)
        guard now >= founded, trips.count < 3, now >= (trips.last ?? latestDrop ?? -2) + 1.5 else { return }
        firstDrop = firstDrop ?? now
        trips.append(now)
    }

    static func completion(_ count: Int) -> Double {
        if count <= 3 { return 0 }
        return count <= 7 ? opening[count - 4] : Double(count - 6) * shift
    }

    func count(_ now: Double) -> Int {
        let elapsed = age(now)
        return 3 + Self.opening.filter { $0 <= elapsed }.count + max(0, Int(elapsed / Self.shift) - 1)
    }
    func progress(_ now: Double) -> Double {
        let n = count(now)
        let start = Self.completion(n)
        return (age(now) - start) / (Self.completion(n + 1) - start)
    }
    func depth(_ now: Double) -> Int { max(0, (count(now) - 7) / 6 + (count(now) >= 7 ? 1 : 0)) }
    func workers(_ now: Double) -> Int { count(now) * 2 + 3 + settled(at: now).stored / 3 }
    func day(_ now: Double) -> Int { Int(age(now) / 86400) + 1 }

    struct Entry: Identifiable {
        let id: String
        let when: Double
        let symbol: String
    }

    func diary(_ now: Double) -> [Entry] {
        var entries = [Entry(id: "The queen settled in with nine workers.", when: founded, symbol: "crown.fill")]
        let n = count(now)
        // Keep the founding entries plus the most recent excavation records.
        if n >= 4 {
            for i in 4...min(n, 7) {
                entries.append(Entry(id: ["The west pantry opened.", "The east nursery opened.", "The inner chamber opened.", "Digging began below the nest."][i-4], when: founded + Self.completion(i), symbol: "leaf.fill"))
            }
        }
        if n >= 8 {
            for i in max(8, n-29)...n {
                let depth = 1 + (i-8)/6
                entries.append(Entry(id: "Chamber \(i) opened on level \(depth + 1).", when: founded + Self.completion(i), symbol: "leaf.fill"))
            }
        }
        let food = settled(at: now)
        if let first = firstDrop, food.stored > 0 {
            entries.append(Entry(id: "The first crumb reached the queen.", when: first + Self.journey, symbol: "sparkles"))
        }
        if let latest = food.latestDrop, food.stored > 1 {
            entries.append(Entry(id: "The queen’s stores reached \(food.stored) crumbs.", when: latest + Self.journey, symbol: "square.stack.3d.up.fill"))
        }
        return entries.sorted { $0.when > $1.when }
    }
}

final class Farm: ObservableObject {
    static let shared = Farm()
    static let key = "ant-gallery.v1"
    @Published var colony: Colony?
    @Published var issue = false
    @Published var knock = -1.0
    private var writing = false
    private var reading = false

    private init() {}

    @MainActor func load() async {
        guard !reading, colony == nil else { return }
        reading = true
        defer { reading = false }
        do {
            let saved = try await DM.storageGet(Self.key)
            colony = try saved.map(Colony.decode) ?? Colony(founded: Date.now.timeIntervalSince1970)
            issue = false
            if saved == nil { save() }
        } catch { issue = true }
    }

    @MainActor func save() {
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            do {
                while let current = colony {
                    try await DM.storageSet(Self.key, current.encode())
                    issue = false
                    if current == colony { break }
                }
            } catch { issue = true }
        }
    }

    @MainActor func drop() {
        colony?.feed(at: Date.now.timeIntervalSince1970)
        save()
    }
}
