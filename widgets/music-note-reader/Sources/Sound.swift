import AVFoundation
import Combine
import DockMagicKit

final class Piano {
    static let shared = Piano()
    private var players: [Int: AVAudioPlayer] = [:]
    private var removal: AnyCancellable?
    private init() {
        removal = DM.removals.filter { $0 == "note-reader" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.stop() }
    }
    func stop() {
        for player in players.values where player.isPlaying { player.stop() }
    }
    func play(_ midi: Int) -> Bool {
        if players[midi] == nil {
            players[midi] = try? AVAudioPlayer(data: Self.wave(midi))
            players[midi]?.prepareToPlay()
        }
        guard let player = players[midi] else { return false }
        player.currentTime = 0
        return player.play()
    }
    static func frequency(_ midi: Int) -> Double { 440 * pow(2, Double(midi - 69)/12) }
    // Mono PCM, with a soft hammer attack and faster decay on the upper partials.
    static func wave(_ midi: Int) -> Data {
        let rate = 24000
        let frames = 28800
        var data = Data()
        func word<T: FixedWidthInteger>(_ number: T) {
            for i in 0..<MemoryLayout<T>.size { data.append(UInt8(truncatingIfNeeded: number >> (8*i))) }
        }
        data.append(contentsOf: "RIFF".utf8)
        word(UInt32(36 + frames*2))
        data.append(contentsOf: "WAVEfmt ".utf8)
        word(UInt32(16)); word(UInt16(1)); word(UInt16(1))
        word(UInt32(rate)); word(UInt32(2*rate)); word(UInt16(2)); word(UInt16(16))
        data.append(contentsOf: "data".utf8); word(UInt32(frames*2))
        let speed = 2 * Double.pi * frequency(midi) / Double(rate)
        data.reserveCapacity(44 + frames*2)
        for i in 0..<frames {
            let t = Double(i) / Double(rate)
            let p = Double(i) * speed
            let attack = min(1,t*180) * min(1,(1.2-t)*6)
            let soft = sin(p) + 0.32*sin(p*2.001)*exp(-2*t)
            let bright = (0.18*sin(p*3.005) + 0.08*sin(p*4.01))*exp(-6*t)
            word(Int16(11500 * attack * exp(-2.8*t) * (soft + bright)))
        }
        return data
    }
}
