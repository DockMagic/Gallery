import SwiftUI
import DockMagicKit
import AVFoundation
import Combine

struct Exchange {
    enum Phase { case ready, live, paused, finished }
    struct Call {
        let line: Int
        let end: Double
        let duration: Double
    }
    var phase = Phase.ready
    var order = [2,4,1,0,3]
    var calls = [Call]()
    var score = 0
    var lives = 3
    var time = 0.0
    var next = 0.0
    var effects = [Int:Double]()
    var missed = [Int:Double]()
    var held: Int?
    var interval: Double { max(0.68, 2.65 * exp(-time/54)) }
    var duration: Double { max(2.1, 5.8 - time * 0.044) }

    mutating func start() {
        self = Exchange()
        order.shuffle()
        phase = .live
        advance(0)
    }
    var fizzling: Bool { phase == .finished && (!effects.isEmpty || !missed.isEmpty) }
    mutating func advance(_ dt: Double) {
        guard phase == .live || fizzling, (0...1.5).contains(dt) else { return }
        time += dt
        effects = effects.filter { time - $0.value < 0.54 }
        missed = missed.filter { time - $0.value < 0.5 }
        guard phase == .live else { return }
        for call in calls where call.end <= time && lives > 0 {
            lives -= 1
            missed[call.line] = time
            if held == call.line { held = nil }
        }
        calls.removeAll { $0.end <= time }
        if lives == 0 {
            phase = .finished
            held = nil
            calls = []
            return
        }
        if time >= next, let line = (0..<5).filter({ i in
            effects[i] == nil && missed[i] == nil && !calls.contains { $0.line == i }
        }).randomElement() {
            calls.append(Call(line: line,end: time+duration,duration: duration))
            next = time + interval
        }
    }
    mutating func connect(_ target: Int?) -> Bool {
        defer { held = nil }
        guard phase == .live, let i = held, let target, order.indices.contains(target),
              order[target] == i, let pos = calls.firstIndex(where: { $0.line == i && $0.end > time }) else { return false }
        calls.remove(at: pos)
        score += 1
        effects[i] = time
        return true
    }
}

final class RecordBook: ObservableObject {
    static let shared = RecordBook()
    @Published var best = 0
    @Published var ready = false
    @Published var failed = false
    var round = Exchange()
    private let key = "switchboard.best"
    private var writing = false
    private var player: AVAudioPlayer?
    init() { Task { await load() } }
    static func decode(_ raw: String?) -> Int { max(0,Int(raw ?? "0") ?? 0) }
    @MainActor func load() async {
        failed = false
        do {
            best = max(best,Self.decode(try await DM.storageGet(key)))
            ready = true
            if best > 0 { save() }
        } catch { failed = true }
    }
    @MainActor func hit(_ value: Int) {
        if player == nil, let url = DMResources.url("jack.wav") {
            player = try? AVAudioPlayer(contentsOf:url)
        }
        player?.currentTime = 0
        player?.play()
        if value > best { best = value; save() }
    }
    @MainActor func save() {
        guard ready, !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            do {
                var saved = -1
                while saved != best {
                    saved = best
                    try await DM.storageSet(key,String(saved))
                }
                failed = false
            } catch { failed = true }
        }
    }
}
