import AppKit
import SwiftUI

var peaks = [Double]()
var last = 0.0
var smooth = true
var lit = 0
for tick in 0...5760 {
    let t = Double(tick) / 8
    let pulse = Sky.lightning(at: t, count: 5)
    let v = pulse?.strength ?? 0
    if v > 0.99999 { peaks.append(t) }
    if v > 0.001 { lit += 1 }
    if !(0...1).contains(v) || abs(v - last) > 0.08 { smooth = false }
    last = v
}
expect(smooth, "Each lightning step is gradual at eight frames per second")
expectEqual(peaks.count, 8, "Four swells per six minutes")
expect(zip(peaks, peaks.dropFirst()).allSatisfy { $1 - $0 > 75 }, "Swells are well separated")
expect(lit < 5760 / 16, "Lightning is absent for over 93 percent of the cycle")
expect(Sky.lightning(at: 51.5, count: 0) == nil, "No bank means no lightning")
for seed in 0..<30 {
    var visibleJumps = false
    var previous = Sky.drop(time: 0, seed: seed)
    for tick in 1..<120 {
        let point = Sky.drop(time: Double(tick) / 8, seed: seed)
        if point.point.y < previous.point.y && max(previous.strength, point.strength) > 0.02 {
            visibleJumps = true
        }
        previous = point
    }
    expect(!visibleJumps, "Rain fades before wrapping")
}

// Track a whole oscillation at the same cadence as the live Dock.
let rest = Sky.Bank(x: 0, y: 0, sx: 1, sy: 1)
let frames = (0...960).map { Sky.Billow(rest, index: 0, time: Double($0) / 8) }
func travel(_ values: [CGFloat]) -> CGFloat { values.max()! - values.min()! }
let crest = frames.map { $0.bank.y + 3 * $0.bank.sy }
expect(travel(crest) > 7 && crest.min()! > 0, "Tops visibly swell without being clipped")
expect(frames.allSatisfy { abs($0.bank.y + 72 * $0.bank.sy - 72) < 0.001 }, "Swell stays anchored above the rain")
let tracks = [frames.map { $0.far.tx }, frames.map { $0.bank.x }, frames.map { $0.middle.tx },
              frames.map { $0.front.tx }, frames.map { $0.curl.tx }, frames.map { $0.low.tx }]
var periods = Set<Int>()
for track in tracks {
    let velocity = zip(track, track.dropFirst()).map { $1 - $0 }
    let turns = (1..<velocity.count).filter { velocity[$0 - 1] * velocity[$0] <= 0 }
    expect(travel(track) > 12, "Each cloud layer drifts")
    expect(velocity.allSatisfy { abs($0) < 0.28 }, "No sudden jumps between frames")
    if turns.count >= 2 {
        periods.insert(Int((Double(turns[1] - turns[0]) / 4).rounded()))
    }
}
expectEqual(periods.count, tracks.count, "Each depth has a different drift period")
expect(periods.allSatisfy { (35...115).contains($0) }, "All cloud cycles are slow")

func luminance(_ color: NSColor) -> Double {
    func linear(_ v: Double) -> Double {
        v < 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }
    let rgb = color.usingColorSpace(.sRGB)!
    return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent) + 0.0722 * linear(rgb.blueComponent)
}

MainActor.assumeIsolated {
    for (w, h) in [(118,48), (1200,67), (54,156), (77,940), (85,210), (340,84)] {
        let side = h > w
        let size = CGSize(width: w, height: h)
        let sky = Sky(size: size, side: side)
        let banks = sky.banks
        for t in peaks {
            let event = Sky.lightning(at: t, count: banks.count)!
            expect(banks.indices.contains(event.index), "Storm lights an existing bank")
            let b = Sky.Billow(banks[event.index], index: event.index, time: t).bank
            let x = b.x + 175 * b.sx
            let y = b.y + 42 * b.sy
            expect(x > 0 && x < sky.width && y > 0 && y < sky.height, "The glow is in the frame")
        }
        let count = max(1, max(w,h) / min(w,h))
        let step = CGFloat(max(w,h)) / CGFloat(count)
        let rects: [CGRect] = (0..<count).map { i in
            let start = CGFloat(i) * step
            if side { return CGRect(x: 3,y: start+3,width: size.width-6,height: step-6) }
            return CGRect(x: start+3,y: 5,width: step-6,height: size.height-10)
        }
        for r in rects {
            let box = Sky.tile(r, small: false).boundingRect
            expect(box == r || abs(box.width-r.width) + abs(box.height-r.height) < 0.01, "Glow fills the tile")
        }
        var contrasts: [Double] = []
        for time in [3.0, 18.25, 51.5, 144.5] {
          for state in 0...2 {
            let scene = Canvas { g, _ in
                sky.landscape(&g, layers: banks)
                sky.animate(&g, layers: banks, time: time, active: nil)
                let motion = banks.enumerated().map { Sky.Billow($0.element, index: $0.offset, time: time) }
                for rect in rects {
                    if state > 0 {
                        sky.backlight(&g, inside: Sky.tile(rect, small: false), motion: motion)
                    }
                    Storm.light(&g, rect, state == 1, state == 2)
                }
            }.frame(width: size.width, height: size.height)
            let renderer = ImageRenderer(content: scene)
            let pixels = NSBitmapImageRep(cgImage: renderer.cgImage!)
            var brightest = 0.0
            for rect in rects {
                for y in (Int(rect.minY)+4)..<(Int(rect.maxY)-4) {
                    for x in (Int(rect.minX)+4)..<(Int(rect.maxX)-4) {
                        brightest = max(brightest, luminance(pixels.colorAt(x: x,y: y)!))
                    }
                }
            }
            contrasts.append(1.05 / (0.05 + brightest))
          }
        }
        print(w,h,contrasts.min()!)
        expect(contrasts.min()! >= 4.5, "White text stays readable during lightning, hover and press")
    }
}
