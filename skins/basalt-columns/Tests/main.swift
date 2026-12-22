import Foundation

expectEqual(Tide.phase(0), 0)
expectEqual(Tide.phase(3.5), 0.5)
expectEqual(Tide.phase(7), 1)
expectEqual(Tide.phase(15.99), 1)
expectEqual(Tide.phase(16), 0)
for width in 12...1600 {
    let n = Tide.count(CGFloat(width))
    expect(n >= 2 && CGFloat(width) / CGFloat(n) <= 26.25, "Column spacing")
}
import SwiftUI
for lift in [0.0, 0.5, 1.0] {
    for front in [true, false] {
        let brightest = Tide.slate(Tide.light(1, lift, front) + 0.045)
        let rgb = brightest.resolve(in: EnvironmentValues())
        let luma = 0.2126 * rgb.linearRed + 0.7152 * rgb.linearGreen + 0.0722 * rgb.linearBlue
        expect(1.05 / (luma + 0.05) > 4.5, "White text contrast")
        expect(rgb.red < rgb.green && rgb.green < rgb.blue, "Cool slate")
    }
}
var heights = Set<Int>()
for i in 0...100 {
    let elevation = Tide.elevation(i, 20)
    expect(abs(elevation) <= 5.6, "Column height range")
    heights.insert(Int(elevation))
    for frame in 0...56 {
        let crest = Tide.crest(Double(i)/100, Double(frame)/56)
        expect(crest >= 1.18 && crest <= 4.62, "Surf stays at the bottom")
    }
}
expect(heights.count > 8, "Distinct levels")
