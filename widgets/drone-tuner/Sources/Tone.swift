import Foundation
import AVFoundation
import Combine
import DockMagicKit

struct Pitch: Codable, Equatable {
    static let names = ["C","C♯","D","E♭","E","F","F♯","G","A♭","A","B♭","B"]
    var note = 9
    var octave = 3
    var a = 440.0
    var fifth = false
    var valid: Bool { Self.names.indices.contains(note) && (0...8).contains(octave) && (415...446).contains(a) }
    var label: String { valid ? Self.names[note] + String(octave) : "—" }
    var hz: Double { valid ? a * pow(2,Double((octave-4)*12 + note-9)/12) : 0 }
    var upper: Double { hz * 1.5 }
    func drag(_ distance: Double) -> Double {
        guard distance.isFinite else { return a }
        return min(446,max(415,(a + distance/4).rounded()))
    }
    static func read(_ raw: String) throws -> Pitch {
        let data = Data(raw.utf8)
        var value: Pitch
        if let current = try? JSONDecoder().decode(Pitch.self, from:data) {
            value = current
        } else {
            struct Legacy: Decodable { let note:Int; let octave:Int; let a:Double }
            let old = try JSONDecoder().decode(Legacy.self,from:data)
            guard let fields = try JSONSerialization.jsonObject(with:data) as? [String:Any], fields["fifth"] == nil else { throw CocoaError(.fileReadCorruptFile) }
            value = Pitch(note:old.note,octave:old.octave,a:old.a)
        }
        guard value.valid else { throw CocoaError(.fileReadCorruptFile) }
        return value
    }
    func saved() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    func sample(_ phase: Double) -> Double {
        func voice(_ x: Double, _ high: Bool = false) -> Double { sin(x) + 0.24*sin(2*x) + (high ? 0 : 0.09*sin(3*x)) }
        return (voice(phase) + (fifth ? 0.61*voice(1.5*phase,upper > 7600) : 0))*0.34
    }
    // Even root cycles close both waves. Choose an integer PCM rate with negligible pitch error.
    var loop: (cycles:Int, frames:Int, rate:Int) {
        guard valid else { return (0,0,48000) }
        let f = hz
        let cycles = 2 * max(1,Int(f/10))
        var best = (cycles,0,48000)
        var error = Double.infinity
        for cycles in stride(from:cycles,through:cycles+32,by:2) {
            for frames in Int(47000*Double(cycles)/f)...Int(49000*Double(cycles)/f) {
            let rate = (Double(frames)*f/Double(cycles)).rounded()
            let delta = abs(rate*Double(cycles)/Double(frames)-f)
            if delta < error { best = (cycles,frames,Int(rate)); error = delta }
            if delta < f * 1e-9 { return best }
            }
        }
        return best
    }
    func wave() -> Data {
        let l = loop
        var data = Data("RIFF".utf8)
        func number(_ n:Int,_ bytes:Int = 4) {
            for i in 0..<bytes { data.append(UInt8(truncatingIfNeeded:n >> (8*i))) }
        }
        number(36+l.frames*2)
        data.append(contentsOf:"WAVEfmt ".utf8)
        number(16); number(1,2); number(1,2); number(l.rate); number(l.rate*2)
        number(2,2); number(16,2)
        data.append(contentsOf:"data".utf8); number(l.frames*2)
        for i in 0..<l.frames {
            number(Int(32767*sample(2 * .pi * Double(i*l.cycles)/Double(l.frames))),2)
        }
        return data
    }
}

enum Face { case loading, failed, ready, audioError, saveError }
final class Amp: ObservableObject {
    static let shared = Amp()
    @Published var pitch = Pitch()
    @Published var face = Face.loading
    @Published var playing = false
    private var player: AVAudioPlayer?
    private var bag = Set<AnyCancellable>()
    private var pending: Task<Void,Never>?
    private let key = "drone-box.pitch"
    init() {
        DM.removals.filter { $0 == "drone-box" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.stop() }.store(in:&bag)
        load()
    }
    func load() {
        face = .loading
        Task { @MainActor in
            do {
                if let raw = try await DM.storageGet(key) { pitch = try Pitch.read(raw) }
                face = .ready
            } catch { face = .failed }
        }
    }
    func save() {
        let previous = pending
        let value = pitch
        pending = Task { @MainActor in
            await previous?.value
            do {
                try await DM.storageSet(key,value.saved())
                if pitch == value && face == .saveError { face = .ready }
            } catch { if pitch == value { face = .saveError } }
        }
    }
    func change(_ edit:(inout Pitch)->Void) {
        var next = pitch
        edit(&next)
        guard next.valid, next != pitch else { return }
        pitch = next
        save()
        if playing { start() }
    }
    func stop() {
        playing = false
        if let old = player {
            player = nil
            old.setVolume(0,fadeDuration:0.22)
            Task { @MainActor in
                try? await Task.sleep(for:.milliseconds(260))
                old.stop()
            }
        }
    }
    func start() {
        stop()
        do {
            let sound = try AVAudioPlayer(data:pitch.wave())
            sound.volume = 0
            sound.numberOfLoops = -1
            guard sound.play() else { throw CocoaError(.fileReadUnknown) }
            sound.setVolume(0.55,fadeDuration:0.28)
            player = sound
            playing = true
            if face == .audioError { face = .ready }
        } catch { face = .audioError }
    }
}
