import AppKit
import SwiftUI

expect(Canopy.bark != nil, "Texture decodes")
for length in [32.0, 85, 190, 434, 435, 479, 480, 870, 1700, 5120] {
    var contained = true
    var slow = true
    var separate = true
    for frame in 0...1800 {
        let t = Double(frame)/6
        let xs = Canopy.centers(length,t)
        let next = Canopy.centers(length,t + 1.0/6)
        for (i,x) in xs.enumerated() {
            if x < 0 || x > length { contained = false }
            if abs(x-next[i]) > 0.62 { slow = false }
            if i > 0 && x-xs[i-1] < 130 { separate = false }
        }
    }
    expect(contained, "Centers inside bar")
    expect(slow, "Less than 0.62 pt per frame")
    expect(separate, "Shafts do not pile up")
}
for i in 0..<9 {
    let period = Double(10 + i%5)
    let start = Canopy.mote(0,i)
    expect(abs(start - Canopy.mote(period,i)) < 0.00001, "Mote repeats after its period")
    expect((0...800).allSatisfy { (0..<1).contains(Canopy.mote(Double($0)/6,i)) }, "Mote stays in range")
}
func luminance(_ color: Color) -> Double {
    let rgb = NSColor(color).usingColorSpace(.sRGB)!
    func linear(_ c: Double) -> Double {
        c <= 0.04045 ? c/12.92 : pow((c+0.055)/1.055,2.4)
    }
    return 0.2126*linear(rgb.redComponent) + 0.7152*linear(rgb.greenComponent) + 0.0722*linear(rgb.blueComponent)
}
for ink in [Canopy.cream,Canopy.parchment] {
    for surface in [Color(red:0.33,green:0.13,blue:0.08),Color(red:0.59,green:0.32,blue:0.13)] {
        let ratio = (luminance(ink)+0.05)/(luminance(surface)+0.05)
        print("Sample contrast",ratio)
        expect(ratio > 4.5,"Cream text on shaded and lit bark")
    }
}
