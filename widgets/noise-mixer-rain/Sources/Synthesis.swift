import AVFoundation
import Foundation

// A single producer generates stereo frames at 24 kHz. Each filter keeps its
// history across buffers, so even a long session has no repeating loop seam.
struct NoiseStream {
    var seed: UInt32
    mutating func white() -> Float {
        seed ^= seed << 13
        seed ^= seed >> 17
        seed ^= seed << 5
        return Float(Int32(bitPattern: seed)) * 4.656613e-10
    }
}

struct Ambience {
    private var rng = NoiseStream(seed: 28746317)
    private var rain: Float = 0, body: Float = 0, drops: Float = 0, splash: Float = 0
    private var foam: Float = 0, tide: Float = 0, deep: Float = 0
    private var air: Float = 0, breeze: Float = 0, hiss: Float = 0
    private var track: Float = 0, bass: Float = 0, wheel: Float = 0
    private var spread: Float = 0
    private var gain = SIMD8<Float>.zero
    private var time: Double = 0
    private var phase: Float = 0
    static let rate = 24000
    static let frames = 960

    // Only the slow envelopes need transcendental functions. Evaluate once
    // per block, then interpolate gains and the surf envelope at audio rate.
    private var swell: Float = 0
    mutating func fill(_ buffer: AVAudioPCMBuffer, levels: SIMD8<Float>) -> MeterReading {
        let n = Int(buffer.frameCapacity)
        buffer.frameLength = buffer.frameCapacity
        guard let data = buffer.floatChannelData else { return .init() }
        let left = data[0], right = data[1]
        let step = (levels - gain) / Float(n)
        let t = time
        let surf = 0.5 + 0.5 * sin(t * 0.91 + 0.72 * sin(0.33*t))
        let nextSwell = Float(0.19 + surf * surf * (0.75 + 0.18 * sin(t*0.52)))
        let rise = (nextSwell - swell) / Float(n)
        let rotation = Float(94.3 + 0.37*sin(0.81*t)) / Float(Self.rate)
        let beat = (t * 0.82).truncatingRemainder(dividingBy: 1)
        let joints = Float(exp(-beat*15) + (beat > 0.16 ? exp(-(beat-0.16)*19) : 0))
        var power = SIMD8<Float>.zero
        for i in 0..<n {
            gain += step
            swell += rise
            // Dense, fine patter over a softer bed, with random short splashes.
            let a = rng.white()
            rain += 0.69 * (a - rain)
            body += 0.104 * (rain - body)
            drops = a > 0.998 ? 1 : drops * 0.995
            splash += 0.38 * (rng.white() - splash)
            let r = (rain * 0.082 + body * 0.17 + splash * drops * 0.34) * gain[0]

            let b = rng.white()
            foam += (0.15 + swell * 0.34) * (b - foam)
            tide += 0.066 * (foam - tide)
            deep += 0.018 * (tide - deep)
            let w = ((foam - tide) * 0.11 + tide * 0.24 + deep * 0.68) * swell * gain[1]

            // Parabolic sine approximation for the motor and blade harmonic.
            phase += rotation
            if phase >= 1 { phase -= 1 }
            let p = phase * 2 - 1
            let q = p * 2 - (p < 0 ? -1 : 1)
            air += 0.14 * (rng.white() - air)
            breeze += 0.035 * (air - breeze)
            let motor = 0.16 * p * (1 - abs(p)) + 0.052 * q * (1 - abs(q))
            let f = (motor + 0.12 * air + 0.17 * breeze) * gain[2]

            hiss += 0.53 * (rng.white() - hiss)
            let s = hiss * 0.107 * gain[3]

            track += 0.032 * (rng.white() - track)
            bass += 0.019 * (track - bass)
            wheel += 0.006 * (bass - wheel)
            let rumble = ((bass-wheel) * 1.74 + track * (0.21 + joints * 0.94)) * gain[4]
            spread += 0.4 * (rng.white() - spread)
            let side = (spread * (gain[0] + gain[3] + swell * gain[1]) + splash * gain[2]) * 0.044
            let mono = r + w + f + s + rumble
            let l = Self.limit(mono + side), z = Self.limit(mono - side)
            left[i] = l
            right[i] = z
            let sample = SIMD8<Float>(r,w,f,s,rumble,l,z,0)
            power += sample * sample
        }
        time += Double(n) / Double(Self.rate)
        gain = levels
        return MeterReading(power: power / Float(n))
    }

    mutating func resetGain() {
        gain = .zero
    }

    private static func limit(_ x: Float) -> Float {
        x / (1 + 0.55 * abs(x))
    }
}

struct MeterReading {
    var power = SIMD8<Float>.zero
    func value(_ index: Int) -> Double {
        let rms = Double(power[index]).squareRoot()
        return min(1, rms * (index < 5 ? 15 : 10))
    }
    static let ocean = MeterReading(power: SIMD8<Float>(0,0.003,0,0.00001,0,0.0035,0.003,0))
    static let sample = MeterReading(power: SIMD8<Float>(0.002,0.0006,0.00025,0.00006,0.00045,0.004,0.0032,0))
}

// The serial queue owns the generator, the three reusable buffers and the
// player. Render callbacks only return a slot to the queue.
final class MixerAudio: @unchecked Sendable {
    let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let queue = DispatchQueue(label: "cafe.audio", qos: .userInitiated)
    private var stream = Ambience()
    private var buffers: [AVAudioPCMBuffer] = []
    private var generation = 0
    private var levels = SIMD8<Float>.zero
    private var deadline: Date?
    private let meterLock = NSLock()
    private var reading = MeterReading()
    var meters: MeterReading { meterLock.withLock { reading } }

    init() {
        let format = AVAudioFormat(standardFormatWithSampleRate: Double(Ambience.rate), channels: 2)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        for _ in 0..<3 {
            if let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(Ambience.frames)) {
                buffers.append(buffer)
            }
        }
    }
    func update(_ settings: MixSettings) {
        queue.async {
            self.levels = settings.gains
            self.deadline = settings.end
        }
    }
    func start() throws {
        try queue.sync {
            guard buffers.count == 3 else { throw CocoaError(.coderInvalidValue) }
            try engine.start()
            generation += 1
            for slot in buffers.indices { enqueue(slot, generation) }
            player.play()
        }
    }
    private func enqueue(_ slot: Int, _ token: Int) {
        guard token == generation else { return }
        let fade = MixSettings.fade(until: deadline, now: Date())
        let m = stream.fill(buffers[slot], levels: levels * fade)
        meterLock.withLock {
            // Dampen the VU movement while leaving the individual bars responsive.
            var next = m
            for i in 5...6 {
                next.power[i] = 0.65 * reading.power[i] + 0.35 * m.power[i]
            }
            reading = next
        }
        player.scheduleBuffer(buffers[slot], completionCallbackType: .dataRendered) { [weak self] _ in
            self?.queue.async { [weak self] in self?.enqueue(slot, token) }
        }
    }
    func stop() {
        queue.sync {
            generation += 1
            player.stop()
            engine.stop()
            stream.resetGain()
            meterLock.withLock { reading = .init() }
        }
    }
}
