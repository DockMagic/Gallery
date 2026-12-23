import SwiftUI
import AVFoundation
import DockMagicKit
import Combine

func unit(_ x: Double) -> Double { x.isFinite ? min(1,max(0,x)) : 0 }

enum Scale: String, CaseIterable {
    case free = "Free", major = "Major", pent = "Pentatonic"
    var steps: [Int] {
        let notes = self == .pent ? [0,2,4,7,9] : [0,2,4,5,7,9,11]
        return (0...36).filter { notes.contains($0 % 12) }
    }
    func pitch(_ x: Double) -> Double {
        let n = unit(x)*36
        if self == .free { return n }
        return Double(steps.min { abs(Double($0)-n) < abs(Double($1)-n) } ?? 0)
    }
    func readout(_ x: Double) -> String {
        let frequency = "\(Int(hz(x).rounded())) Hz"
        guard self != .free else { return frequency }
        let n = Int(pitch(x))
        let notes = ["C","C♯","D","D♯","E","F","F♯","G","G♯","A","A♯","B"]
        return "\(notes[n % 12])\(3+n/12) · \(frequency)"
    }
    func hz(_ x: Double) -> Double { 440 * exp2((pitch(x)-21)/12) }
}

struct Move: Codable {
    var t: Double
    var x: Double
    var v: Double
    var down: Bool
    init(_ t: Double, _ x: Double, _ v: Double, _ down: Bool = true) {
        self.t = unit(t/30)*30
        self.x = unit(x)
        self.v = down ? unit(v) : 0
        self.down = down
    }
}

struct Tape: Codable {
    var moves: [Move] = []
    var length = 0.0
    var vibrato = 0.0
    var buzz = false
    var mode = "Free"
    var scale: Scale { Scale(rawValue: mode) ?? .free }
    mutating func append(_ m: Move) {
        if let last = moves.last {
            if m.t < last.t { return }
            if m.down == last.down && m.t-last.t < 0.016 { return }
        }
        if moves.count < 3800 { moves.append(m) }
    }
    mutating func trim(_ seconds: Double) {
        length = min(length,unit(seconds/30)*30)
        moves.removeAll { $0.t >= length }
        if moves.isEmpty { length = 0 }
    }
    func encode() throws -> String {
        String(decoding: try JSONEncoder().encode(self),as: UTF8.self)
    }
    static func read(_ s: String) throws -> Tape {
        let data = Data(s.utf8)
        var result = Tape()
        if let full = try? JSONDecoder().decode(Tape.self,from:data) {
            result = full
        } else {
            result.moves = try JSONDecoder().decode([Move].self,from:data)
            result.length = result.moves.last?.t ?? 0
        }
        result.vibrato = unit(result.vibrato)
        result.length = unit(result.length/30)*30
        result.mode = result.scale.rawValue
        result.moves = result.moves.filter { $0.t >= 0 && $0.t <= result.length }
            .sorted { $0.t < $1.t }.map { Move($0.t,$0.x,$0.v,$0.down) }
        if result.moves.isEmpty || result.length == 0 { result.moves = []; result.length = 0 }
        return result
    }
}

struct Oscillator {
    var phase = 0.0, lfo = 0.0, gain = 0.0, frequency = 0.0
    mutating func releaseSample(hz: Double, depth: Double, buzz: Bool, remaining: Int) -> Float {
        gain *= 1 - 1 / Double(max(1,remaining))
        return sample(hz:hz,volume:gain,depth:depth,buzz:buzz)
    }
    mutating func sample(hz: Double, volume: Double, depth: Double, buzz: Bool) -> Float {
        if frequency == 0 { frequency = hz }
        frequency += (hz-frequency)*0.008
        gain += (volume-gain)*0.01
        let tau = 2*Double.pi
        phase += tau/48000 * frequency * (1 + 0.029*depth*sin(lfo))
        lfo += tau/48000 * 5.5
        if phase >= tau { phase -= tau }
        if lfo >= tau { lfo -= tau }
        let tone = sin(phase)
        let rich = tone + 0.38*sin(2*phase) + 0.23*sin(3*phase) + 0.12*sin(5*phase)
        return Float(0.22*gain*(buzz ? rich : tone))
    }
}

