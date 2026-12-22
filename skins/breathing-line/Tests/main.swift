import Foundation
import SwiftUI

for i in 0...600 {
    let t = Double(i) / 6
    let b = Light.brightness(t)
    expect((0.66...0.86).contains(b), "subtle pulse")
    expect(abs(b - Light.brightness(t + 10)) < 1e-10, "ten second cycle")
    expect(abs(b - Light.brightness(t + 1/6)) < 0.011, "smooth steps")
}
expect(Light.brightness(2.5) - Light.brightness(7.5) > 0.19, "visible change")
for n in [100, 420, 1800] {
    let bottom = CGSize(width: n, height: 48)
    let side = CGSize(width: 56, height: n)
    expectEqual(Light.strip(bottom, vertical: false, left: false), CGRect(x: 0,y: 46,width: n,height: 2))
    for left in [false,true] {
        expectEqual(Light.strip(side, vertical: true, left: left), CGRect(x: left ? 0 : 54,y: 0,width: 2,height: n))
    }
}
let rgb = Light.amber.resolve(in: EnvironmentValues())
func linear(_ channel: Float) -> Double {
    let hover = 0.125 * 0.68 + Double(channel) * 0.32
    let pressed = hover * 0.93 + 0.07
    return pow((pressed + 0.055)/1.055, 2.4)
}
let luminance = 0.2126 * linear(rgb.red) + 0.7152 * linear(rgb.green) + 0.0722 * linear(rgb.blue)
print("White contrast at peak wash with press",1.05/(0.05+luminance))
expect(1.05/(0.05+luminance) > 4.5, "readable white")
