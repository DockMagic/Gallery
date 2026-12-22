import SwiftUI

var calendar = Calendar(identifier: .gregorian)
let origin = Date(timeIntervalSince1970: 0)
for (offset, palette) in [(7, Daylight.peach), (12, .noon), (-5, .lilac), (0, .lilac)] {
    calendar.timeZone = TimeZone(secondsFromGMT: offset * 3600)!
    expect(Daylight.local(origin, calendar: calendar) == palette, "Local hour at offset \(offset)")
}
expect(Daylight.at(hour: 10)[.sky] == Daylight.peach[.sky].mix(Daylight.noon[.sky], 0.5), "Halfway to noon")
expect(Daylight.at(hour: 16.25)[.hill] == Daylight.noon[.hill].mix(Daylight.lilac[.hill], 0.5), "Evening blend")
expect(Daylight.at(hour: 5)[.light] == Daylight.lilac[.light].mix(Daylight.peach[.light], 0.5), "Dawn blend")

func luminance(_ p: Pigment) -> Double {
    func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    return 0.2126 * linear(p.r) + 0.7152 * linear(p.g) + 0.0722 * linear(p.b)
}
var previous = Daylight.at(hour: 0)
var maxChange = 0.0
var minContrast = Double.infinity
for minute in 1...1440 {
    let palette = Daylight.at(hour: Double(minute % 1440) / 60)
    for (p,q) in zip(previous.pigments, palette.pigments) {
        maxChange = max(maxChange, abs(p.r-q.r), abs(p.g-q.g), abs(p.b-q.b))
        let paper = p.mix(.linen, Pigment.baseOpacity).mix(.wash, Pigment.washOpacity)
        let selected = paper.mix(Pigment(0xff8000), 0.14)
        minContrast = min(minContrast, (min(luminance(paper), luminance(selected)) + 0.05) /
                          (luminance(.muted) + 0.05))
    }
    previous = palette
}
print("Max channel change per minute", maxChange, "Minimum modelled secondary contrast", minContrast)
expect(maxChange < 0.012, "Smooth through the day and midnight")
expect(luminance(.ink) < luminance(.muted) && minContrast >= 4.5, "Readable navy and secondary text")

for size in [CGSize(width: 17, height: 17), CGSize(width: 52, height: 50),
             CGSize(width: 40, height: 132), CGSize(width: 305, height: 40)] {
    let rect = CGRect(origin: .zero, size: size)
    let rim = Rim(frame: rect, radius: min(size.width, size.height) * 0.216)
    let points = (0...1000).map { rim.point(Double($0) / 1000, offset: 0) }
    let xs = points.map(\.x)
    let ys = points.map(\.y)
    expect(abs(xs.min()!) < 0.001 && abs(xs.max()! - rect.width) < 0.001, "Halo spans full width")
    expect(abs(ys.min()!) < 0.001 && abs(ys.max()! - rect.height) < 0.001, "Halo spans full height")
    expect(zip(points, points.dropFirst()).allSatisfy { a,b in
        abs(hypot(a.x-b.x, a.y-b.y) - rim.length / 1000) < 0.002
    }, "Even spacing around corners")
}
for side in [false, true] {
    for length in [92.0, 160.0, 440.0, 934.0, 2200.0] {
        for width in [32.0, 58.0, 88.0] {
            let size = side ? CGSize(width: width, height: length) : CGSize(width: length, height: width)
            let scene = Landscape(size: size, side: side)
            expect(scene.sun.y < scene.ridges(x: scene.sun.x)[0], "Sun above the horizon")
            expect((0...100).allSatisfy { i in
                let hills = scene.ridges(x: Double(size.width) * Double(i) / 100.0)
                return hills[0] > 0 && hills[0] < size.height && (!side || hills == hills.sorted())
            }, "Upright landscape for \(size)")
        }
    }
}
var first = Scatter()
var second = Scatter()
expect((0..<20000).allSatisfy { _ in
    let n = first.next()
    return n == second.next() && (0..<1).contains(n)
}, "Stable, bounded brush placement")
let levels = (0...600).map { SunFlecks.glow(Double($0) * 1.17 / 6) }
expect(levels.min() == 0 && levels.max()! > 0.99 && levels.max()! <= 1, "Shimmer fades in and out")
expect(zip(levels, levels.dropFirst()).allSatisfy { abs($0 - $1) < 0.26 }, "No sudden flash at six frames per second")
