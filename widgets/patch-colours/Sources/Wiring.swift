import SwiftUI
import DockMagicKit

enum Pair: String {
    case orange = "Orange", green = "Green", blue = "Blue", brown = "Brown"
    var colour: Color {
        switch self {
        case .green: Color(red:0.06, green:0.76, blue:0.34)
        case .orange: Color(red:1, green:0.44, blue:0.04)
        case .blue: Color(red:0.07, green:0.49, blue:1)
        case .brown: Color(red:0.63, green:0.33, blue:0.19)
        }
    }
}
struct Wire: Identifiable {
    var id: Int
    var pair: Pair
    var striped: Bool { id % 2 == 1 }
    var name: String { (striped ? "White/" : "") + pair.rawValue }
}
struct Wiring: Codable, Equatable {
    var standard = "T568B"
    var clip = false
    var crossover = false
    var second = false
    var step = 0
    var count = 0
    var other: String { crossover ? (standard == "T568B" ? "T568A" : "T568B") : standard }
    var active: String { second ? other : standard }
    func wires(tile: Bool = false) -> [Wire] {
        let a = (tile ? standard : active) == "T568A"
        let p: Pair = a ? .green : .orange
        let q: Pair = a ? .orange : .green
        let result = [p,p,q,.blue,.blue,q,.brown,.brown].enumerated().map { Wire(id:$0.offset+1,pair:$0.element) }
        return clip && !tile ? Array(result.reversed()) : result
    }
    mutating func advance() { step = (0..<8).contains(step) ? step+1 : 0 }
    mutating func add() { if count < Int.max { count += 1 } }
    mutating func undo() { if count > 0 { count -= 1 } }
    init() {}
    enum Keys: String,CodingKey { case standard,clip,crossover,second,step,count }
    init(from decoder: Decoder) throws {
        let k = try decoder.container(keyedBy:Keys.self)
        standard = try k.decodeIfPresent(String.self,forKey:.standard) ?? standard
        count = try k.decodeIfPresent(Int.self,forKey:.count) ?? 0
        guard ["T568A","T568B"].contains(standard), count >= 0, !k.allKeys.isEmpty else { throw Failure.invalid }
        clip = try k.decodeIfPresent(Bool.self,forKey:.clip) ?? false
        crossover = try k.decodeIfPresent(Bool.self,forKey:.crossover) ?? false
        second = try crossover && ( k.decodeIfPresent(Bool.self,forKey:.second) ?? false)
        let n = try k.decodeIfPresent(Int.self,forKey:.step) ?? 0
        step = (0...8).contains(n) ? n : 0
    }
    enum Failure: Error { case invalid }
    func saved() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ value:String?) throws -> Wiring {
        guard let value else { return Wiring() }
        if let n = Int(value), n >= 0 { var w = Wiring(); w.count = n; return w }
        return try JSONDecoder().decode(Wiring.self,from:Data(value.utf8))
    }
}
@MainActor final class Bench: ObservableObject {
    static let shared = Bench()
    enum Phase { case start, loading, ready, unreadable, unsaved }
    @Published var phase = Phase.start
    @Published var value = Wiring()
    let key = "patch-colours"
    private var writing = false
    func load() {
        guard phase == .start || phase == .unreadable else { return }
        phase = .loading
        Task {
            do {
                value = try Wiring.read(try await DM.storageGet(key))
                phase = .ready
            } catch { phase = .unreadable }
        }
    }
    func save() {
        guard !writing, phase == .ready || phase == .unsaved else { return }
        writing = true
        Task {
            defer { writing = false }
            do {
                while true {
                    let snapshot = value
                    try await DM.storageSet(key,snapshot.saved())
                    if snapshot == value { phase = .ready; break }
                }
            } catch { phase = .unsaved }
        }
    }
    func display(_ preview:Bool,_ state:PreviewState?,_ example:String?) -> Wiring {
        guard preview else { return value }
        var w = Wiring()
        if state != .empty && state != .failed && state != .loading { w.count = 24 }
        if example != nil {
            w.standard = "T568A"
            w.crossover = true
            w.second = true
            w.clip = true
            w.step = 3
        }
        return w
    }
}
