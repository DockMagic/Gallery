import SwiftUI
import AppKit

for i in 0..<2000 {
    let idle = Signal.height(i, active: false)
    let hover = Signal.height(i, active: true)
    expect(idle >= 0.11 && hover <= 0.931 && hover > idle + 0.29, "whole bars and clear growth")
}
for length in [96.0, 420, 872, 2400] {
    for t in [0.0, 1.99, 2, 3600, 86400] {
        let start = Int(floor(t * Signal.speed / Signal.pitch))
        let end = start + Int(ceil(length / Signal.pitch)) + 1
        expect(Signal.position(start,t) <= 0 && Signal.position(end,t) >= length, "covers both ends")
        let delta = Signal.position(start,t) - Signal.position(start,t + 0.125)
        expect(abs(delta - 0.3125) < 0.00001, "slow drift")
    }
}
var minimum = 21.0
for n in 0...100 {
    let f = Double(n) / 100
    let color = NSColor(Signal.tint(f)).usingColorSpace(.sRGB)!
    expect(abs(color.redComponent - (1 - 0.39*f)) < 0.001, "red fades")
    expect(abs(color.blueComponent - (0.39 + 0.61*f)) < 0.001, "blue rises")
    func linear(_ v: Double, _ base: Double) -> Double {
        let x = base + (v - base) * Signal.hoverOpacity
        return pow((x + 0.055) / 1.055, 2.4)
    }
    let y = 0.2126 * linear(color.redComponent,0.035) + 0.7152 * linear(color.greenComponent,0.068) + 0.0722 * linear(color.blueComponent,0.155)
    minimum = min(minimum, 1.05 / (y + 0.05))
}
expect(minimum > 4.5, "white contrast")
print(minimum)
