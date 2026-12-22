import SwiftUI
import DockMagicKit
import Combine

struct Garden: Codable {
    var growth = Array(repeating: 0, count: 144)
    var misses = Array(repeating: 0, count: 144)
    var index = 17
    var digits = ""
    var checked = false
    var practicing = false
    var a: Int { index / 12 + 1 }
    var b: Int { index % 12 + 1 }
    var product: Int { a * b }
    var correct: Bool { Int(digits) == product }
    var flowers: Int { growth.filter { $0 == 3 }.count }
    var equation: String { "\(a) × \(b)" }

    func weight(_ i: Int) -> Int {
        if i == index { return 0 }
        if misses[i] > 0 { return 80 * misses[i] }
        return [3, 7, 9, 1][growth[i]]
    }
    func pick(_ ticket: Int) -> Int {
        var n = ticket
        for i in growth.indices {
            n -= weight(i)
            if n < 0 { return i }
        }
        return (index + 1) % 144
    }
    mutating func input(_ key: String) {
        if key == "enter" {
            if checked {
                let total = growth.indices.map(weight).reduce(0,+)
                index = pick(Int.random(in: 0..<total))
                checked = false
                digits = ""
            } else if !digits.isEmpty {
                checked = true
                if correct {
                    growth[index] = min(3, growth[index]+1)
                    misses[index] = max(0, misses[index]-1)
                } else {
                    growth[index] = max(0, growth[index]-1)
                    misses[index] = min(3, misses[index]+1)
                }
            }
        } else if !checked {
            if key == "erase" { digits = String(digits.dropLast()) }
            else if key.utf8.count == 1, let n = Int(key), digits.count < 3 {
                digits = (digits == "0" ? "" : digits) + String(n)
            }
        }
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ raw: String?) throws -> Garden {
        guard let raw else { return Garden() }
        let g = try JSONDecoder().decode(Garden.self, from: Data(raw.utf8))
        guard g.growth.count == 144, g.misses.count == 144,
              (g.growth + g.misses).allSatisfy({ (0...3).contains($0) }),
              g.growth.indices.contains(g.index), g.digits.count <= 3,
              g.digits.utf8.allSatisfy({ (48...57).contains($0) }),
              !g.checked || !g.digits.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        return g
    }
    static func example(_ practice: Bool) -> Garden {
        var g = Garden()
        g.practicing = practice
        g.index = 78
        for i in g.growth.indices {
            let r = (i*53 + i*i*13 + i/12*19) % 101
            g.growth[i] = r < 32 ? 3 : r % 3
        }
        g.growth[g.index] = 2
        return g
    }
}

final class PatchStore: ObservableObject {
    static let shared = PatchStore()
    @Published var garden = Garden()
    @Published var ready = false
    @Published var error = false
    private var saving = false
    private var pending: Garden?
    private let key = "times-garden-v1"
    init() { Task { await load() } }
    @MainActor func load() async {
        error = false
        do {
            garden = try Garden.read(try await DM.storageGet(key))
            ready = true
        } catch { self.error = true }
    }
    @MainActor func save() {
        guard ready else { return }
        pending = garden
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            while let snapshot = pending {
                pending = nil
                do {
                    try await DM.storageSet(key, snapshot.encoded())
                    error = false
                } catch { self.error = true; break }
            }
        }
    }
}
