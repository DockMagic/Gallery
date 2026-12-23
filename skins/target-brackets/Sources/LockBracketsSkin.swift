import DockMagicKit
import SwiftUI

private let amber = Color(red:1, green:0.61, blue:0.13)
private let gold = Color(red:1, green:0.91, blue:0.67)
private func brown(_ v: Double) -> Color {
    Color(red:v, green:v*0.69, blue:v*0.46)
}

struct LockBracketsSkin: DockSkin {
    let id = "lock-brackets"
    let name = "Lock Brackets"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette:.mocha, hover:.clear, pressed:.clear, selected:.clear,
                   text:gold, secondaryText:Color(red:0.94,green:0.77,blue:0.52),
                   separator:amber.opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View { Glass(c:c) }
}

private func cut(_ r:CGRect, _ d:CGFloat) -> Path {
    var p = Path()
    let a = r.minX, b = r.minY, x = r.maxX, y = r.maxY
    p.addLines([CGPoint(x:a+d,y:b), CGPoint(x:x-d,y:b), CGPoint(x:x,y:b+d),
                CGPoint(x:x,y:y-d), CGPoint(x:x-d,y:y), CGPoint(x:a+d,y:y),
                CGPoint(x:a,y:y-d), CGPoint(x:a,y:b+d)])
    p.closeSubpath()
    return p
}

private struct Glass: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side:Bool { c.edge != .bottom }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let r = CGRect(origin:.zero,size:s)
                let edge = cut(r.insetBy(dx:0.6,dy:0.6),side ? 13 : 10)
                g.fill(edge,with:.linearGradient(Gradient(colors:[brown(0.235),brown(0.115),brown(0.068),brown(0.20)]),
                    startPoint:.zero,endPoint:side ? CGPoint(x:s.width,y:0) : CGPoint(x:0,y:s.height)))
                g.stroke(edge,with:.color(amber.opacity(0.48)),lineWidth:1)
                g.clip(to:edge)
                for tile in c.tiles {
                    let face = cut(tile.insetBy(dx:side ? 6 : 2,dy:side ? 4 : 3),7)
                    g.fill(face,with:.linearGradient(Gradient(colors:[brown(0.205),brown(0.113),brown(0.083)]),
                        startPoint:tile.origin,endPoint:CGPoint(x:tile.minX,y:tile.maxY)))
                }
                func seat(_ frame:CGRect?, _ control:SkinControl) {
                    guard let f = frame else { return }
                    let lit = c.hoveredControl == control || c.pressedControl == control
                    let socket = cut(f.insetBy(dx:0.5,dy:0.5),f.width*0.28)
                    g.fill(socket,with:.linearGradient(Gradient(colors:[.black,brown(lit ? 0.46 : 0.25)]),
                         startPoint:f.origin,endPoint:CGPoint(x:f.minX,y:f.maxY)))
                    g.stroke(socket,with:.color(amber.opacity(lit ? 1 : 0.55)),lineWidth:1.3)
                }
                seat(c.pinButton,.pin)
                seat(c.addButton,.add)
                seat(c.settingsButton,.settings)
            }
            let mesh = grid()
            DMAnimation(c,fps:6) { t in
                mesh.fill(amber.opacity(0.31 + 0.085*sin(t*1.7) + 0.035*sin(t*2.8)))
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let over = c.hoveredIndex == i || c.pressedIndex == i
                let r = c.tiles[i]
                Reticle(side:side, progress:over ? (c.isPreview ? 0.68 : 1) : 0,
                        pressed:c.pressedIndex == i, entering:over)
                    .frame(width:r.width+12,height:r.height+12)
                    .position(x:r.midX,y:r.midY)
                    .animation(reduced || c.isPreview ? nil : (over ? .linear(duration:0.82) : .easeOut(duration:0.52)),value:over)
            }
        }.frame(width:c.size.width,height:c.size.height)
    }

    func grid() -> Path {
        var path = Path()
        let occupied = c.tiles.map { $0.insetBy(dx:side ? 5 : 2,dy:3) } + [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap { $0 }
        for y in stride(from:3.0,to:c.size.height-1,by:6) {
            for x in stride(from:3.0,to:c.size.width-1,by:6) {
                let point = CGPoint(x:x,y:y)
                if min(x,c.size.width-x)+min(y,c.size.height-y) < 15 { continue }
                if occupied.contains(where:{ $0.contains(point) }) { continue }
                path.addEllipse(in:CGRect(x:x-1,y:y-1,width:2,height:2))
            }
        }
        return path
    }
}

enum LockTravel {
    static func position(_ t: CGFloat) -> CGFloat {
        if t < 0.54 { return t * 1.25 }
        if t < 0.65 { return 0.675 + (t - 0.54) * (0.475 / 0.11) }
        return 1 + 0.15 * pow(max(0, (0.8 - t) / 0.15), 2)
    }

