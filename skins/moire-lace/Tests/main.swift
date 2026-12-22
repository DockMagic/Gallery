import SwiftUI
import Foundation

for length in [80.0, 320, 900, 2400] {
    for depth in [32.0, 56, 100] {
        for moving in [true, false] {
            let box = Lace.threads(length: length, depth: depth, moving: moving).boundingRect
            expect(box.width >= length && box.height >= depth + 0.05 * length, "coverage")
        }
        for size in [CGSize(width: depth, height: length), CGSize(width: length, height: depth)] {
            let tile = CGRect(origin: .zero, size: size)
            var previous = tile.insetBy(dx: -3, dy: -3)
            for i in 0..<5 {
                let r = Lace.ring(tile, index: i)
                expect(previous.contains(r) && min(r.width,r.height) >= depth * 0.2, "nested")
                expect(abs(r.midX-tile.midX)+abs(r.midY-tile.midY) < 0.001, "centered")
                previous = r
            }
        }
    }
}
expect(abs(Lace.angle(26)-0.05)<0.00001, "tilt")
expect(abs(Lace.angle(104)-Lace.angle(0))<0.00001, "cycle")
expect(abs(Lace.drift(9)-1.8)<0.001, "half pitch")
expect(Lace.beat(0,time: 9)>0.11 && Lace.beat(0,time: 0)==0, "travel")
for x in stride(from: -1200.0, through: 1200, by: 5) {
    expect(abs(Lace.beat(x,time: 17.999999)-Lace.beat(x,time: 18))<0.00001, "seam")
}
// Upper bound using the brightest channel at each layer, including pressed fill.
func over(_ base: Double, _ top: Double, _ alpha: Double) -> Double {
    base + (top - base) * alpha
}
let peak = over(over(over(0.27,0.96,0.23),0.96,Lace.beat(0,time: 9)),0.96,0.24)
let plate = over(peak,0.10,0.61)
let pressed = over(plate,1,0.09)
func luminance(_ v: Double) -> Double { pow((v+0.055)/1.055,2.4) }
let contrast = (luminance(over(pressed,1,0.90))+0.05)/(luminance(pressed)+0.05)
expect(contrast > 4.5, "secondary text on pressed plate")
print(contrast)
