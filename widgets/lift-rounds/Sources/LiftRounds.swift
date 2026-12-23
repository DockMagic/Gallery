import SwiftUI
import DockMagicKit
import Combine

struct LiftRounds: DockWidget {
    let id = "lift-rounds"
    let name = "Lift Rounds"
    let symbol = "arrow.up.arrow.down"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 704, height: 600)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["First stop", "Shared landing", "Closed doors", "Complete", "Longer route"] }
    func tile(_ c: TileContext) -> some View { LiftTile(c: c) }
    func popup(_ c: PopupContext) -> some View { LiftPopup(c: c) }
}

struct Position {
    let floor: Double
    let closed: Double
    var glow: Double = 0
}

struct Trip {
    let from: Int
    let to: Int
    enum Kind { case ride, finish, replay }
    var kind: Kind = .ride
    var began = ProcessInfo.processInfo.systemUptime
    var glide: Double { from == to ? 0 : 0.2 + Double(abs(to - from)) * 0.2 }
    var closeTime: Double { kind == .replay ? 0 : 0.2 }
    var duration: Double { kind == .finish ? 0.8 : closeTime + glide + 0.2 }
    func position(_ elapsed: Double) -> Position {
        func ease(_ t: Double) -> Double {
            let u = min(1, max(0, t))
            return u * u * (3 - 2 * u)
        }
        if kind == .finish {
            let glow = ease((elapsed - 0.2)/0.2) * ease((duration - elapsed)/0.4)
            return Position(floor:Double(from), closed:ease(elapsed/0.2), glow:glow)
        }
        let opening = ease((duration - elapsed) / 0.2)
        let panels = kind == .replay ? opening : min(ease(elapsed/0.2), opening)
        let motion = glide == 0 ? 1 : ease((elapsed - closeTime) / glide)
        return Position(floor: Double(from) + motion * Double(to - from), closed: panels)
    }
}

struct Transfer {
    let index: Int
    let boarding: Bool
    let floor: Int
    let began = ProcessInfo.processInfo.systemUptime
    // Guest identities stay in their original floor order in storage.
    var row: Int { 5 - index }
    var duration: Double { abs(6 - floor - row) > 2 ? 0.5 : 0.4 }
    func fraction(_ elapsed: Double) -> Double {
        let t = min(1,max(0,elapsed / duration))
        let progress = t*t*(3-2*t)
        return boarding ? progress : 1-progress
    }
}

enum Mode { case loading, failed, ready, unsaved }

struct Round {
    var date = Date()
    var mode = Mode.loading
    var record: Record?
    var best: Int?
    var trip: Trip?
    var transfer: Transfer?
    var moving: Bool { trip != nil || transfer != nil }
    var riders: [Int] {
        guard let stop else { return [] }
        return stop.places.indices.filter { stop.places[$0] == 0 && $0 != transfer?.index }
    }
    var day: Int { Hotel.day(date) }
    var hotel: Hotel { Hotel(day: day) }
    var stop: Stop? { record?.stop }
    var finished: Bool { stop?.done(hotel) == true }
    var showingResult: Bool { finished && transfer == nil }
    var hasDial: Bool { mode == .ready && record != nil }
    var shorterToday: Int? {
        guard showingResult, let personal = record?.personal, let stop, personal < stop.distance else { return nil }
        return personal
    }
    var summary: String {
        guard let stop, let best else { return "All guests are home." }
        let home = "All home in \(stop.distance) floors."
        return stop.distance == best ? home + " Perfect route!" : home + " The best route takes \(best)."
    }
    var caption: String {
        switch mode {
        case .failed: return "Retry"
        case .unsaved: return "Unsaved"
        case .loading: return "Loading"
        case .ready:
            guard let stop else { return "Play" }
            return showingResult ? "Done, \(stop.distance) floors" : "Floor \(stop.floor)"
        }
    }
    var position: Position {
        if let trip { return trip.position(ProcessInfo.processInfo.systemUptime - trip.began) }
        return Position(floor: Double(stop?.floor ?? 1), closed: showingResult || stop == nil ? 1 : 0)
    }

