import AVFoundation
import Combine
import DockMagicKit

struct Rhythm {
    let tempo: Int
    let beats: Int
    static let rate = 48000.0

    init?(tempo: Int, beats: Int) {
        guard (20...300).contains(tempo), (1...16).contains(beats) else { return nil }
        self.tempo = tempo
        self.beats = beats
    }

    func frame(_ beat: Int) -> Int {
        Int((Double(beat) * Self.rate * 60 / Double(tempo)).rounded())
    }
    var length: Int { frame(beats) }

    // One seamless bar. Only the short wooden taps need sample synthesis.
    func buffer() -> AVAudioPCMBuffer? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(length)),
              let samples = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = buffer.frameCapacity
        samples.update(repeating: 0, count: length)
        for beat in 0..<beats {
            let offset = frame(beat)
            let pitch = beat == 0 ? 1500.0 : 980.0
            let volume = beat == 0 ? 0.85 : 0.54
            for i in 0..<2600 {
                let time = Double(i) / Self.rate
                let angle = 2 * Double.pi * time * pitch
                let tone = sin(angle) * 0.76 + sin(angle * 1.59) * 0.24
                samples[offset + i] = Float(tone * volume * exp(-time * 112))
            }
        }
        return buffer
    }

    func swing(at frames: Double) -> Double {
        let count = max(0, frames) * Double(beats) / Double(length)
        return -cos(.pi * count)
    }
}

enum PlaybackError: Error { case unavailable }

final class ClickTrack {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private var rhythm: Rhythm?
    private var attached = false
    var changes: NotificationCenter.Publisher {
        NotificationCenter.default.publisher(for: .AVAudioEngineConfigurationChange, object: engine)
    }

    func start(_ pattern: Rhythm) throws {
        let output = engine.outputNode.outputFormat(forBus: 0)
        guard output.channelCount > 0, output.sampleRate > 0,
              let bar = pattern.buffer() else { throw PlaybackError.unavailable }
        if attached { node.stop() }
        if !attached {
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: bar.format)
            attached = true
        }
        if !engine.isRunning { try engine.start() }
        node.scheduleBuffer(bar, at: nil, options: .loops)
        rhythm = pattern
        node.play()
    }

    func stop() {
        if attached { node.stop() }
        engine.stop()
        rhythm = nil
    }

    // The audio device is the clock, including when the Dock was hidden between frames.
    func swing() -> Double {
        guard let rhythm, let render = node.lastRenderTime,
              let played = node.playerTime(forNodeTime: render) else { return 0 }
        let frames = Double(played.sampleTime) - node.outputPresentationLatency * Rhythm.rate
        return rhythm.swing(at: frames)
    }
}
