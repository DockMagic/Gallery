import SwiftUI

for length: CGFloat in [80, 130, 420, 870, 2400] {
    for depth: CGFloat in [36, 50, 72, 96] {
        let initial = Sweep(length: length, depth: depth, time: 0)
        var last = initial.center
        for frame in 1...224 {
            let s = Sweep(length: length, depth: depth, time: Double(frame)/8)
            expect(s.start > 0 && s.start < s.center && s.center < s.end && s.end < length, "Bend fits")
            expect(abs(s.center - last) < 2.3, "Gentle steps")
            if frame == 56 { expect(s.center > initial.center, "Forward") }
            if frame == 168 { expect(s.center < initial.center, "Return") }
            last = s.center
        }
        expect(abs(initial.center - last) < 0.001, "Seamless loop")
    }
}
func rgb(_ color: Color) -> [Double] {
    let c = NSColor(color).usingColorSpace(.sRGB)!
    return [c.redComponent, c.greenComponent, c.blueComponent]
}
func luminance(_ values: [Double]) -> Double {
    zip(values, [0.2126, 0.7152, 0.0722]).reduce(0) { result, pair in
        let v = pair.0
        return result + pair.1 * (v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055, 2.4))
    }
}
for band in Ink.bands + [Ink.paper] {
    let base = zip(rgb(band), rgb(Ink.shade)).map { $0 * 0.39 + $1 * 0.61 }
    let printed = zip(base, rgb(Ink.cream)).map { $0 * 0.918 + $1 * 0.082 }
    for label in [Ink.cream, Ink.biscuit] {
        let ratio = (luminance(rgb(label))+0.05)/(luminance(printed)+0.05)
        expect(ratio >= 4.5, "Text contrast")
        print(ratio)
    }
}