    static func preview(_ state: PreviewState?, _ example: String?) -> Round {
        let date = Calendar(identifier:.gregorian).date(from:DateComponents(year:2026,month:12,day:24,hour:12))
        var r = Round(date: date ?? Date(timeIntervalSince1970: 1798113600), mode: .ready)
        if state == .failed { r.mode = .failed }
        if state == .loading { r.mode = .loading }
        guard state != .empty, r.mode == .ready else { return r }
        let hotel = r.hotel
        r.best = hotel.minimum()
        var stop = Stop(floor: 3, places: hotel.guests.map(\.start), distance: 2)
        stop.places[0] = 0
        stop.places[2] = 0
        r.record = Record(stop: stop, previous: hotel.initial)
        if example == "First stop" { r.record = Record(stop:hotel.initial) }
        if example == "Shared landing" {
            r.record = Record(stop: Stop(floor:2, places:[2,2,2,2,2,2], distance:21))
        }
        if example == "Complete" || example == "Longer route" {
            let distance = (r.best ?? 12) + (example == "Longer route" ? 4 : 0)
            r.record = Record(stop: Stop(floor: 1 + distance % 2, places: hotel.guests.map(\.to), distance: distance), personal: example == "Longer route" ? distance - 2 : distance)
        }
        return r
    }
}

@MainActor
final class Desk: ObservableObject {
    static let shared = Desk()
    @Published private(set) var round = Round()
    private var archive = Archive()
    private var keyDay: Int?
    private var reading = false
    private var saving = false
    private var pending: Record?
    private var observers = Set<AnyCancellable>()

    init() {
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.sync() }.store(in: &observers)
        }
    }

    func sync(retry: Bool = false) {
        guard !reading, !saving else { return }
        if round.mode == .unsaved {
            if retry { flush() }
            return
        }
        let date = Date(), day = Hotel.day(date)
        guard keyDay != day || (retry && round.mode == .failed) else { return }
        reading = true
        keyDay = day
        round = Round(date: date)
        archive = Archive()
        Task {
            do {
                let raw = try await DM.storageGet("lift-\(day)")
                let h = Hotel(day: day)
                let r = try archive.read(raw, hotel: h)
                round = Round(date: date, mode: .ready, record: r, best: r == nil ? nil : h.minimum())
            } catch { round.mode = .failed }
            reading = false
            if Hotel.day(Date()) != day { sync() }
        }
    }

    private func flush() {
        guard !saving, let day = keyDay, archive.readable else { return }
        saving = true
        Task {
            do {
                while let r = pending {
                    let value = try archive.save(r, hotel: Hotel(day: day))
                    pending = nil
                    try await DM.storageSet("lift-\(day)", value)
                }
                round.mode = .ready
            } catch {
                pending = round.record
                round.mode = .unsaved
            }
            saving = false
            sync()
        }
    }

    private func animate(_ trip:Trip) {
        round.trip = trip
        Task {
            try? await Task.sleep(for: .seconds(trip.duration))
            if round.trip?.began == trip.began { round.trip = nil }
        }
    }

    enum Action { case start, ride(Int), guest(Int), undo }
    func act(_ action: Action, reduce: Bool) {
        guard round.mode == .ready, !round.moving, archive.readable,
              let day = keyDay, day == Hotel.day(Date()) else { sync(); return }
        let hotel = Hotel(day: day)
        var r = round.record ?? Record(stop: hotel.initial)
        let old = r.stop.floor
        let replay = round.finished
        switch action {
        case .start:
            if round.best == nil { round.best = hotel.minimum() }
            r = Record(stop: hotel.initial, personal: r.personal)
        case .undo:
            guard let prev = r.previous else { return }
            r.stop = prev
            r.previous = nil
        case .ride(let floor):
            guard let next = r.stop.go(floor, in: hotel) else { return }
            r.apply(next, hotel: hotel)
        case .guest(let index):
            guard let next = r.stop.toggle(index, in: hotel) else { return }
            r.apply(next, hotel: hotel)
            if !reduce {
                let move = Transfer(index:index,boarding:next.places[index] == 0,floor:old)
                round.transfer = move
                Task {
                    try? await Task.sleep(for:.seconds(move.duration))
                    guard round.transfer?.began == move.began else { return }
                    if round.finished { animate(Trip(from:old, to:old, kind:.finish)) }
                    round.transfer = nil
                }
            }
        }
        if !reduce && (old != r.stop.floor || replay) {
            animate(Trip(from:old, to:r.stop.floor, kind:replay ? .replay : .ride))
        }
        round.record = r
        pending = r
        flush()
    }
}
