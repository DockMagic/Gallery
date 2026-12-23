import Foundation
import SwiftUI
import DockMagicKit

struct Ledger: Codable, Equatable {
    var last: Int?
    var pins = [Int]()
    var query = ""
    var updated: Date?
    mutating func pick(_ id: Int, at date: Date = Date()) {
        guard Room.get(id) != nil else { return }
        last = id
        updated = date
    }
    mutating func toggle(_ id: Int) {
        guard Room.get(id) != nil else { return }
        if pins.contains(id) { pins.removeAll { $0 == id } }
        else { pins.insert(id, at:0) }
    }
    func encode() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ string: String?) throws -> Ledger {
        guard let string else { return Ledger() }
        let data = Data(string.utf8)
        struct Legacy: Decodable {
            var last, lastCode: Int?
            var pins, favorites: [Int]?
            var query: String?
            var updated: Date?
        }
        let old = try JSONDecoder().decode(Legacy.self, from:data)
        var seen = Set<Int>()
        return Ledger(last: Room.get(old.last ?? old.lastCode)?.id,
                      pins:(old.pins ?? old.favorites ?? []).filter { Room.get($0) != nil && seen.insert($0).inserted },
                      query:old.query ?? "", updated:old.updated)
    }
}

@MainActor final class Desk: ObservableObject {
    static let shared = Desk()
    @Published var book = Ledger()
    @Published var ready = false
    @Published var failed = false
    private var busy = false
    private let key = "status-hotel.ledger"
    func load() async {
        guard !ready, !busy else { return }
        busy = true
        failed = false
        defer { busy = false }
        do {
            book = try Ledger.read(try await DM.storageGet(key))
            ready = true
        } catch { failed = true }
    }
    func save() {
        guard ready, !busy else { return }
        busy = true
        Task {
            defer { busy = false }
            while true {
                let snapshot = book
                do {
                    try await DM.storageSet(key, try snapshot.encode())
                    failed = false
                } catch { failed = true }
                if snapshot == book { break }
            }
        }
    }
}
