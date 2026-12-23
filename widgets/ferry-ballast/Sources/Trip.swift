import Foundation
import SwiftUI
import DockMagicKit
import Combine

enum Vehicle: Int, Codable, CaseIterable {
    case car = 1, van, bus, truck
    var name: String {
        switch self {
        case .car: "Car"
        case .van: "Van"
        case .bus: "Bus"
        case .truck: "Truck"
        }
    }
    static func arrive() -> Self { allCases.randomElement() ?? .car }
}

struct Boarding: Codable, Equatable {
    let lane: Int
    let vehicle: Vehicle
    var moment: Int { (lane - 3) * vehicle.rawValue }
}

struct Trip: Codable, Equatable {
    static let limit = 12
    private(set) var loads: [Boarding] = []
    private(set) var queue: [Vehicle]
    private(set) var passes = 2
    init(queue: [Vehicle] = [.arrive(), .arrive(), .arrive()]) { self.queue = queue }

    var tilt: Int { loads.reduce(0) { $0 + $1.moment } }
    var listed: Bool { abs(tilt) > Self.limit }
    var ended: Bool { listed || loads.count == 21 }
    var score: Int { loads.dropLast(listed ? 1 : 0).reduce(0) { $0 + $1.vehicle.rawValue } }
    var degrees: Double { listed ? (tilt < 0 ? -22 : 22) : Double(tilt) * 10 / Double(Self.limit) }
    func count(_ lane: Int) -> Int { loads.filter { $0.lane == lane }.count }
    func prediction(_ lane: Int) -> Int? {
        guard (0..<7).contains(lane), count(lane) < 3, !ended, queue.count == 3,
              let lead = queue.first else { return nil }
        return tilt + Boarding(lane: lane, vehicle: lead).moment
    }
    mutating func play(_ lane: Int?, next: Vehicle = .arrive()) -> Bool {
        guard !ended, queue.count == 3, let lead = queue.first else { return false }
        if let lane {
            guard prediction(lane) != nil else { return false }
            loads.append(Boarding(lane: lane, vehicle: lead))
        } else {
            guard passes > 0 else { return false }
            passes -= 1
        }
        queue = Array(queue.dropFirst()) + [next]
        return true
    }
}

enum SaveIssue: Error { case invalid, unread }

struct Logbook: Equatable {
    struct Save: Codable, Equatable {
        var version: Int? = 1
        var record: Int = 0
        var trip: Trip?
    }
    private(set) var page: Save?
    mutating func read(_ raw: String?) throws {
        page = nil
        guard let raw else { page = Save(); return }
        guard raw.utf8.count <= 8192 else { throw SaveIssue.invalid }
        var saved = try JSONDecoder().decode(Save.self, from: Data(raw.utf8))
        guard (0...1).contains(saved.version ?? 0), (0...84).contains(saved.record) else { throw SaveIssue.invalid }
        if let game = saved.trip {
            guard game.queue.count == 3, game.loads.count <= 21, (0...2).contains(game.passes) else { throw SaveIssue.invalid }
            // Replay the prefix before evaluating arithmetic on decoded lane indices.
            var depths = Array(repeating: 0, count: 7)
            var moment = 0
            for item in game.loads {
                guard depths.indices.contains(item.lane), depths[item.lane] < 3,
                      abs(moment) <= Trip.limit else { throw SaveIssue.invalid }
                depths[item.lane] += 1
                moment += item.moment
            }
            saved.record = max(saved.record, game.score)
        }
        saved.version = 1
        page = saved
    }
    func encoded() throws -> String {
        guard let page else { throw SaveIssue.unread }
        return String(decoding: try JSONEncoder().encode(page), as: UTF8.self)
    }
    enum Order { case start, load(Int), refuse, clear }
    mutating func apply(_ order: Order) -> Bool {
        guard var saved = page else { return false }
        switch order {
        case .clear: saved = Save()
        case .start: saved.trip = Trip()
        case .load(let lane):
            guard saved.trip?.play(lane) == true else { return false }
        case .refuse:
            guard saved.trip?.play(nil) == true else { return false }
        }
        saved.record = max(saved.record, saved.trip?.score ?? 0)
        page = saved
        return true
    }
}

struct Movement {
    static let contact = 0.4
    static let swingDuration = 1.6
    let old: Trip
    let lane: Int?
    let start = ProcessInfo.processInfo.systemUptime
    var elapsed: Double { ProcessInfo.processInfo.systemUptime - start }
    var duration: Double { lane == nil ? 0.45 : Self.contact + Self.swingDuration }
}

@MainActor
final class Harbor: ObservableObject {
    static let shared = Harbor()
    private static let key = "ferry-ballast.log"
    enum Status { case loading, ready, readError, writeError }
    @Published private(set) var status: Status = .loading
    @Published private(set) var book = Logbook()
    @Published private(set) var movement: Movement?
    @Published private(set) var saving = false
    private init() { Task { await restore() } }
    private func restore() async {
        do {
            let raw = try await DM.storageGet(Self.key)
            try book.read(raw)
            status = .ready
        } catch { status = .readError }
    }
    func retry() {
        if status == .readError {
            status = .loading
            Task { await restore() }
        } else if status == .writeError && !saving { persist() }
    }
    private func persist() {
        saving = true
        Task {
            do {
                try await DM.storageSet(Self.key, book.encoded())
                status = .ready
            } catch { status = .writeError }
            saving = false
        }
    }
    func act(_ order: Logbook.Order, reduced: Bool) {
        guard status == .ready, !saving, movement == nil else { return }
        let old = book.page?.trip
        guard book.apply(order) else { return }
        if let old, !reduced {
            switch order {
            case .load(let lane): movement = Movement(old: old, lane: lane)
            case .refuse: movement = Movement(old: old, lane: nil)
            default: break
            }
            if let movement {
                Task {
                    try? await Task.sleep(for: .seconds(movement.duration))
                    self.movement = nil
                }
            }
        }
        persist()
    }
}

struct SceneData {
    var status: Harbor.Status
    var save: Logbook.Save?
    var move: Movement?
    var game: Trip? { save?.trip }
    var record: Int { save?.record ?? 0 }

    init(saved: Logbook.Save, move: Movement?) {
        status = .ready
        self.save = saved
        self.move = move
    }

    @MainActor init(_ model: Harbor, _ preview: Bool, _ state: PreviewState?, _ example: String?, _ reduced: Bool) {
        if !preview {
            status = model.status
            save = model.book.page
            move = reduced ? nil : model.movement
            return
        }
        status = .ready
        switch state {
        case .empty: save = .init()
        case .loading: status = .loading
        case .failed: status = .readError
        default:
            var game = Trip(queue: [.truck, .car, .bus])
            let lanes: [Int]
            if example == "At limit" { lanes = [6] }
            else if example == "Full deck" { lanes = Array(repeating: [3,2,4,1,5,0,6], count: 3).flatMap { $0 } }
            else if example == "Listed" { lanes = [0, 1] }
            else { lanes = [2, 6, 4, 1, 3, 5, 0, 4, 5, 4] }
            let arrivals: [Vehicle] = [.van,.car,.truck,.van,.bus,.car,.truck,.bus,.car,.van]
            for (i, lane) in lanes.enumerated() {
                _ = game.play(lane, next: example == "Full deck" ? .van : arrivals[i % arrivals.count])
            }
            save = .init(record: 54, trip: game)
        }
    }
}
