import AVFoundation
import SwiftUI
import Combine
import DockMagicKit

enum Sound {
    static func wave(_ notes: [Int]) -> Data {
        let rate = 24000
        let tick = notes.isEmpty
        let length = tick ? 950 : 19200
        var data = Data()
        func tag(_ s: String) { data.append(contentsOf: s.utf8) }
        func word(_ n: Int) {
            data.append(UInt8(truncatingIfNeeded: n))
            data.append(UInt8(truncatingIfNeeded: n >> 8))
        }
        func long(_ n: Int) { word(n); word(n >> 16) }
        tag("RIFF"); long(36 + 2 * length); tag("WAVEfmt "); long(16)
        word(1); word(1); long(rate); long(2 * rate); word(2); word(16)
        tag("data"); long(length * 2)
        let pitches = notes.filter { (0...127).contains($0) }.prefix(3).map {
            2 * Double.pi * 440 * pow(2.0, Double($0 - 69) / 12)
        }
        for i in 0..<length {
            let t = Double(i) / Double(rate)
            var value = 0.0
            if tick {
                value = 2900 * exp(-158*t) * (sin(7400*t) + 0.4*sin(15000*t))
            } else {
                let envelope = 3700 * min(1,t*52) * exp(-2.8*t) * min(1,(0.8-t)*5)
                for pitch in pitches {
                    let phase = pitch*t
                    value += envelope * (sin(phase) + 0.16*sin(2*phase) + 0.06*sin(3*phase))
                }
            }
            word(Int(value))
        }
        return data
    }
}

@MainActor
final class CompassModel: ObservableObject {
    enum Phase { case waiting, loading, failed, ready }
    static let shared = CompassModel()
    @Published private(set) var phase: Phase = .waiting
    @Published private(set) var book = Book()
    @Published private(set) var angle = 0.0
    private var snapID: UUID?
    @Published var tracking = false
    @Published var unsaved = false
    @Published var playing: Int?
    @Published var audioFailed = false
    private var writing = false
    private var pending = false
    private let storeKey = "fifths-compass.book"
    private var sounds: [[Int]:AVAudioPlayer] = [:]
    private var voice: AVAudioPlayer?
    private var playback: Task<Void, Never>?
    private var removal: AnyCancellable?
    private let preview: Bool
    var key: Key? {
        if tracking { return Key.at(Wheel.nearest(angle), prefer: book.tune.fifths ?? 0) }
        return book.tune.key
    }

    init(preview: Bool = false, state: PreviewState? = nil, example: String? = nil) {
        self.preview = preview
        if preview {
            phase = .ready
            if state == .failed { phase = .failed }
            else if state == .loading { phase = .loading }
            else if state != .empty {
                book.draft = Tune(title: "Lantern Bay", fifths: example == "Seven flats" ? -7 : example == "Playing" ? 7 : -6,
                    steps: example == "Seven flats" ? [0,4,5,3,1,6,4,0] : [0,4,5,3])
                if example == "Songbook" {
                    book.save()
                    book.active = nil
                    book.draft = Tune(title:"Lantern Bay (early morning, second verse with a longer ending)",fifths:1,steps:[0,1,4,0])
                    book.save()
                    book.tune.put(5)
                }
                if example == "Playing" { playing = 2 }
                align()
            }
        } else {
            removal = DM.removals.filter { $0 == "fifths-compass" }.receive(on: RunLoop.main)
                .sink { [weak self] _ in Task { @MainActor in self?.stop(); self?.sounds[[]]?.stop() } }
            Task { await load() }
        }
    }
    func load() async {
        guard !preview, phase == .waiting || phase == .failed else { return }
        phase = .loading
        do {
            let raw = try await DM.storageGet(storeKey)
            book = try Book.read(raw)
            align()
            phase = .ready
        } catch { phase = .failed }
    }
    func update(_ perform: (inout Book) -> Void) {
        guard phase == .ready && !preview else { return }
        var copy = book
        perform(&copy)
        guard copy != book else { return }
        if copy.active != book.active || copy.tune.steps != book.tune.steps || copy.tune.key != book.tune.key { stop() }
        book = copy
        persist()
    }
    func persist() {
        guard phase == .ready && !preview else { return }
        pending = true
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while pending {
                pending = false
                do {
                    let raw = try book.encoded()
                    try await DM.storageSet(storeKey, raw)
                    unsaved = false
                } catch {
                    unsaved = true
                    if !pending { return }
                }
            }
        }
    }
    func drag(by delta: Double) {
        snapID = nil
        tracking = true
        angle += delta
    }
    func align(reduceMotion: Bool = true) {
        snapID = nil
        let snap = Wheel.Snap(from: angle, key: book.tune.key ?? Key(0))
        guard !reduceMotion, book.tune.key != nil else {
            angle = snap.target
            return
        }
        // The fixed overshoot keeps a half-turn from passing a second notch.
        // A fresh drag or choice invalidates the previous return stroke.
        let id = UUID()
        snapID = id
        withAnimation(.easeInOut(duration: snap.travelTime)) {
            angle = snap.peak
        } completion: { [weak self] in
            guard let self, self.snapID == id else { return }
            self.snapID = nil
            withAnimation(.spring(response: 0.24, dampingFraction: 0.62)) {
                self.angle = snap.target
            }
        }
    }
    func choose(_ key: Key, reduceMotion: Bool) {
        tracking = false
        update { $0.tune.fifths = key.fifths }
        align(reduceMotion: reduceMotion)
        sound([])
    }
    func sound(_ pitches: [Int]) {
        guard !preview else { return }
        do {
            if sounds[pitches] == nil {
                let player = try AVAudioPlayer(data: Sound.wave(pitches))
                player.prepareToPlay()
                sounds[pitches] = player
            }
            guard let player = sounds[pitches] else { return }
            if !pitches.isEmpty {
                voice?.stop()
                voice = player
            }
            player.currentTime = 0
            audioFailed = !player.play()
        } catch { audioFailed = true }
    }
    func stop() {
        playback?.cancel()
        playback = nil
        playing = nil
        voice?.stop()
    }
    func play() {
        stop()
        let tune = book.tune
        guard let key = tune.key, !tune.steps.isEmpty else { return }
        playback = Task {
            for (i, step) in tune.steps.enumerated() {
                guard !Task.isCancelled else { return }
                playing = i
                sound(key.triad(step))
                if audioFailed { break }
                do { try await Task.sleep(for: .milliseconds(820)) } catch { return }
            }
            playing = nil
        }
    }
}
