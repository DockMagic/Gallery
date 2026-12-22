import SwiftUI
import Foundation

func luminance(_ rgb: [Double]) -> Double {
    let linear = rgb.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
    return linear[0]*0.2126 + linear[1]*0.7152 + linear[2]*0.0722
}
let base = [0.095, 0.046, 0.19]
let label = luminance([0.97,0.98,1])
let glow = DriftField.glow.resolve(in: EnvironmentValues())
let tint = [Double(glow.red), Double(glow.green), Double(glow.blue)]
for i in DriftField.inks.indices {
    let ink = DriftField.inks[i].resolve(in: EnvironmentValues())
    let rgb = [Double(ink.red),Double(ink.green),Double(ink.blue)]
    // Bound the brightest blend at the centre, including a white grain sample.
    var idle = 0.0
    for light in [0.0, DriftField.pressStrength, DriftField.hoverStrength] {
        var background = [Double]()
        for j in 0..<3 {
            let dimmed = (0.91 * rgb[j] + 0.09 * base[j]) * 0.85
            background.append((dimmed * (1-light) + light * tint[j]) * 0.966 + 0.034)
        }
        let ratio = (label + 0.05)/(luminance(background)+0.05)
        if light == 0 { idle = luminance(background) }
        let lift = luminance(background) / idle
        if light == DriftField.hoverStrength { expect(lift > 1.45, "visible luminance increase") }
        print(i,light,ratio,lift)
        expect(ratio >= 4.5, "secondary label contrast")
    }
    var low = 2.0, high = -1.0, speed = 0.0
    for tick in 0...1200 {
        let t = Double(tick)/2
        let p = DriftField.centre(i,t)
        let next = DriftField.centre(i,t+0.5)
        low = min(low,p.x)
        high = max(high,p.x)
        speed = max(speed,abs(next.x-p.x))
    }
    expect(high-low > 0.16 && high-low < 0.165, "slow wandering range")
    expect(speed < 0.0019, "half-second movement")
}
for length in [140.0, 640.0, 1600.0] {
    for side in [false,true] {
        let width = side ? 48 : length/4
        let height = side ? length/4 : 40
        let tile = CGRect(x: 4,y: 4,width: width,height: height)
        let pool = DriftField.poolSize(tile)
        expect(pool.width > width && pool.height > height, "pool spans both axes")
        expect(abs(pool.width/pool.height - width/height) < 0.001, "tile proportions")
    }
}
