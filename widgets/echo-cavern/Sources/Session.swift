import DockMagicKit
import SwiftUI
import AVFoundation
import Combine

enum Readiness { case loading, ready, failed, damaged, unsaved }

@MainActor
final class Session: ObservableObject {
    static let shared = Session()
    @Published private(set) var journal = Journal()
    @Published private(set) var state = Readiness.loading
    @Published private(set) var feedback = ""
    private var sound: AVAudioPlayer?
    private var removal: AnyCancellable?
    private var messageTask: Task<Void, Never>?
    private var lossTask: Task<Void, Never>?
    private let key = "cavern"
    private var damaged: String?
    private var writing = false
    private var dirty = false

    private init() {
        removal = DM.removals.filter { $0 == "echo-cavern" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in Task { @MainActor in self?.sound?.stop() } }
        Task { await load() }
    }

    func load(recover: Bool = false) async {
        if state == .unsaved {
            state = .ready
            save()
            return
        }
        state = .loading
        do {
            if recover, let damaged {
                try await DM.storageSet("unreadable", damaged)
                self.damaged = nil
                journal = Journal()
                state = .ready
                save()
                return
            }
            if let value = try await DM.storageGet(key) {
                do { journal = try Journal.read(value) }
                catch {
                    damaged = value
                    state = .damaged
                    return
                }
            }
            state = .ready
            resume()
        } catch { state = .failed }
    }

    // One writer. New moves made during a write are folded into the next snapshot.
    private func save() {
        dirty = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            do {
                while dirty {
                    dirty = false
                    let value = try journal.stored()
                    try await DM.storageSet(key, value)
                }
            } catch { state = .unsaved }
        }
    }

    private func click() {
        guard !journal.muted else { return }
        if sound == nil, let url = DMResources.url("click.wav") {
            sound = try? AVAudioPlayer(contentsOf:url)
            sound?.volume = 0.45
            sound?.prepareToPlay()
        }
        sound?.currentTime = 0
        if sound?.play() != true { hint("Sound unavailable") }
    }

    func toggle() {
        guard state == .ready else { return }
        journal.muted.toggle()
        if journal.muted { sound?.stop() } else { click() }
        save()
    }

    private func hint(_ text: String) {
        messageTask?.cancel()
        feedback = text
        guard !text.isEmpty else { return }
        messageTask = Task {
            try? await Task.sleep(for: .seconds(0.8))
            if !Task.isCancelled { feedback = "" }
        }
    }

    func enter() {
        guard state == .ready else { return }
        journal.enter()
        hint("")
        click()
        save()
    }

    func play(_ direction: Flight?, reduced: Bool) {
        guard state == .ready, var run = journal.run, run.outcome == .flying else { return }
        let old = run
        let event = run.act(direction, at: Date.timeIntervalSinceReferenceDate, instant: reduced)
        guard old != run else { return }
        journal.run = run
        switch event {
        case .bump: hint(old.chirps > 0 ? "Wall  −1" : "Wall")
        case .moth: hint("Moth  +2")
        case .finish: hint("")
        default: break
        }
        click()
        scheduleLoss()
        save()
    }

    func resume() {
        guard state == .ready, var run = journal.run else { return }
        run.settle(Date.timeIntervalSinceReferenceDate)
        if journal.run != run {
            journal.run = run
            save()
        }
        scheduleLoss()
    }

    private func scheduleLoss() {
        lossTask?.cancel()
        guard let deadline = journal.run?.deadline else { return }
        lossTask = Task {
            let delay = min(3, max(0, deadline - Date.timeIntervalSinceReferenceDate))
            try? await Task.sleep(for:.seconds(delay))
            if !Task.isCancelled { resume() }
        }
    }
}

struct PreviewRandom: RandomNumberGenerator {
    var x: UInt64 = 44
    mutating func next() -> UInt64 {
        x = x &* 6364136223846793005 &+ 1442695040888963407
        return x
    }
}

struct Example {
    static let journal: Journal = {
        var rng = PreviewRandom()
        let cave = Cave.generate(level:3,using:&rng)
        var result = Journal()
        result.deepest = 8
        result.run = Run(level:3, cave:cave, bat:40, chirps:9, echoes:[Echo(origin:40,start:0,instant:false)])
        return result
    }()
    static let deep: Journal = {
        var rng = PreviewRandom()
        let cave = Cave.generate(level:12,using:&rng)
        var result = Journal()
        result.deepest = 12
        let center = cave.passages.count/2
        let bat = cave.moths.contains(center) || center == cave.exit ? center+1 : center
        result.run = Run(level:12,cave:cave,bat:bat,chirps:7,echoes:[Echo(origin:bat,start:0,instant:false)])
        return result
    }()

    static func show(_ state: PreviewState?, _ name: String?) -> Journal {
        guard state != .empty, state != .failed, state != .loading else { return Journal() }
        if name == "Deep cave" { return deep }
        var j = journal
        if name == "Escaped" { j.run?.outcome = .escaped }
        if name == "Lost" { j.run?.outcome = .lost; j.run?.chirps = 0 }
        if name == "Dark" { j.run?.echoes = [] }
        return j
    }
    static func readiness(_ state: PreviewState?) -> Readiness {
        state == .loading ? .loading : state == .failed ? .failed : .ready
    }
}
