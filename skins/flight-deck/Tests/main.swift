import Foundation

for (minute, expected) in [(0, 0.0), (360, 0), (420, 0.5), (480, 1), (720, 1),
                           (1080, 1), (1140, 0.5), (1200, 0), (1439, 0)] {
    expectEqual(Lighting.daylight(minute), expected)
}
var largestStep = 0.0
for minute in 0..<1440 {
    let d = Lighting.daylight(minute)
    largestStep = max(largestStep, abs(d - Lighting.daylight((minute + 1) % 1440)))
}
expect(largestStep <= 0.0125, "Smooth daylight including midnight")
for i in 0..<3 {
    let warm = Lighting.lamp(i, day: 0)
    let cool = Lighting.lamp(i, day: 1)
    expect(warm.r / warm.g > cool.r / cool.g, "Warmer lamp at night")
}

func luminance(_ ink: Ink) -> Double {
    func channel(_ v: Double) -> Double {
        let x = v / 255
        return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * channel(ink.r) + 0.7152 * channel(ink.g) + 0.0722 * channel(ink.b)
}
var minimum = 100.0
for day in [0.0, 0.5, 1.0] {
    for state in 0...2 {
        let stops = Lighting.face(day: day, active: state != 0, down: state == 2)
        for base in stops {
            let flood = state == 0 ? base : base.mix(Lighting.amber, Lighting.floodOpacity)
            for background in [flood, flood.mix(Lighting.selection, Lighting.selectionOpacity)] {
                for ink in [Ink(0xffffff), Lighting.label] {
                    minimum = min(minimum, (luminance(ink) + 0.05) / (luminance(background) + 0.05))
                }
            }
        }
    }
}
print("Lowest modeled text contrast", minimum)
expect(minimum >= 4.5, "White and amber on day, dusk, night and interaction fills")

var maxBankStep = 0.0, maxPowerStep = 0.0
var low = 1.0, high = 0.0
for step in 0...1800 {
    let t = Double(step) / 6
    let tilt = Lighting.bank(t)
    maxBankStep = max(maxBankStep, abs(tilt - Lighting.bank(t - 1.0/6)))
    expect(abs(tilt) <= 1, "Bank within strip")
    for lamp in 0..<15 {
        let power = Lighting.intensity(lamp, time: t)
        low = min(low, power)
        high = max(high, power)
        maxPowerStep = max(maxPowerStep, abs(power - Lighting.intensity(lamp, time: t - 1.0/6)))
    }
}
print("Five minutes at 6 fps, largest changes", maxBankStep, maxPowerStep)
expect(maxBankStep > 0 && maxBankStep < 0.02, "Gradual bank")
expect(maxPowerStep > 0 && maxPowerStep < 0.016, "Gradual light changes")
expect(low >= 0.62 && high <= 1 && high - low > 0.3, "Lamps vary without going dark")

var layouts = 0
for edge in 0..<3 {
    for depth: CGFloat in [36, 52, 76, 108] {
        for count in [1, 2, 6, 20] {
            let vertical = edge != 0
            let pad: CGFloat = vertical ? 3 : 6
            let gap: CGFloat = vertical ? 5 : 10
            let span = depth - 2 * pad
            var start: CGFloat = vertical ? 24 : 12
            func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                vertical ? CGRect(x: y, y: x, width: h, height: w) : CGRect(x: x, y: y, width: w, height: h)
            }
            var tiles: [CGRect] = []
            for n in 0..<count {
                let w = span * CGFloat(n % 3 + 1)
                tiles.append(rect(start, pad, w, span))
                start += w + gap
            }
            let divider = rect(start, pad + 1, 1, span - 2)
            let b = span * 0.4
            let end = start + (vertical ? 8 : 35)
            var controls = [rect(end, pad, b, b), rect(end, depth - pad - b, b, b)]
            if vertical { controls.append(rect(4, depth/2 - 7, 15, 14)) }
            let length = end + b + 10
            let size = vertical ? CGSize(width: depth, height: length) : CGSize(width: length, height: depth)
            let axis = DeckAxis(size: size, vertical: vertical, left: edge == 1)
            let panel = PanelLayout(axis: axis, tiles: tiles, controls: controls, divider: divider)
            expectEqual(panel.frames.count, count)
            expect(panel.lamps.count >= 3, "Room for all three lamp colors on edge \(edge) at \(count) tiles")
            let occupied = (tiles + controls + [divider]).map(axis.local)
            let bounds = CGRect(x: 0, y: 0, width: length, height: depth)
            let details = panel.lamps + [panel.strip] + [panel.dial].compactMap { $0 }
            for detail in details {
                expect(bounds.contains(detail), "Detail fits bar")
                expect(!occupied.contains { $0.intersects(detail) }, "Clear of tiles, buttons and divider")
            }
            let point = axis.point(panel.strip.midX, panel.strip.maxY)
            let distance = vertical ? (edge == 1 ? point.x : depth - point.x) : depth - point.y
            expect(abs(distance - 0.06) < 0.001, "Strip on outer edge")
            layouts += 1
        }
    }
}
print("Checked layouts", layouts)