    static func inset(side: Bool, position: CGFloat) -> CGPoint {
        let travel = position * 5.6
        return CGPoint(x: (side ? -1 : -1.6) + travel,
                       y: (side ? -0.4 : -4.25) + travel)
    }

    static func flash(_ t: CGFloat) -> CGFloat {
        max(0, 1 - abs(t - 0.68) / 0.12)
    }

    // Leave the middle of the shared gutter clear, including during the gold run.
    static func endTick(side: Bool, centre: Bool) -> (start: CGFloat, length: CGFloat) {
        (side ? -1.5 : -3, centre ? 4 : 3)
    }

    static func tickTime(_ index: Int, count: Int) -> CGFloat {
        0.16 + 0.72 * CGFloat(index) / CGFloat(count - 1)
    }
}

private struct Reticle: View, Animatable {
    let side:Bool
    var progress:CGFloat
    let pressed:Bool
    let entering:Bool
    var animatableData:CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { g,s in
            let w = s.width-12, h = s.height-12
            let p = pressed ? 1 : (entering ? LockTravel.position(progress) : progress)
            let light = min(1, p)
            let flash = entering && !pressed ? LockTravel.flash(progress) : 0
            let inset = LockTravel.inset(side: side, position: p)
            let thick: CGFloat = side ? 5 : 4
            let arm = min(w * 0.32 - max(0, inset.x), side ? 15 : (w < 82 ? 11 : 14))
            let leg = min(h * 0.32 - max(0, inset.y), side ? 15 : 12 - 2.5 * light)
            for sx:CGFloat in [-1,1] {
                for sy:CGFloat in [-1,1] {
                    var b = g
                    b.translateBy(x:sx > 0 ? 6 : w+6,y:sy > 0 ? 6 : h+6)
                    b.scaleBy(x:sx,y:sy)
                    b.translateBy(x:inset.x,y:inset.y)
                    let d = thick
                    let upright = d
                    var jaw = Path()
                    jaw.addLines([CGPoint(x:0,y:leg),CGPoint(x:0,y:d*0.7),CGPoint(x:d*0.7,y:0),
                                  CGPoint(x:arm,y:0),CGPoint(x:arm-d*0.58,y:d),CGPoint(x:upright,y:d),
                                  CGPoint(x:upright,y:leg-d*0.58)])
                    jaw.closeSubpath()
                    b.stroke(jaw,with:.color(.black.opacity(0.92)),style:StrokeStyle(lineWidth:2,lineJoin:.round))
                    if p > 0 {
                        b.stroke(jaw,with:.color(amber.opacity(0.38*light + 0.52*flash)),style:StrokeStyle(lineWidth:2 + 2*flash,lineJoin:.round))
                    }
                    b.fill(jaw,with:.linearGradient(Gradient(colors:[pressed ? .white : gold,amber,Color(red:0.71,green:0.30,blue:0.025)]),
                         startPoint:.zero,endPoint:CGPoint(x:d*1.5,y:d*1.5)))
                    b.fill(jaw,with:.color((pressed ? Color.white : gold).opacity(light*(pressed ? 0.94 : 0.66))))
                    b.fill(jaw,with:.color(.white.opacity(flash)))
                    b.stroke(jaw,with:.color(gold.opacity(0.65)),lineWidth:0.7)
                }
                // Opposite edges count together.
                for vertical in [false, true] {
                    let span = vertical ? h : w
                    let count = span > 140 ? 7 : (span > 85 ? 5 : 3)
                    let narrow = vertical != side
                    for i in 0..<count {
                        let offset = CGFloat(i - count/2)
                        let a = span/2 + offset * (count == 3 ? 5 : 7)
                        let time = LockTravel.tickTime(i, count: count)
                        let lit = entering && progress >= time
                        let head = lit && progress < time + 0.105
                        let end = LockTravel.endTick(side: side, centre: offset == 0)
                        let run = narrow ? end.length : (offset == 0 ? 7.5 : 5)
                        let start = narrow ? end.start : (side ? -1.5 : -4.5)
                        let edge = vertical ? w : h
                        let base = sx > 0 ? start : edge - start
                        var mark = Path()
                        if vertical {
                            mark.move(to:CGPoint(x:6+base,y:6+a))
                            mark.addLine(to:CGPoint(x:6+base+sx*run,y:6+a))
                        } else {
                            mark.move(to:CGPoint(x:6+a,y:6+base))
                            mark.addLine(to:CGPoint(x:6+a,y:6+base+sx*run))
                        }
                        if head {
                            g.stroke(mark,with:.color(amber.opacity(0.55)),lineWidth:4)
                        }
                        let ink = head ? Color.white : (lit ? gold : amber.opacity(0.52))
                        g.stroke(mark,with:.color(ink),lineWidth:lit ? 2.3 : 1.65)
                    }
                }
            }
        }
    }
}