// Only the audio queue owns the oscillator, player and engine transport.
// Six 6 ms buffers give 36 ms of lead independent of the drawing thread.
final class ToneOutput: @unchecked Sendable {
    private let queue = DispatchQueue(label:"air-theremin.audio",qos:.userInteractive)
    let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate:48000,channels:1)
    private var osc = Oscillator()
    private var hz = 440.0, volume = 0.0, depth = 0.0
    private var buzz = false
    private var generation = 0
    private var active = false
    @MainActor var failure: (@MainActor () -> Void)?

    init() {
        if let format {
            engine.attach(player)
            engine.connect(player,to:engine.mainMixerNode,format:format)
        }
    }

    func play(hz: Double, volume: Double, depth: Double, buzz: Bool) {
        queue.async { [self] in
            self.hz = hz
            self.volume = volume
            self.depth = depth
            self.buzz = buzz
            guard !active || !engine.isRunning else { return }
            if !engine.isRunning {
                player.stop()
                osc = Oscillator()
                do {
                    guard format != nil else { throw CocoaError(.coderInvalidValue) }
                    try engine.start()
                } catch { fail(); return }
            }
            generation &+= 1
            active = true
            for _ in 0..<6 where active { enqueue(generation) }
            if active && !player.isPlaying { player.play() }
        }
    }

    private func enqueue(_ id: Int) {
        guard active && id == generation else { return }
        guard let format, let buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:288),
              let samples = buffer.floatChannelData?[0] else { fail(); return }
        buffer.frameLength = 288
        for i in 0..<288 {
            samples[i] = osc.sample(hz:hz,volume:volume,depth:depth,buzz:buzz)
        }
        player.scheduleBuffer(buffer,completionCallbackType:.dataConsumed) { [weak self] _ in
            self?.queue.async { [weak self] in self?.enqueue(id) }
        }
    }

    func release() {
        queue.async { [self] in
            guard active else { return }
            active = false
            generation &+= 1
            let id = generation
            guard engine.isRunning else { pause(); return }
            guard let format, let buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:576),
                  let samples = buffer.floatChannelData?[0] else { fail(); return }
            buffer.frameLength = 576
            for i in 0..<576 {
                samples[i] = osc.releaseSample(hz:hz,depth:depth,buzz:buzz,remaining:576-i)
            }
            player.scheduleBuffer(buffer,completionCallbackType:.dataPlayedBack) { [weak self] _ in
                self?.queue.async { [weak self] in
                    guard let self, self.generation == id else { return }
                    self.pause()
                }
            }
        }
    }

    private func pause() {
        active = false
        generation &+= 1
        player.stop()
        engine.pause()
    }
    private func fail() {
        pause()
        Task { @MainActor [weak self] in self?.failure?() }
    }
}

