import Foundation
import Combine
import DockMagicKit

typealias V = SIMD2<Double>
struct Frame {
    var p: V
    var angles: V
}
struct Run {
    static let hubs = [V(106,163),V(254,239)]
    static let pegs: [V] = {
        var list = [V]()
        for row in 0..<7 {
            for col in 0..<(row%2 == 0 ? 8 : 9) {
                let p = V(Double(min(335,max(25,40*col + (row%2 == 0 ? 40 : 20)))),Double(57+row*37))
                if hubs.allSatisfy({ hypot(($0-p).x,($0-p).y)>64 }) { list.append(p) }
            }
        }
        return list
    }()
    var frames = [Frame]()
    var nudges = 0
    var slot: Int { min(4,max(0,Int(frames.last!.p.x/72))) }
    var duration: Double { Double(frames.count-1)/60 }
    init(_ x: Double,_ angles: V) {
        var f = Frame(p:V(x,20),angles:angles)
        var v = V(0,0), spin = V.zero
        let dt = 1.0/240
        frames.append(f)
        var low = 20.0, stalled = 0
        for tick in 1...2880 {
            v.y += 745*dt
            f.p += v*dt
            f.angles += spin*dt
            spin *= 0.992
            // Resolve a circular contact against a fixed peg or a rotating blade.
            func hit(_ point: V,_ radius: Double,_ mill: Int? = nil) {
                let d = f.p-point
                guard abs(d.x)<radius && abs(d.y)<radius else { return }
                let length = hypot(d.x,d.y)
                guard length<radius else { return }
                let n = length>0 ? d/length : V(0,-1)
                f.p += n*(radius-length)
                var lever = 0.0, relative = v.x*n.x+v.y*n.y
                if let i = mill {
                    let r = point-Self.hubs[i]
                    lever = r.x*n.y-r.y*n.x
                    relative -= spin[i]*lever
                }
                guard relative<0 else { return }
                let impulse = -1.62*relative/(1+lever*lever/760)
                v += n*impulse
                if let i = mill { spin[i] -= lever*impulse/760 }
                if abs(v.x)<1 && abs(n.x)<0.001 { v.x = f.p.x<180 ? 9 : -9 }
            }
            for p in Self.pegs { hit(p,15) }
            for i in 0..<2 {
                let hub = Self.hubs[i], r = f.p-hub
                if abs(r.x)>54 || abs(r.y)>54 { continue }
                hit(hub,17)
                for j in 0..<4 {
                    let a = f.angles[i]+Double(j)*Double.pi/2
                    let u = V(cos(a),sin(a))
                    let delta = f.p-hub
                    hit(hub+u*min(36,max(0,delta.x*u.x+delta.y*u.y)),14,i)
                }
            }
            if f.p.y>304 {
                for i in 1...4 { hit(V(Double(i*72),max(321,f.p.y)),13) }
            }
            if f.p.x<9 { f.p.x = 9; v.x = abs(v.x)*0.68 }
            if f.p.x>351 { f.p.x = 351; v.x = -abs(v.x)*0.68 }
            if f.p.y<10 { f.p.y = 10; v.y = abs(v.y)*0.6 }
            if f.p.y>=344 { f.p.y = 344; break }
            stalled += 1
            if f.p.y>low+3 { low = f.p.y; stalled = 0 }
            if stalled>330 {
                nudges += 1
                v = V(f.p.x<180 ? 155 : -155,-120)
                stalled = 0
            }
            if tick%4 == 0 { frames.append(f) }
        }
        frames.append(f)
        for _ in 0..<30 {
            f.angles += spin/60
            spin *= 0.88
            frames.append(f)
        }
    }
}

struct Round: Codable {
    static let values = [10,25,50,5,15]
    var cups = values
    var aim = 180.0
    var angles = V(0.4,-0.3)
    var left = 10, score = 0, best = 0, last = 0
    var day = Date()
    mutating func rollover(_ now: Date = Date(), calendar: Calendar = .current) {
        if !calendar.isDate(day,inSameDayAs:now) { best = 0; day = now }
    }
    mutating func land(_ slot:Int, now:Date = Date()) {
        guard left>0, cups.indices.contains(slot) else { return }
        rollover(now)
        last = cups[slot]
        score += last
        best = max(best,score)
        left -= 1
        let shift = left%2 == 0 ? 2 : 1
        cups = Array(cups.dropFirst(shift)+cups.prefix(shift))
    }
    static func parse(_ raw:String) throws -> Round {
        let r = try JSONDecoder().decode(Self.self,from:Data(raw.utf8))
        guard r.cups.sorted()==values.sorted(), (0...10).contains(r.left),
              (10...350).contains(r.aim), (0...500).contains(r.best),
              (0...((10-r.left)*50)).contains(r.score),
              abs(r.angles.x)<10000, abs(r.angles.y)<10000,
              (values+[0]).contains(r.last) else { throw CocoaError(.coderReadCorrupt) }
        return r
    }
    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
}

struct Celebration {
    static let duration = 2.5
    let start = Date()
    let reduced: Bool
    func brightness(_ index: Int, count: Int, tile: Bool, elapsed: Double) -> Double {
        guard elapsed >= 0, elapsed < Self.duration else { return 0 }
        if reduced { return 1 }
        let phase = elapsed / Self.duration
        if tile { return 0.5 + 0.5*cos(phase*8*Double.pi) }
        let trail = phase*2 - Double(index)/Double(count)
        let distance = trail - floor(trail)
        return max(0, 1 - min(distance*4, (1-distance)*24))
    }
}

final class Game: ObservableObject {
    static let shared = Game()
    @Published var round = Round()
    @Published var ready = false; @Published var failed = false; @Published var unsaved = false
    @Published var flight: Run?
    @Published var celebration: Celebration?
    private func celebrate(reduced: Bool) {
        let lights = Celebration(reduced: reduced)
        celebration = lights
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Celebration.duration))
            if celebration?.start == lights.start { celebration = nil }
        }
    }
    var start = Date()
    private var write: Task<Void,Never>?
    private var bag = Set<AnyCancellable>()
    init() {
        NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main)
            .sink { [weak self] _ in self?.round.rollover() }.store(in:&bag)
        Task { await load() }
    }
    @MainActor func load() async {
        failed = false
        do {
            if let str = try await DM.storageGet("pegfall") { round = try Round.parse(str) }
            round.rollover()
            ready = true
        } catch { failed = true }
    }
    func save() {
        let previous = write, snapshot = round
        write = Task { @MainActor in
            await previous?.value
            do {
                let str = try snapshot.encoded()
                try await DM.storageSet("pegfall", str)
                unsaved = false
            } catch {
                unsaved = true
            }
        }
    }
    func drop(reduced: Bool) {
        guard ready, flight == nil else { return }
        if round.left == 0 {
            round = Round(best:round.best,day:round.day)
            round.rollover()
            save()
            return
        }
        let run = Run(round.aim,round.angles)
        start = Date()
        flight = run
        Task { @MainActor in
            // The last half second of frames lets the mills coast after impact.
            if !reduced { try? await Task.sleep(for:.seconds(run.duration - 0.5)) }
            if round.cups[run.slot] == 50 { celebrate(reduced: reduced) }
            if !reduced { try? await Task.sleep(for:.seconds(0.5)) }
            round.angles = run.frames.last!.angles
            for i in 0..<2 { round.angles[i].formTruncatingRemainder(dividingBy:2*Double.pi) }
            round.land(run.slot)
            flight = nil
            save()
        }
    }
}
