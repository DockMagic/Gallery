import SwiftUI
func luminance(_ color: Color) -> Double {
    let rgb = color.resolve(in: EnvironmentValues())
    return 0.2126 * Double(rgb.linearRed) + 0.7152 * Double(rgb.linearGreen) + 0.0722 * Double(rgb.linearBlue)
}
for hot in [false,true] {
    for down in [false,true] {
        for shade in Rack.face(hot, down) {
            for ink in [Color.white, Rack.ink] {
                let ratio = (luminance(ink)+0.05)/(luminance(shade)+0.05)
                expect(ratio >= 4.5, "text contrast")
            }
        }
    }
}
expect(luminance(Rack.face(true,false)[0]) > luminance(Rack.face(false,false)[0]), "hover lift")
for i in 0..<50 {
    let levels = (0...200).map { Rack.light(Double($0)/6, i) }
    expect(levels.min()! >= 0.43 && levels.min()! < 0.6 && levels.max()! <= 1, "soft pulse")
    expect(levels.filter { $0 == 1 }.count > 150, "mostly steady")
}
expectEqual(Rack.travel(0), 0, "start")
expectEqual(Rack.travel(1.45), 1, "end")
for step in 0...100 {
    let t = Double(step)/20
    expect(Rack.travel(t) <= Rack.travel(t+0.05) && Rack.travel(t) <= 1, "bounded and forward")
}
for size in 24...600 {
    let w = CGFloat(size)
    expect((w - Rack.strip(w))/2 >= 7.3, "screw clearance at \(size)")
}