@MainActor final class Instrument: ObservableObject {
    static let shared = Instrument()
    let key = "air.take"
    @Published var tape = Tape()
    @Published var point: Move?
    @Published var trace: [Move] = []
    @Published var recording = false
    @Published var playing = false
    @Published var elapsed = 0.0
    @Published var error = ""
    @Published var loading = false
    var write: Task<Void,Never>?
    var locked = false
    var draft = Tape()
    var start: TimeInterval?
    var task: Task<Void,Never>?
    var debounce: Task<Void,Never>?
    func saveSoon() {
        debounce?.cancel()
        debounce = Task {
            try? await Task.sleep(for:.milliseconds(220))
            if !Task.isCancelled { save() }
        }
    }
    var subscriptions = Set<AnyCancellable>()
    private let audio = ToneOutput()
    var now: Double { ProcessInfo.processInfo.systemUptime }
    init(preview: Bool = false, state: PreviewState? = nil, example: String? = nil) {
        if preview {
            if state == .failed { error = "Audio stopped" }
            if state == .loading { loading = true }
            if state != .loading && state != .empty && state != .failed {
                tape.length = 8
                tape.mode = example ?? "Major"
                tape.buzz = example != nil
                tape.vibrato = 0.35
                for i in 0..<100 {
                    let t = Double(i)/100
                    tape.moves.append(Move(t*8,0.5+0.3*sin(t*12),0.57+0.32*sin(t*16)))
                }
                point = Move(0,0.58,0.76)
            }
            return
        }
        loading = true
        Task {
            defer { loading = false }
            do {
                if let s = try await DM.storageGet(key), !s.isEmpty {
                    tape = try Tape.read(s)
                }
            } catch { locked = true; self.error = "Unreadable take" }
        }
        audio.failure = { [weak self] in
            self?.stop()
            self?.error = "Audio stopped"
        }
        DM.removals.receive(on: DispatchQueue.main).sink { [weak self] id in
            if id == "air-theremin" { self?.stop() }
        }.store(in:&subscriptions)
        NotificationCenter.default.publisher(for:.AVAudioEngineConfigurationChange,object:audio.engine)
            .receive(on:DispatchQueue.main).sink { [weak self] _ in
                if let self, self.playing || self.point != nil {
                    self.stop()
                    self.error = "Audio stopped"
                }
            }.store(in:&subscriptions)
    }
    func save() {
        updateTone()
        debounce?.cancel()
        guard !locked else { return }
        do {
            let data = try tape.encode()
            let previous = write
            write = Task {
                await previous?.value
                do { try await DM.storageSet(key,data) }
                catch { self.error = "Save failed" }
            }
        } catch { self.error = "Save failed" }
    }
    func silence() {
        audio.release()
        point = nil
    }
    func voice(_ m: Move) {
        if !m.down { silence(); return }
        let fresh = point == nil
        point = m
        if fresh && !playing && (!recording || draft.moves.count <= 1) { trace = [] }
        trace.append(m)
        if trace.count > 120 { trace.removeFirst() }
        updateTone()
        if fresh && !locked && error == "Audio stopped" { error = "" }
    }
    func updateTone() {
        guard let point else { return }
        audio.play(hz:tape.scale.hz(point.x),volume:point.v,depth:tape.vibrato,buzz:tape.buzz)
    }
    func touch(_ x: Double, _ v: Double, _ down: Bool) {
        guard !playing else { return }
        if recording && start == nil && down { start = now; run() }
        let m = Move(start.map { now-$0 } ?? 0,x,v,down)
        if recording && start != nil { draft.append(m) }
        voice(m)
    }
    func record() {
        draft = Tape()
        recording = true
        elapsed = 0
    }
    func replay() {
        guard tape.length > 0 else { return }
        trace = []
        playing = true
        start = now
        run()
    }
    func run() {
        task = Task { [weak self] in
            var i = 0
            while !Task.isCancelled, let self, let start = self.start {
                let t = self.now-start
                if t >= (self.playing ? self.tape.length : 30) { self.stop(); return }
                if Int(t*10) != Int(self.elapsed*10) { self.elapsed = t }
                if self.playing {
                    while i < self.tape.moves.count && self.tape.moves[i].t <= t {
                        self.voice(self.tape.moves[i])
                        i += 1
                    }
                }
                try? await Task.sleep(for:.milliseconds(self.playing ? 10 : 50))
            }
        }
    }
    func stop() {
        task?.cancel()
        silence()
        if recording, let start, !draft.moves.isEmpty {
            tape.moves = draft.moves
            tape.length = min(30,max(0.05,now-start))
            locked = false
            save()
        }
        if playing || recording { trace = [] }
        playing = false
        recording = false
        start = nil
        elapsed = 0
    }
    func delete() {
        locked = false
        error = ""
        tape.trim(0)
        trace = []
        save()
    }
}
