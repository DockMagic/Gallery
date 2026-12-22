import Foundation
import Combine
import DockMagicKit

enum Pattern: String, CaseIterable, Codable {
    case poppy = "Vermilion", sun = "Golden ink", cap = "Red cap"
    case calico = "Calico", night = "Midnight"
}

struct Koi: Codable, Equatable {
    var name: String
    var pattern: Pattern

    static func clean(_ text: String) -> String {
        String(text.filter { !$0.isNewline && !$0.isASCIIControl }.prefix(16))
    }
    func title(_ index: Int) -> String {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? "Koi \(index + 1)" : value
    }
}

private extension Character {
    var isASCIIControl: Bool {
        guard let n = asciiValue else { return false }
        return n < 32 || n == 127
    }
}

struct Pond: Codable, Equatable {
    var pair = [Koi(name: "Poppy", pattern: .poppy), Koi(name: "Saffron", pattern: .sun)]
    private(set) var meals = 0
    private(set) var lastDay: Int?
    var scale: Double { 1 + 0.012 * Double(meals) }

    static func day(_ date: Date, zone: TimeZone = .current) -> Int {
        // Use the offset at this instant, including either side of a clock change.
        let local = date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))
        return Int(floor(local / 86400)) + 719163
    }
    mutating func feed(_ date: Date, zone: TimeZone = .current) {
        let today = Self.day(date, zone: zone)
        guard today > (lastDay ?? 0) else { return }
        meals = min(15, meals + 1)
        lastDay = today
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ data: String?) throws -> Pond {
        guard let data else { return Pond() }
        var p = try JSONDecoder().decode(Pond.self, from: Data(data.utf8))
        guard p.pair.count == 2, (0...15).contains(p.meals),
              (p.lastDay ?? 1) > 0 else { throw CocoaError(.coderReadCorrupt) }
        for i in p.pair.indices { p.pair[i].name = Koi.clean(p.pair[i].name) }
        return p
    }
}

final class PondModel: ObservableObject {
    static let shared = PondModel()
    enum Status { case loading, ready, failed, unsaved }
    @Published private(set) var pond = Pond()
    @Published private(set) var status = Status.loading
    @Published private(set) var drops: [Drop] = []
    private var writing = false
    private let key = "koi-saucer-v1"
    private init() { Task { await load() } }

    @MainActor func load() async {
        if status == .unsaved { save(); return }
        status = .loading
        do {
            pond = try Pond.read(try await DM.storageGet(key))
            status = .ready
        } catch { status = .failed }
    }
    func change(_ i: Int, _ fish: Koi) {
        guard status == .ready || status == .unsaved else { return }
        pond.pair[i] = fish
        save()
    }
    func sprinkle(_ point: CGPoint, now: Date) {
        let t = now.timeIntervalSinceReferenceDate
        if status == .ready || status == .unsaved {
            let old = pond
            pond.feed(now)
            if pond != old || status == .unsaved { save() }
        }
        let drop = Drop(point, at: t, previous: drops.last, scale: pond.scale)
        drops = Array(drops.filter { t - $0.time < 4 }.suffix(11)) + [drop]
    }
    // One writer, with the most recent edit queued while storage is busy.
    private func save() {
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            var snapshot: Pond
            repeat {
                snapshot = pond
                do {
                    try await DM.storageSet(key, snapshot.encoded())
                    status = .ready
                } catch { status = .unsaved }
            } while snapshot != pond
            writing = false
        }
    }
}

extension CGPoint {
    static func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x:a.x+b.x, y:a.y+b.y) }
    static func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x:a.x-b.x, y:a.y-b.y) }
    static func * (a: CGPoint, b: Double) -> CGPoint { CGPoint(x:a.x*b, y:a.y*b) }
    static func unit(_ a: Double) -> CGPoint { CGPoint(x:cos(a), y:sin(a)) }
    var length: Double { hypot(x,y) }
    var angle: Double { atan2(y,x) }
    func limited(_ r: Double) -> CGPoint { length > r ? self * (r / length) : self }
}
func wrap(_ a: Double) -> Double { atan2(sin(a),cos(a)) }
func ease(_ f: Double) -> Double {
    let t = max(0,min(1,f))
    return t*t*(3-2*t)
}

struct Pose {
    var center: CGPoint
    var heading: Double
    static func glide(_ i: Int, _ t: Double) -> Pose {
        let a = t*0.226 + 0.16*sin(t*0.47) + Double(i)*3.14 + 0.35*sin(t*0.27+Double(i)) - 2.61
        let r = 88 + 17*sin(t*0.34+Double(i)*2)
        return Pose(center: .unit(a)*r, heading: a + 1.42 + 0.24*sin(0.54*t+Double(i)))
    }
    func toward(_ other: Pose, position: Double, turn: Double) -> Pose {
        Pose(center:center + (other.center-center)*ease(position),
             heading:heading + wrap(other.heading-heading)*ease(turn))
    }
}

struct Drop {
    let point: CGPoint
    let time: Double
    let starts: [Pose]
    let aims: [Pose]
    let arrivals: [Double]

    init(_ p: CGPoint, at t: Double, previous: Drop?, scale: Double) {
        point = p.limited(170)
        time = t
        let from = (0..<2).map { previous?.pose($0,t) ?? Pose.glide($0,t) }
        starts = from
        let food = p.limited(159)
        let axis = (from[1].center-from[0].center).angle
        // Assign the landing points in the same order as the two swimmers.
        let base = food.length > 64 ? food.angle : axis - .pi/2
        let order = sin(axis-base) >= 0 ? 1.0 : -1.0
        aims = (0..<2).map { i in
            let side = i == 0 ? order : -order
            let h = base + side*(food.length > 64 ? 0.69 : 1.52)
            let nose = food - CGPoint.unit(base + .pi/2)*(side*12)
            return Pose(center:nose - CGPoint.unit(h)*((i == 0 ? 48 : 44)*scale),heading:h)
        }
        arrivals = from.map { pose in
            let delta = food-pose.center
            let turn = abs(wrap(delta.angle-pose.heading))
            return 1.03 + delta.length/158 + 0.26*turn
        }
    }
    func pose(_ i: Int, _ t: Double) -> Pose {
        let elapsed = t-time, arrival = arrivals[i]
        let aim = aims[i]
        let normal = Pose.glide(i,t)
        if elapsed < arrival {
            let u = elapsed/arrival
            let start = starts[i]
            let approach = (point.limited(159)-start.center).angle
            var pose = start.toward(aim,position:u,turn:u)
            let turn = wrap(approach-start.heading)
            pose.heading = start.heading + turn*ease(u*1.95) + wrap(aim.heading-approach)*ease((u-0.44)/0.56)
            return pose
        }
        let u = (elapsed-arrival-0.56)/4.1
        if u >= 1 { return normal }
        if u <= 0 { return aim }
        // Turn into the return leg, then join the current tangent of the orbit.
        let halfway = Pose.glide(i,time+arrival+0.56+2.05)
        let course = (halfway.center-aim.center).angle
        var pose = aim.toward(normal,position:u,turn:u)
        let turn = wrap(course-aim.heading)*ease(u*2.4)
        let join = wrap(halfway.heading-course)+normal.heading-halfway.heading
        pose.heading = aim.heading + turn + join*ease((u-0.37)/0.63)
        return pose
    }
}
