import SwiftUI
import DockMagicKit
import Combine

struct Run: Codable, Equatable {
    var stack = [Pebble]()
    var held = Pebble(1, 2, base: true)
    var portrait = [Pebble]()
    var height = 0.0
    var over = false
    var pending = false
    var record: Double { portrait.map(\.top).max() ?? 0 }
    var ceiling: Double { max(27, height + 17) }

    mutating func prepare() {
        let first = stack.isEmpty
        let tone = first ? 0 : (stack.last!.tone + Int.random(in:1...4))%5
        held = Pebble(.random(in:1...UInt64.max),tone,base:first)
        held.p = V(first ? 0 : Double.random(in:-11...11), ceiling)
        held.angle = first ? 0.11 : Double.random(in:-0.58...0.58)
    }
    mutating func aim(_ x: Double, turn: Double = 0) {
        guard !over, !pending else { return }
        // Leave room for a long first stone to roll onto its flat side.
        let reach = stack.isEmpty ? 7.0 : 18.0
        held.p.x = min(reach,max(-reach,x))
        held.angle = (held.angle+turn).truncatingRemainder(dividingBy:2 * .pi)
    }
    mutating func finish(_ sim: Balance) {
        stack = sim.stones
        pending = false
        over = sim.fallen
        if !over {
            height = stack.map(\.top).max() ?? 0
            if height > record { portrait = stack }
            prepare()
        }
    }

    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self),as:UTF8.self) }
    enum ArchiveError: Error { case invalid }
    static func decode(_ string: String) throws -> Run {
        let run = try JSONDecoder().decode(Self.self, from: Data(string.utf8))
        guard run.height >= 0, run.height < 10000, !(run.over && run.pending),
              (run.stack + run.portrait + [run.held]).allSatisfy({ s in
                  (0..<5).contains(s.tone) && s.local.count >= 3 && s.invMass > 0 && s.invI > 0 &&
                  s.width > 0 && s.depth > 0 && abs(s.p.x) < 100 && abs(s.p.y) < 10100 &&
                  s.local.allSatisfy { $0.length < 30 }
              }) else { throw ArchiveError.invalid }
        return run
    }

    static func example(empty: Bool, fallen: Bool) -> Run {
        var run = Run()
        let sizes = [V(24,7.2), V(20,6.1), V(16,7.4), V(14,5), V(11,5.6), V(8,4)]
        for i in sizes.indices where !empty {
            var s = Pebble(UInt64([6,12,31,57,8,81][i]),[0,1,3,2,4,1][i],size:sizes[i])
            s.angle = [0.03,-0.065,0.07,-0.03,0.02,0.04][i]
            s.p.x = [0,-0.6,0.35,0.9,-0.25,-0.6][i]
            s.p.y = run.height-s.bottom-(i == 0 ? 0 : 0.46)
            run.height = s.top
            run.portrait.append(s)
        }
        run.stack = Array(run.portrait.prefix(4))
        run.height = run.stack.last?.top ?? 0
        run.held = Pebble(38,empty ? 0 : 4,size:empty ? V(24,8) : V(14.5,6.2))
        run.held.angle = 0.13
        run.held.p = V(empty ? 0 : -3,run.ceiling)
        if fallen {
            run.over = true
            for i in run.stack.indices {
                var s = run.stack[i]
                s.p = V([-16,3,20,-6][i],0)
                s.angle = [0.02,0.1,-0.4,-0.25][i]
                s.p.y = -s.bottom + (i == 3 ? 6.7 : 0)
                run.stack[i] = s
            }
        }
        return run
    }
}

enum LoadState { case loading, ready, failed }

@MainActor final class CairnGame: ObservableObject {
    static let shared = CairnGame()
    @Published var run = Run()
    @Published var status = LoadState.loading
    @Published var writeError = false
    @Published var sim: Balance?
    private var lastFrame: Double?
    private var fraction = 0.0
    private var writer: Task<Void,Never>?
    private let key = "cairn-v1"

    init() { load() }
    func load() {
        status = .loading
        Task {
            do {
                if let data = try await DM.storageGet(key) { run = try Run.decode(data) }
                else { run.prepare(); save() }
                status = .ready
                if run.pending { start() }
            } catch { status = .failed }
        }
    }
    func save() {
        let snapshot = run
        let prior = writer
        writer = Task {
            await prior?.value
            do {
                try await DM.storageSet(key, snapshot.encoded())
                writeError = false
            } catch { writeError = true }
        }
    }
    func newRun() {
        guard run.over else { return }
        run = Run(portrait:run.portrait)
        run.prepare()
        save()
    }
    func release() {
        guard status == .ready, !run.over, !run.pending else { return }
        run.pending = true
        save()
        start()
    }
    private func start() {
        lastFrame = nil
        fraction = 0
        sim = Balance(stones:run.stack+[run.held],previous:run.height)
    }
    func frame(_ seconds: Double, instant: Bool = false) {
        guard var active = sim else { return }
        fraction += min(0.08,max(0,seconds-(lastFrame ?? seconds-1/30)))
        lastFrame = seconds
        while !active.done && (instant || fraction >= Balance.dt) {
            active.step()
            fraction -= Balance.dt
        }
        if active.done {
            run.finish(active)
            sim = nil
            save()
        } else { sim = active }
    }
}
