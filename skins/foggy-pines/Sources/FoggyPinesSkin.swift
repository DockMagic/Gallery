import DockMagicKit
import SwiftUI

struct FoggyPinesSkin: DockSkin {
    let id = "foggy-pines"
    let name = "Foggy Pines"
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear,
                   selected: PineScene.ink.opacity(0.045), text: PineScene.ink,
                   secondaryText: Color(red: 0.09, green: 0.22, blue: 0.19),
                   separator: PineScene.ink.opacity(0.32))
    }
    func background(_ c: SkinContext) -> some View { PineScene(c: c) }
}

struct PineScene: View {
    let c: SkinContext
    static let ink = Color(red: 0.025, green: 0.15, blue: 0.13)
    static let mist = Color(red: 0.97, green: 0.987, blue: 0.98)
    var side: Bool { c.edge != .bottom }
    var unit: CGFloat { max(1, side ? c.size.width : c.size.height) }
    var bounds: CGRect { CGRect(origin: .zero, size: c.size) }
    var focus: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }
    var clearing: Path {
        guard let f = focus else { return Path() }
        return Path(roundedRect: f.insetBy(dx: -1, dy: -1), cornerRadius: min(unit * 0.18, min(f.width,f.height)*0.24))
    }
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(white: 0.98), Color(red: 0.82, green: 0.88, blue: 0.88)], startPoint: .top, endPoint: .bottom)
            woods(0)
            woods(1)
            fog(0)
            woods(2)
            fog(1)
            woods(3)
            Canvas { g, _ in
                var veil = Path(bounds)
                veil.addPath(clearing)
                g.fill(veil, with: .color(Self.mist.opacity(0.23)), style: FillStyle(eoFill: true))
                for rect in c.occupied {
                    let p = Path(roundedRect: rect.insetBy(dx: -0.5, dy: -0.5), cornerRadius: min(unit*0.15, rect.width*0.22))
                    g.fill(p, with: .color(Self.mist.opacity(rect == focus ? 0.46 : 0.55)))
                }
                if focus != nil {
                    let down = c.pressedIndex != nil || c.pressedControl != nil
                    g.stroke(clearing, with: .color(Self.ink.opacity(down ? 0.84 : 0.54)), lineWidth: down ? 2 : 1.3)
                }
                if let perch = Self.perch(bounds, c.occupied + [c.separator].compactMap { $0 }, unit, side) {
                    birds(&g, perch)
                }
            }
        }.clipped()
    }

    // Each ridge has its own irregular spacing and branch lengths.
    func woods(_ layer: Int) -> some View {
        Canvas { g, size in
            let u = unit
            var seed = UInt64(875 + layer*71)
            func random() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1
                return CGFloat(seed >> 40) / 16777216
            }
            let tone = [0xC6D6D6,0x9DB9BA,0x689393,0x285753][layer]
            let color = Color(red: Double(tone >> 16)/255, green: Double((tone >> 8)&255)/255, blue: Double(tone&255)/255)
            let step = u * (0.065 + CGFloat(layer)*0.041)
            let count = side ? Int(size.height/(u*0.93))+2 : 1
            for row in 0..<count {
                var trees = Path()
                var west = Path()
                let base = side ? (CGFloat(row)*0.93+0.94)*u : u
                var x = -step
                while x < size.width+step {
                    let wave = sin(x/u*3.4 + CGFloat(layer*4+row*3))
                    let h = u * (0.74 - CGFloat(layer)*0.133 + wave*0.097 + (random()-0.5)*0.25)
                    let y = base-h
                    let width = step*(0.75+random()*0.45)
                    for sign: CGFloat in [1,-1] {
                        var branch = Path()
                        branch.move(to: CGPoint(x:x,y:y))
                        for j in 1...9 {
                            let t = CGFloat(j)/10
                            let w = width * sign * pow(t,0.76) * (0.66+random()*0.55)
                            let b = y+h*t
                            branch.addLine(to: CGPoint(x:x+w*0.72,y:b-h*0.046))
                            branch.addLine(to: CGPoint(x:x+w*0.65,y:b-h*0.018))
                            branch.addLine(to: CGPoint(x:x+w,y:b+h*random()*0.046))
                            branch.addLine(to: CGPoint(x:x+w*0.48,y:b-h*0.006))
                        }
                        branch.addLine(to: CGPoint(x:x+sign*width,y:base+1))
                        branch.addLine(to: CGPoint(x:x-sign*0.35,y:base+1))
                        branch.closeSubpath()
                        if sign > 0 { trees.addPath(branch) } else { west.addPath(branch) }
                    }
                    x += step*(0.58+random()*0.78)
                }
                let end = side && base < size.height ? color.opacity(0) : color
                for part in [trees, west] {
                g.fill(part, with: .linearGradient(Gradient(stops: [
                    .init(color:color,location:0),.init(color:color,location:0.68),.init(color:end,location:1)
                ]), startPoint: CGPoint(x:0,y:base-u), endPoint: CGPoint(x:0,y:base)))
                }
            }
        }
    }

    static func drift(_ t: Double, _ level: Int) -> CGFloat {
        let phase = t / (level == 0 ? 94 : 68)
        return (phase - floor(phase))*2.8
    }
    func fog(_ level: Int) -> some View {
        DMAnimation(c, fps: 6) { t in
            Canvas { g, size in
                let u = unit
                g.clip(to: clearing, options: .inverse)
                let rows = side ? Int(size.height/(0.93*u))+2 : 1
                for row in 0..<rows {
                    let offset = Self.drift(t,level) + CGFloat(row%3)*0.81 + CGFloat(level)*1.2
                    for i in -2...Int(size.width/(2.8*u))+1 {
                        var cloud = g
                        let x = (CGFloat(i)*2.8+offset)*u
                        let y = (CGFloat(row)*0.93+0.55+CGFloat(level)*0.19)*u
                        cloud.translateBy(x:x,y:y)
                        cloud.scaleBy(x:1.85*u,y:0.29*u)
                        cloud.fill(Path(ellipseIn: CGRect(x:-1,y:-1,width:2,height:2)),
                                   with: .radialGradient(Gradient(colors:[Self.mist.opacity(0.94),Self.mist.opacity(0.59),Self.mist.opacity(0)]), center:.zero,startRadius:0,endRadius:1))
                    }
                }
            }
        }
    }

    static func perch(_ bar: CGRect, _ occupied: [CGRect], _ u: CGFloat, _ side: Bool) -> CGRect? {
        for h in stride(from: max(3,min(11,u*0.16)), through: 2.9, by: -0.5) {
            for y in stride(from: 1.5, through: side ? u : u-h, by: 1) {
                for x in stride(from: u*0.24, through: min(bar.width-3.3*h-3, u*1.6), by: 2) {
                    for pos in [x, bar.width-x-3.3*h] {
                    let r = CGRect(x:pos,y:y,width:3.3*h,height:h)
                    if bar.contains(r) && !occupied.contains(where: { $0.intersects(r.insetBy(dx:-1,dy:-1)) }) { return r }
                    }
                }
            }
        }
        return nil
    }
    func birds(_ g: inout GraphicsContext, _ r: CGRect) {
        g.translateBy(x:r.minX,y:r.minY)
        g.scaleBy(x:r.height,y:r.height)
        for i in 0...1 {
            var b = g
            if i == 1 { b.translateBy(x:3.3,y:0.12); b.scaleBy(x:-0.87,y:0.87) }
            var tip = Path()
            tip.move(to: CGPoint(x:0.84,y:0.93))
            for j in 1...5 {
                let d = CGFloat(j)
                let y = 0.94+d*0.45
                tip.addLine(to: CGPoint(x:0.84+d*0.18,y:y))
                tip.addLine(to: CGPoint(x:0.84+d*0.085,y:y-0.1))
            }
            for j in (1...5).reversed() {
                let d = CGFloat(j)
                let y = 0.94+d*0.45
                tip.addLine(to: CGPoint(x:0.84-d*0.085,y:y-0.1))
                tip.addLine(to: CGPoint(x:0.84-d*0.18,y:y))
            }
            tip.closeSubpath()
            b.fill(tip,with:.linearGradient(Gradient(colors:[Self.ink.opacity(0.78),Self.ink.opacity(0)]),startPoint:CGPoint(x:0,y:1),endPoint:CGPoint(x:0,y:3.2)))
            var p = Path()
            p.addEllipse(in:CGRect(x:0.38,y:0.27,width:0.83,height:0.6))
            p.addEllipse(in:CGRect(x:0.87,y:0.04,width:0.45,height:0.48))
            p.move(to:CGPoint(x:1.18,y:0.17))
            p.addLine(to:CGPoint(x:1.54,y:0.31))
            p.addLine(to:CGPoint(x:1.17,y:0.34))
            p.closeSubpath()
            p.move(to:CGPoint(x:0.63,y:0.31))
            p.addLine(to:CGPoint(x:0,y:0.68))
            p.addLine(to:CGPoint(x:0.09,y:0.76))
            p.addLine(to:CGPoint(x:0.75,y:0.62))
            p.closeSubpath()
            p.addRect(CGRect(x:0.8,y:0.8,width:0.09,height:0.2))
            b.fill(p,with:.color(Self.ink))
        }
    }
}
