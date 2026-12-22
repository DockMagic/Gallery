import Foundation
import AVFoundation

let now = ISO8601DateFormatter().date(from: "2026-12-31T23:59:56Z")!
let end = ISO8601DateFormatter().date(from: "2027-01-01T00:00:01Z")!
expectEqual(MixSettings.remaining(until: end, now: now), "0:05")
expectEqual(MixSettings.remaining(until: end, now: end.addingTimeInterval(-0.03)), "0:01")
expectEqual(MixSettings.remaining(until: end, now: end.addingTimeInterval(1)), "0:00")
expectEqual(MixSettings.remaining(until: now.addingTimeInterval(5400), now: now), "1:30:00")
expectEqual(MixSettings.remaining(until: now.addingTimeInterval(3599), now: now), "59:59")
expectEqual(MixSettings.fade(until: nil,now: now), 1)
expectEqual(MixSettings.fade(until: end,now: now), 1)
expectEqual(MixSettings.fade(until: end,now: now.addingTimeInterval(2.5)), 0.5)
expectEqual(MixSettings.fade(until: end,now: end), 0)
expectEqual(MixSettings.fade(until: end,now: end.addingTimeInterval(1)), 0)

var mix = MixSettings()
expectEqual(try! MixSettings.decode(nil,now: now),mix)
mix.draft = "  \t "
mix.save()
expect(mix.favorites.isEmpty, "No blank names")
mix.draft = "  Storm   "
mix.save()
expectEqual(mix.matching, "Storm")
mix.levels = [0,100,23,20,56]
expect(mix.matching == nil,"Custom mix")
mix.draft = "storm"
mix.save()
expectEqual(mix.favorites.count, 1)
expectEqual(mix.favorites.first!.levels, mix.levels)
mix.draft = String(repeating: "é",count: 100)
mix.save()
expectEqual(mix.favorites.first!.name.count,32)
mix.draft = "Sunset \"Moon\""
mix.end = end
let saved = try! mix.encoded()
expectEqual(try! MixSettings.decode(saved,now: now),mix)
expect((try! MixSettings.decode(saved,now: end)).end == nil,"Expiry on reload")
expect((try? MixSettings.decode("{",now: now)) == nil,"Invalid JSON")
mix.favorites[0].levels = [1,2,3]
let damaged = try! mix.encoded()
expect((try? MixSettings.decode(damaged,now: now)) == nil,"Reject malformed stored presets")
mix.favorites = []
mix.levels = [-1,0,0,0,101]
let outOfRange = try! mix.encoded()
expect((try? MixSettings.decode(outOfRange,now: now)) == nil,"Reject out of range")
for h in [120.0,135.5,150.0] {
    for i in 0...100 {
        let y = 14 + (h-28)*Double(100-i)/100
        expectEqual(Fader.value(y:y,height:h),i)
    }
    expectEqual(Fader.value(y:-40,height:h),100)
    expectEqual(Fader.value(y:h+35,height:h),0)
}
let format = AVAudioFormat(standardFormatWithSampleRate: Double(Ambience.rate),channels: 2)!
let buffer = AVAudioPCMBuffer(pcmFormat: format,frameCapacity: AVAudioFrameCount(Ambience.frames))!
var source = Ambience()
expectEqual(source.fill(buffer,levels:.zero).power,.zero)
for channel in 0..<5 {
    var gain = SIMD8<Float>.zero
    gain[channel] = 1
    _ = source.fill(buffer,levels: gain)
    let m = source.fill(buffer,levels: gain)
    expect(m.value(channel) > 0.02,"Solo audible")
    for i in 0..<5 where i != channel { expectEqual(m.value(i),0) }
    expect(m.value(5)>0 && m.value(6)>0,"Both outputs")
}
var peak: Float = 0
let before = Date()
for _ in 0..<500 {
    _ = source.fill(buffer,levels:.one)
    for ch in 0...1 {
        let samples = buffer.floatChannelData![ch]
        for i in 0..<Ambience.frames {
            peak = max(peak,abs(samples[i]))
        }
    }
}
print("20 seconds at maximum, peak",peak,"render and scan seconds",Date().timeIntervalSince(before))
expect(peak < 1,"No clipping at maximum")
_ = source.fill(buffer,levels:.zero)
expectEqual(source.fill(buffer,levels:.zero).power,.zero)

// Render the actual engine without using the computer's audio output.

let unit = MixerAudio()
let engine = unit.engine
let fmt = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
let b = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: 960)!
do {
    try engine.enableManualRenderingMode(.offline, format: fmt, maximumFrameCount: 960)
    func pump() throws -> Double {
        var energy = 0.0
        for _ in 0..<10 {
            let status = try engine.renderOffline(960, to: b)
            if status != .success { print("Status",status.rawValue) }
            for i in 0..<Int(b.frameLength) { let x = Double(b.floatChannelData![0][i]); energy += x*x }
            Thread.sleep(forTimeInterval: 0.002)
        }
        return energy
    }
    unit.update(MixSettings())
    try unit.start()
    for _ in 0..<5 {let p = try pump(); print("Mix energy",p); expect(p > 0.1, "Refill keeps playing")}
    var silent = MixSettings()
    silent.levels = [0,0,0,0,0]
    unit.update(silent)
    _ = try pump()
    let p = try pump()
    print("Silent energy",p)
    expect(p < 0.00001,"Zero controls mute the stream")
    unit.stop()
    unit.update(MixSettings())
    try unit.start()
    let again = try pump()
    print("Restarted energy",again)
    expect(again > 0.1,"Can play again")
    unit.stop()
} catch {print(error); expect(false,"Offline rendering available")}
