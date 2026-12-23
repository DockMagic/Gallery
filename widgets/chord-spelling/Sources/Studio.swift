import DockMagicKit
import SwiftUI
import AVFoundation
import Combine

struct Strike: Equatable {
    var id = UUID()
    var started = Date()
    var notes: [Int] = []
    static let spacing = 0.15
    func delay(_ midi: Int, miniature: Bool) -> Double? {
        guard let index = notes.firstIndex(where: { miniature ? $0 % 12 == midi % 12 : $0 == midi }) else { return nil }
        return Double(index) * Self.spacing
    }
}

final class PianoSound {
    private var players = [Int:AVAudioPlayer]()
    // A decaying struck string with a quieter, slightly detuned second string.
    static func wave(_ midi: Int) -> Data {
        let rate = 22050
        let count = rate * 2
        var bytes = Data()
        func word(_ n: Int, _ length: Int = 4) {
            for i in 0..<length { bytes.append(UInt8(truncatingIfNeeded: n >> (8 * i))) }
        }
        bytes.append(contentsOf: "RIFF".utf8)
        word(36 + 2 * count)
        bytes.append(contentsOf: "WAVEfmt ".utf8)
        word(16); word(1,2); word(1,2); word(rate); word(rate * 2); word(2,2); word(16,2)
        bytes.append(contentsOf: "data".utf8)
        word(count * 2)
        let omega = 2 * Double.pi * 440 * pow(2, (Double(min(84,max(59,midi))) - 69) / 12)
        for i in 0..<count {
            let t = Double(i) / Double(rate)
            let p = omega * t
            let body = 0.8 * sin(p) + 0.2 * sin(1.002 * p)
            let partials = 0.44 * sin(2.001 * p) + 0.21 * sin(3.004 * p) + 0.1 * sin(4.009 * p)
            let attack = 0.14 * sin(6.03 * p) * exp(-30 * t)
            let sample = (body * exp(-2.2*t) + partials * exp(-5*t) + attack) * min(1,t*180,(2-t)*8)
            word(Int(6100 * sample),2)
        }
        return bytes
    }
    func stop() {
        for sound in players.values { sound.stop(); sound.currentTime = 0 }
    }
    func play(_ notes: [Int]) throws {
        stop()
        for midi in notes where players[midi] == nil {
            let player = try AVAudioPlayer(data: Self.wave(midi))
            players[midi] = player
        }
        for midi in notes { _ = players[midi]?.prepareToPlay() }
        guard let first = notes.first, let clock = players[first]?.deviceCurrentTime else { return }
        for (i, midi) in notes.enumerated() {
            guard players[midi]?.play(atTime: clock + 0.025 + Double(i) * Strike.spacing) == true else {
                stop()
                throw PracticeStore.Problem.incompatible
            }
        }
    }
}

@MainActor final class Studio: ObservableObject {
    static let shared = Studio()
    enum Phase { case initial, loading, ready, failed, unsaved }
    @Published private(set) var phase = Phase.initial
    @Published private(set) var state = Practice()
    @Published private(set) var strike = Strike()
    @Published private(set) var soundFailed = false
    @Published var day = Date()
    private var bag = Set<AnyCancellable>()
    private var store = PracticeStore()
    private var pending = false
    private var saving = false
    private let sound = PianoSound()
    private let key = "chord-builder.practice"
    private init() {
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.day = Date() }.store(in: &bag)
        }
        DM.removals.filter { $0 == "chord-builder" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.sound.stop() }.store(in: &bag)
    }
    func load() async {
        day = Date()
        guard phase == .initial || phase == .failed else { return }
        phase = .loading
        do {
            let value = try await DM.storageGet(key)
            state = try store.read(value)
            phase = .ready
        } catch { phase = .failed }
    }
    func play(_ notes: [Int]) {
        do {
            try sound.play(notes)
            soundFailed = false
        } catch { soundFailed = true }
        strike = Strike(notes: notes)
    }
    func change(_ edit: (inout Practice) -> Void) {
        guard phase == .ready, store.ready else { return }
        var draft = state
        edit(&draft)
        guard draft != state else { return }
        state = draft
        persist()
    }
    func persist() {
        guard store.ready else { return }
        pending = true
        guard !saving else { return }
        saving = true
        Task {
            defer { saving = false }
            do {
                while pending {
                    pending = false
                    let text = try store.save(state)
                    try await DM.storageSet(key,text)
                }
                phase = .ready
            } catch { phase = .unsaved }
        }
    }
}
