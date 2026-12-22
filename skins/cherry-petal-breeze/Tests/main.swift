import SwiftUI
import DockMagicKit

func luminance(_ rgb: Int, under overlay: Int? = nil) -> Double {
    func channel(_ offset: Int) -> Double {
        let a = Double((rgb >> offset) & 255) / 255
        let b = Double(((overlay ?? rgb) >> offset) & 255) / 255
        let v = a * 0.865 + b * 0.135
        return v < 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
}

for text in [primaryPlum, secondaryPlum] {
    var worst = Double.infinity
    for surface in [0xffc1cd,0xffbccb,0xfff6e6,0xfffbe8,0xffc6d2,0xffafbd] {
        for overlay: Int? in [nil, 0xe94a78, 0xfa809d, 0xfffaf1, 0xd93364] {
            let ratio = (luminance(surface, under: overlay) + 0.05) / (luminance(text, under: overlay) + 0.05)
            worst = min(worst, ratio)
        }
    }
    print("Minimum sampled contrast for #\(String(text, radix:16)) is \(worst)")
    expect(worst >= 4.5, "Label contrast including a foreground petal")
}

func check(_ c: SkinContext, _ tile: CGRect) {
    let g = Garden(c)
    expect(g.focus == tile, "The hovered tile is the focus")
    let r = g.highlightFrame(tile)
    expect(r.width > tile.width * 0.95 && r.height > tile.height * 0.95, "Frame covers the complete tile")
    expect(g.bounds.contains(r), "Frame stays in bounds")
    expect(g.branchLength * 2 < g.span, "End branches stay apart")
    expect(g.clearance(CGPoint(x:r.midX, y:r.midY)) < 0.14, "Petals fade over labels")
    expect(g.bounces(far:true) != g.bounces(far:false), "Exactly one branch bounces")
    guard let whirl = Whirl(g) else {
        expect(false, "Whirl must fit")
        return
    }
    let distant = CGPoint(x: whirl.center.x + whirl.rx * 2, y: whirl.center.y)
    expect(whirl.curl(distant, time: 1) == distant, "Distant petals keep drifting")
    expect(whirl.curl(whirl.center, time: 1) == whirl.center, "Center is stable")
    let p = whirl.orbit(0, radius: 1)
    let q = whirl.orbit(2 * Double.pi, radius: 1)
    expect(hypot(p.x-q.x, p.y-q.y) < 0.001, "Orbit closes")
    let front = Wind(span:g.span, breadth:g.breadth, unit:g.unit, side:g.side, front:true)
    let back = Wind(span:g.span, breadth:g.breadth, unit:g.unit, side:g.side, front:false)
    expect(front.speed > 2 * back.speed, "Distinct depth speeds")
    expect(front.count <= 14 && back.count <= 24, "Bounded drawing cost")
    for wind in [front, back] {
        var valid = true
        for i in 0..<wind.count {
            for time in [-1.0,0,0.5,10,121,86000,800000000] {
                let a = wind.position(i, time)
                let b = wind.position(i, time + 0.1)
                let across = g.side ? a.x : a.y
                let along = g.side ? a.y : a.x
                var step = (g.side ? b.y : b.x) - along
                if step < 0 { step += g.span + 14*g.unit }
                valid = valid && across >= 0 && across <= g.breadth
                valid = valid && along >= -7*g.unit && along <= g.span + 7*g.unit
                valid = valid && abs(step - wind.speed * 0.1) < 0.001
            }
        }
        expect(valid, "Correct speed, wrap and bounds over long runtimes")
    }
}

for thickness: Double in [28,55,100] {
    for ratio: Double in [2,6,36] {
        let length = thickness * ratio
        let width = min(thickness*3, length*0.6)
        let r = CGRect(x: length*0.2, y: thickness*0.08, width: width, height: thickness*0.84)
        let v = CGRect(x:r.minY, y:r.minX, width:r.height, height:r.width)
        let h = CGSize(width:length, height:thickness)
        let s = CGSize(width:thickness, height:length)
        check(SkinContext(size:h,edge:.bottom,tiles:[r],hoveredIndex:0),r)
        check(SkinContext(size:s,edge:.left,tiles:[v],hoveredIndex:0),v)
        check(SkinContext(size:s,edge:.right,tiles:[v],hoveredIndex:0),v)
    }
}
let idle = Garden(SkinContext(size:CGSize(width:200,height:48),edge:.bottom))
expect(idle.focus == nil && Whirl(idle) == nil, "No hover when idle")
let first = CGRect(x:6,y:4,width:60,height:40)
let last = CGRect(x:130,y:4,width:60,height:40)
let press = Garden(SkinContext(size:idle.size,edge:.bottom,tiles:[first,last],hoveredIndex:0,pressedIndex:1))
expect(press.pressed && press.focus == last && press.bounces(far:true), "Press follows the last tile")
expect(!idle.bounces(far:true) && !idle.bounces(far:false), "Idle branches stay still")
let stale = Garden(SkinContext(size:idle.size,edge:.bottom,tiles:[first],hoveredIndex:1))
expect(stale.focus == nil, "Removing a tile under the pointer is safe")
