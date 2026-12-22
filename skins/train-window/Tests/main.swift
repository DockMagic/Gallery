import SwiftUI

for (hour, expected) in [(0.0,0.0),(5,0),(6.5,1),(8,2),(12,2),(16,2),(18.5,1),(21,0),(24,0)] {
    expectEqual(Daylight.stage(hour),expected)
}
let env = EnvironmentValues()
func rgb(_ color: Color) -> [Double] {
    let c = color.resolve(in: env)
    return [Double(c.red), Double(c.green), Double(c.blue)]
}
func luminance(_ components: [Double]) -> Double {
    let c = components.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
    return c[0]*0.2126 + c[1]*0.7152 + c[2]*0.0722
}
let veil = rgb(ink(0x071124))
let secondary = luminance(rgb(ink(0xf8e6c9)))
expect(luminance(rgb(ink(0xfff4d9))) > secondary, "cream primary is brighter")
var worst = Double.infinity
for minute in 0..<1440 {
    let hour = Double(minute)/60
    let l = Daylight(hour: hour)
    expect(abs(Daylight.stage(hour) - Daylight.stage(hour+1/60)) < 0.012, "smooth transition")
    let alpha = l.centerOpacity
    for color in l.sky + [l.peaks,l.snow,l.foothills,l.pasture,l.wheat,l.bank,l.leaves,l.shade,l.fence] {
        let muted = zip(rgb(color),veil).map { $0*(1-alpha) + $1*alpha }
        worst = min(worst,(secondary+0.05)/(luminance(muted)+0.05))
    }
}
print("Lowest centre contrast against the landscape",worst)
expect(worst >= 4.5, "secondary labels on glass")
let speeds = [Journey.mountains, Journey.hills, Journey.grass, Journey.corn, Journey.trees, Journey.rail]
expectEqual(speeds,speeds.sorted())
for (speed,period) in zip(speeds,[308.0,222,270,208,239,394]) {
    for t in [0,0.125,247.0,10000000] {
        func x(_ time: Double) -> Double { Journey.origin(time, speed: speed, period: period, phase: 131) }
        expect(x(t) > -period && x(t) <= 0, "wrapped and left of view")
        expect(abs(x(t+period/speed) - x(t)) < 0.0001, "full cycle")
        let distance = x(t)-x(t+0.125)
        expect(abs((distance < 0 ? distance + period : distance) - speed/8) < 0.0001, "smooth movement")
    }
}
expect(Journey.swing(0.6) > 0.99 && Journey.swing(1.8) < -0.99, "cloth swings both ways")
for w in [32.0,64,96,170,320] {
    for h in [32.0,64,96,170,320] {
        let pane = Pane(CGRect(x: 8, y: 6, width: w, height: h), hot: true)
        let route = Route([pane],phase: 0)
        expect(route.level >= -0.001 && route.scale > 0, "upright landscape fits")
        expect(pane.scale*53 < h && pane.scale*(21+12*1.12) < w/2, "cloth and light fit")
        expect(pane.radius <= min(w,h)*0.25, "corner clearance")
        expectEqual(route.visibility(at: 5, radius: 9),0)
        expectEqual(route.visibility(at: w/(2*route.scale),radius: 9),1)
    }
}
for count in [1,2,6,15,30] {
    let panes = (0..<count).map { Pane(CGRect(x: 170*$0, y: 6, width: 160, height: 65)) }
    let route = Route(panes,phase: 0)
    for i in 0..<count {
        expectEqual(route.visibility(at: CGFloat(i*170+165),radius: 27),0)
        expectEqual(route.visibility(at: CGFloat(i*170+80),radius: 27),1)
    }
}
