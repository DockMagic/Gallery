import SwiftUI
import DockMagicKit

struct Mode: Equatable {
    static let roles = ["Owner","Group","Others"]
    static let actions = ["read","write","execute"]
    private static let letters = Array("rwxrwxrwx")
    private(set) var bits = 0o644
    init() {}
    init?(_ raw: String) {
        guard raw.utf8.count <= 64 else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.utf8.count == 3, value.utf8.allSatisfy({ (48...55).contains($0) }),
           let n = Int(value, radix: 8) { bits = n; return }
        guard value.count == 9 else { return nil }
        bits = 0
        for (i,ch) in value.enumerated() {
            if ch == Self.letters[i] { bits |= 256 >> i }
            else if ch != "-" { return nil }
        }
    }
    static func restore(_ raw: String?) -> Mode? {
        guard let raw else { return Mode() }
        if raw.count == 4 && raw.first == "0" { return Mode(String(raw.dropFirst())) }
        return Mode(raw)
    }
    func enabled(_ i: Int) -> Bool { (0..<9).contains(i) && bits & (256 >> i) != 0 }
    func flipped(_ i: Int) -> Mode {
        var mode = self
        if (0..<9).contains(i) { mode.bits ^= 256 >> i }
        return mode
    }
    var number: String { String(("00" + String(bits,radix:8)).suffix(3)) }
    var symbols: String { String(Self.letters.indices.map { enabled($0) ? Self.letters[$0] : "-" }) }
    var warning: Bool { enabled(7) }
    var command: String { "chmod " + number }
    var sentence: String {
        let clauses = ["The owner","the group","others"].enumerated().map { row, role in
            let verbs = (0..<3).filter { enabled(row*3+$0) }.map { Self.actions[$0] }
            if verbs.isEmpty { return role + (row == 2 ? " have no access" : " has no access") }
            return role + " can " + (verbs.count == 3 ? "read, write and execute" : verbs.joined(separator:" and "))
        }
        return clauses[0] + ", " + clauses[1] + ", and " + clauses[2] + "."
    }
}

enum Phase { case loading, ready, failed, unsaved, damaged }
final class PanelStore: ObservableObject {
    static let shared = PanelStore()
    static let key = "permission-breakers.mode"
    @Published var mode = Mode()
    @Published var phase = Phase.loading
    private var writing = false
    private init() { Task { await load() } }
    @MainActor func load() async {
        phase = .loading
        do {
            guard let value = Mode.restore(try await DM.storageGet(Self.key)) else {
                phase = .damaged
                return
            }
            mode = value
            phase = .ready
        } catch { phase = .failed }
    }
    @MainActor func set(_ value: Mode) {
        guard phase != .loading && phase != .failed else { return }
        mode = value
        phase = .ready
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while true {
                let snapshot = mode
                do { try await DM.storageSet(Self.key,snapshot.number) }
                catch { if snapshot == mode { phase = .unsaved; return } }
                if snapshot == mode { return }
            }
        }
    }
}
