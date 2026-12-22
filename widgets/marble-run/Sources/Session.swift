import SwiftUI
import AVFoundation
import DockMagicKit
import Combine

@MainActor final class Workshop: ObservableObject {
    static let shared = Workshop()
    @Published var plans = Plans()
    @Published var ready = false
    @Published var error = ""
    @Published var session: Run?
    @Published var playing = false
    @Published var returns = 0
    @Published var history: [[Piece]] = []
    private var saving = false
    private var pending: String?
    private var removed: AnyCancellable?
    private let key = "works.plans.v1"
    init(preview: String? = nil) {
        if let preview {
            if preview == "Empty" { plans.index = 1 }
            if preview == "Challenge" { plans.index = 6 }
            if preview == "Solved" {
                plans.index = 6
                plans.parts.append(Piece(.ramp,11,8))
                plans.solved.insert(6)
                session = Run(plans.parts)
                session?.machine.advance(6)
            }
            if preview == "Paused" {
                session = Run(plans.parts)
                session?.machine.advance(12)
                returns = session?.machine.deliveries ?? 0
            }
            if preview == "Running" {
                session = Run(plans.parts)
                session?.machine.advance(1.8)
                playing = true
            }
            ready = preview != "Loading"
        } else {
            removed = DM.removals.filter { $0 == "marble-works" }.receive(on:RunLoop.main)
                .sink { [weak self] _ in self?.pause() }
            load()
        }
    }
    func load() {
        error = ""
        Task {
            do {
                if let text = try await DM.storageGet(key) { plans = try Plans.decode(text) }
                ready = true
            } catch { self.error = "Couldn’t open saved boards." }
        }
    }
    func save() {
        guard ready else { return }
        pending = try? plans.encode()
        guard !saving else { return }
        saving = true
        Task {
            while let latest = pending {
                pending = nil
                do { try await DM.storageSet(key,latest); error = "" }
                catch { self.error = "Changes aren’t saved." }
            }
            saving = false
        }
    }
    func edit(_ parts: [Piece]) {
        guard parts != plans.parts, parts.count <= 64 else { return }
        history = Array(history.suffix(39)) + [plans.parts]
        plans.parts = parts
        save()
    }
    func pause() {
        playing = false
        session?.last = nil
        session?.stop()
    }
    func editMode() { pause(); session = nil; returns = 0 }
    func go() {
        if session == nil || session?.machine.won == true || session?.machine.settled == true { session = Run(plans.parts); returns = 0 }
        playing = true
    }
    func finish() {
        guard session?.machine.won == true else { return }
        pause()
        if plans.challenge { plans.solved.insert(plans.index); save() }
    }
}

@MainActor final class Run {
    var machine: Machine
    var last: Double?
    private var players = [AVAudioPlayer]()
    private var strike = -1.0
    init(_ parts: [Piece]) { machine = Machine(parts) }

    func stop() { players.forEach { $0.stop() } }
    func frame(_ t: Double, sound: Bool) -> Machine {
        defer { last = t }
        if let last, t > last, t-last < 0.3, !machine.won {
            machine.advance(t-last)
            if sound && machine.impact > 2.5 && machine.elapsed-strike > 0.09 {
                clack()
                strike = machine.elapsed
            }
        }
        return machine
    }
    private func clack() {
        if players.isEmpty {
            for hz in [710.0,1120.0] {
                if let player = try? AVAudioPlayer(data:Self.note(hz)) {
                    player.prepareToPlay()
                    players.append(player)
                }
            }
        }
        guard !players.isEmpty else { return }
        let player = players[machine.impact > 7 ? players.count-1 : 0]
        player.volume = min(0.36, Float(machine.impact)*0.026)
        player.currentTime = 0
        player.play()
    }
    // A short wooden knock with a bright steel overtone, as mono PCM.
    static func note(_ hz: Double) -> Data {
        var data = Data()
        func word(_ n: Int, _ count: Int = 2) {
            for i in 0..<count { data.append(UInt8(truncatingIfNeeded:n >> (8*i))) }
        }
        let samples = 2205
        data.append(contentsOf:"RIFF".utf8); word(36+2*samples,4)
        data.append(contentsOf:"WAVEfmt ".utf8); word(16,4); word(1); word(1)
        word(44100,4); word(88200,4); word(2); word(16)
        data.append(contentsOf:"data".utf8); word(samples*2,4)
        for i in 0..<samples {
            let t = Double(i)/44100, a = t*2*Double.pi*hz
            let level = sin(a)*exp(-115*t) + sin(2.68*a)*exp(-220*t)*0.7 + sin(4.13*a)*exp(-460*t)*0.41
            word(Int(level*14500))
        }
        return data
    }
}
