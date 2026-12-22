import SwiftUI
import Foundation

var speeds = Set<Double>()
for i in 0..<100 {
    let small = i >= 97
    let size = [(171,40),(51,50),(51,240),(40,40),(320,42)][i%5]
    let rect = CGRect(x: 8, y: 4, width: small ? 16 : size.0, height: small ? 14 : size.1)
    let orbit = Orbit(rect: rect, index: i, active: false, pressed: false, small: small)
    speeds.insert(orbit.speed)
    let period = orbit.perimeter / orbit.speed
    let start = orbit.position(0)
    let end = orbit.position(period)
    expect(hypot(start.x-end.x,start.y-end.y) < 0.0001, "Seamless lap")
    var valid = true
    for j in 0...500 {
        let t = Double(j)*period/500
        let p = orbit.position(t)
        let q = orbit.position(t+0.1)
        let dx = max(0,abs(p.x-rect.midX)-rect.width/2+orbit.radius)
        let dy = max(0,abs(p.y-rect.midY)-rect.height/2+orbit.radius)
        if abs(hypot(dx,dy)-orbit.radius) > 0.00001 || abs(hypot(p.x-q.x,p.y-q.y)-orbit.speed/10) > 0.01 { valid = false }
    }
    expect(valid, "On track at a steady speed")
}
expectEqual(speeds.count,100)
func components(_ color: Color) -> [Double] {
    let rgb = NSColor(color).usingColorSpace(.sRGB)!
    return [rgb.redComponent, rgb.greenComponent, rgb.blueComponent]
}
let base = components(ConcentricOrbitsSkin.plum)
let tint = components(ConcentricOrbitsSkin.lavender)
for alpha in [0.0,0.10,0.19,0.27] {
    var rgb = [Double]()
    for k in 0..<3 {
        let channel: Double = base[k] * (1.0-alpha) + tint[k] * alpha
        rgb.append(pow((channel + 0.055)/1.055, 2.4))
    }
    let ratio = 1.05/(0.05+0.2126*rgb[0]+0.7152*rgb[1]+0.0722*rgb[2])
    print("White contrast",ratio)
    expect(ratio > 4.5,"Readable")
}
