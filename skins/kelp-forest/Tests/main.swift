import DockMagicKit
import SwiftUI
import AppKit

func luminance(_ c: NSColor) -> Double {
    let rgb = c.usingColorSpace(.sRGB)!
    func linear(_ u: Double) -> Double {
        u <= 0.04045 ? u/12.92 : pow((u+0.055)/1.055, 2.4)
    }
    return 0.2126*linear(rgb.redComponent) + 0.7152*linear(rgb.greenComponent) + 0.0722*linear(rgb.blueComponent)
}

let depths = Water.depths.map { luminance(NSColor(Color(sea: $0))) }
let cream = luminance(NSColor(Water.cream))
let secondary = luminance(NSColor(Water.linen))
expect(cream > secondary && secondary > 0.78, "Light cream primary and secondary text")
expect(zip(depths, depths.dropFirst()).allSatisfy { $0 > $1 }, "Water darkens with depth")
expect((secondary+0.05)/(depths[0]+0.05) >= 4.5, "Contrast on surface")
expectEqual(Wake.amount(-1), 0)
expectEqual(Wake.amount(0.44), 0.5)
expectEqual(Wake.amount(1), 1)
let frame = CGRect(x: 4, y: 104, width: 52, height: 52)
let next = frame.offsetBy(dx: 0, dy: 54)
let event = Wake.Change(from: nil, to: frame, start: 0)
let change = Wake.Change(from: frame, to: next, start: 0.29)
let before = Wake(target: frame, changes: [event], now: 0.29)
let after = Wake(target: next, changes: [event, change], now: 0.29)
for y in stride(from: 80.0, through: 240.0, by: 2) {
    let diff = before.push(11,y,60,side:true) - after.push(11,y,60,side:true)
    expect(abs(diff) < 0.00001, "Continuous bend on quick retargeting")
}
for side in [true, false] {
    let wake = Wake(target: frame)
    let shift = wake.push(20,130,60,side:side)
    expect(shift < -15 && shift == -wake.push(40,130,60,side:side), "Part in opposite directions")
    expectEqual(wake.push(side ? 11 : 200, 12,60,side:side), 0)
    let period = side ? 23.0 : 30.0
    let duration = period-16
    expect(Shoal.passage(0,side:side) != nil, "Fish visible during passage")
    expect(Shoal.passage(duration,side:side) == nil, "Quiet interval")
    expectEqual(Shoal.passage(period,side:side)?.cycle, 1)
    let water = Forest(size: CGSize(width: 60, height: 60), side: side, t: 0, wake: Wake())
    let later = Forest(size: water.size, side: side, t: 1.0/9.0, wake: Wake())
    for x in 0...300 {
        let a = water.swell(Double(x),45)
        let b = later.swell(Double(x),45)
        expect(abs(a) < 8.0 && abs(a-b) < 0.5, "Small gradual drift")
    }
    for time in stride(from: 0.0, to: 6.5, by: 0.06) {
        var visible = 0
        for i in 0..<9 {
            let b = Upwelling.bubble(i, in:frame, side:side, t:time)
            let next = Upwelling.bubble(i, in:frame, side:side, t:time+0.06)
            expect(frame.contains(b.point) && b.radius < 3.5, "Small bubble inside hover")
            expect(next.point.y < b.point.y || b.alpha < 0.15, "Rises or recycles while faint")
            if b.alpha > 0.5 { visible += 1 }
        }
        expect(visible >= 6, "Sustained stream")
    }
}

// Render two lengths and thicknesses on all three edges and sample the text area.
@MainActor func check(_ c: SkinContext) {
    let skin = KelpForestSkin()
    let view = ZStack { skin.background(c); skin.foreground(c) }
        .frame(width: c.size.width, height: c.size.height)
    let renderer = ImageRenderer(content: view)
    guard let cg = renderer.cgImage else {
        expect(false, "Rendered image")
        return
    }
    let pixels = NSBitmapImageRep(cgImage: cg)
    var ratios: [Double] = []
    for tile in c.tiles {
        let hover = Upwelling.outline(tile)
        expect(hover.width > tile.width*0.94 && hover.height > tile.height*0.94, "Full frame hover")
        let inner = tile.insetBy(dx: min(tile.width*0.14,8), dy: tile.height*0.24)
        for x in stride(from:Int(inner.minX), to:Int(inner.maxX), by:2) {
            for y in stride(from:Int(inner.minY), to:Int(inner.maxY), by:2) {
                let l = luminance(pixels.colorAt(x:x,y:y)!)
                let ratio = (secondary+0.05)/(l+0.05)
                ratios.append(ratio)
            }
        }
    }
    ratios.sort()
    let low = ratios[ratios.count/100]
    print(c.edge, c.size, "minimum, 1st percentile, median contrast", ratios[0], low, ratios[ratios.count/2])
    expect(ratios[0] >= 4.5, "Text area contrast")
}

MainActor.assumeIsolated {
    for count in [2, 15] {
        let u = count == 2 ? 36.0 : 66.0
        let len = Double(count) * u
        let side = (0..<count).map { CGRect(x: 3, y: u*Double($0)+3, width:u-6, height:u-6) }
        let bottom = (0..<count).map { CGRect(x: u*Double($0)*1.8+3, y: 3, width:1.8*u-6, height:u-6) }
        check(SkinContext(size: CGSize(width: len*1.8,height:u), edge:.bottom,tiles:bottom,hoveredIndex:1,pressedIndex:nil))
        check(SkinContext(size: CGSize(width: u,height:len), edge:.left,tiles:side,hoveredIndex:1,pressedIndex:nil))
        check(SkinContext(size: CGSize(width: u,height:len), edge:.right,tiles:side,hoveredIndex:1,pressedIndex:nil))
    }
}
