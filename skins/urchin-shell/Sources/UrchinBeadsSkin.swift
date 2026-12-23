import DockMagicKit
import SwiftUI

private func dye(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

struct UrchinBeadsSkin: DockSkin {
    let id = "urchin-beads"
    let name = "Urchin Beads"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: dye(0x8747b6).opacity(0.06), pressed: dye(0x713392).opacity(0.16),
                   selected: dye(0x9152ae).opacity(0.09), text: dye(0x301337),
                   secondaryText: dye(0x573455), separator: dye(0x54345d).opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View {
        let shell = UrchinShell(c)
        return ZStack {
            Canvas { g,_ in shell.draw(&g) }
            if let i = c.pressedIndex ?? c.hoveredIndex, shell.tiles.indices.contains(i) {
                Sprout(c: c, shell: shell, index: i).id(i)
            }
        }
    }
}

struct UrchinShell {
    let side: Bool
    let length, h: CGFloat
    let tiles, controls: [CGRect]
    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        side = vertical
        length = vertical ? c.size.height : c.size.width
        h = vertical ? c.size.width : c.size.height
        func align(_ r: CGRect) -> CGRect {
            vertical ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
        }
        tiles = c.tiles.map(align)
        controls = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }.map(align)
    }
    var unit: CGFloat { h / 48 }
    var outline: Path {
        let cap = min(h*0.40,length*0.42)
        let span = length-2*cap
        let count = max(1,Int((span/(22*unit)).rounded()))
        let step = span/CGFloat(count)
        var p = Path()
        for bottom in [false,true] {
            func point(_ x: CGFloat,_ inset: CGFloat) -> CGPoint {
                CGPoint(x:bottom ? length-x : x,y:bottom ? h-inset : inset)
            }
            func arch(_ t: CGFloat) -> CGFloat {
                (1.65+1.45*pow(2*t-1,2))*unit
            }
            let start = point(cap,arch(0))
            if !bottom { p.move(to:start) }
            for i in 0..<count {
                let x = cap+CGFloat(i)*step
                let t = CGFloat(i+1)/CGFloat(count)
                let y = arch(t-0.5/CGFloat(count))-2.05*unit
                p.addCurve(to:point(x+step,arch(t)),control1:point(x+step*0.23,y),control2:point(x+step*0.77,y))
            }
            p.addQuadCurve(to:point(length,h/2),control:point(length,arch(1)))
            p.addQuadCurve(to:point(length-cap,h-arch(1)),control:point(length,h-arch(1)))
        }
        p.closeSubpath()
        return p
    }
    func prepare(_ g: inout GraphicsContext) {
        if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }

    }

    static func row(_ span: CGFloat, pitch: CGFloat, stagger: Bool) -> [CGFloat] {
        let n = max(1,Int((span/pitch).rounded()))
        return (0..<(stagger ? n : n+1)).map { (CGFloat($0)+(stagger ? 0.5 : 0))*span/CGFloat(n) }
    }

    struct Knob {
        let x,y,d,sign,order: CGFloat
        var end = false
        func vector(unit: CGFloat, amount: CGFloat, sway: CGFloat) -> CGPoint {
            let reach = end ? 5.8*unit : min(y,48*unit-y)-0.9*unit
            let variation = 0.88+0.11*sin(order*107+1.2)
            let outward = sign * amount * reach * variation
            let drift = sway*amount*unit
            return end ? CGPoint(x:outward,y:drift) : CGPoint(x:drift,y:outward)
        }
    }
    static func diameter(_ t: CGFloat, inner: Bool) -> CGFloat {
        2 + (inner ? 4 : 1.3)*pow(max(0,sin(.pi*t)),1.5)
    }

    func rim(_ r: CGRect) -> [Knob] {
        let u = unit
        let pad = min(6*u,r.width*0.2)
        let span = max(0.01,r.width-2*pad)
        var result = [Knob]()
        for sign: CGFloat in [-1,1] {
            for inner in [false,true] {
                for v in Self.row(span,pitch:14*u,stagger:inner) {
                    let t = v/span
                    let size = Self.diameter(t,inner:inner)
                    let x = r.minX+pad+v
                    let rise = pow(2*x/max(1,length)-1,2)
                    let y = (inner ? 7.3+0.2*rise : 5.05+0.55*rise)*u
                    result.append(Knob(x:x,y:sign < 0 ? y : h-y,d:size*u,
                                       sign:sign,order:(sign < 0 ? 0.39*t : 0.5+0.39*(1-t))))
                }
            }
        }
        for sign: CGFloat in [-1,1] {
            let x = sign < 0 ? r.minX+1.3*u : r.maxX-1.3*u
            for v in Self.row(h-21*u,pitch:9*u,stagger:false) {
                let t = v/(h-21*u)
                let order = sign > 0 ? 0.40+0.09*t : 0.90+0.09*(1-t)
                result.append(Knob(x:x,y:v+10.5*u,d:(2+2.6*sin(.pi*t))*u,sign:sign,order:order,end:true))
            }
        }
        return result
    }

    func bead(_ g: inout GraphicsContext,_ x: CGFloat,_ y: CGFloat,_ d: CGFloat,_ mint: Bool) {
        let box = CGRect(x:x-d/2,y:y-d/2,width:d,height:d)
        let base = Path(ellipseIn:box)
        let shadow = dye(mint ? 0x315f58 : 0x51365e)
        for depth: CGFloat in [0.10,0.23] {
            let shade = box.offsetBy(dx:d*0.04,dy:d*depth)
            g.fill(Path(ellipseIn:shade),with:.color(shadow.opacity(0.21)))
        }
        let tones = mint ? [0xc4e2cf,0xa2d2bf,0x6da293] : [0xdbcbe8,0xbba1d1,0x84699e]
        g.fill(base,with:.linearGradient(Gradient(colors:tones.map(dye)),
               startPoint:CGPoint(x:x,y:y-d*0.46),endPoint:CGPoint(x:x,y:y+d*0.48)))
        g.stroke(base,with:.color(dye(0xfff8dc).opacity(0.24)),lineWidth:d*0.12)
        let boss = box.insetBy(dx:d*0.31,dy:d*0.31).offsetBy(dx:0,dy:-d*0.09)
        g.fill(Path(ellipseIn:boss),with:.color(dye(0xfff6dc).opacity(0.70)))
    }

    func crown(_ g: inout GraphicsContext) {
        let u = unit
        let start = (tiles.map(\.maxX).max() ?? max(0,length-54*u))+4*u
        let apex = length-5.4*u
        guard apex > start+9*u else { return }
        var cap = g
        for control in controls { cap.clip(to:Path(control),options:.inverse) }
        for sign: CGFloat in [-1,1] {
            for inner in [false,true] {
                let radius = (inner ? 12.2 : 19.4)*u
                func point(_ t: CGFloat) -> CGPoint {
                    let turn = inner ? 0.40 : 0.59
                    let run = (apex-start)*(inner ? 0.38 : 0.69)
                    if t < turn {
                        return CGPoint(x:start+run*t/turn,y:h/2+sign*radius)
                    }
                    let angle = (t-turn)/(1-turn) * .pi/2
                    let x = start+run+(apex-start-run)*sin(angle)
                    return CGPoint(x:x,y:h/2+sign*radius*cos(angle))
                }
                var line = Path()
                line.move(to:point(0))
                for i in 1...24 { line.addLine(to:point(CGFloat(i)/24)) }
                cap.stroke(line,with:.color(dye(sign < 0 ? 0x80589a : 0x458778).opacity(0.19)),lineWidth:3*u)
                let count = max(4,Int((apex-start)/(6*u)) + (inner ? 0 : 2))
                for i in 0..<count {
                    let t = CGFloat(i)/CGFloat(count)
                    let pt = point(t)
                    let d = (2+(inner ? 2 : 3)*(1-t))*u
                    if hypot(pt.x-apex,pt.y-h/2) < 5*u { continue }
                    let box = CGRect(x:pt.x-d/2,y:pt.y-d/2,width:d,height:d)
                    if !controls.contains(where: { $0.intersects(box) }) {
                        bead(&cap,pt.x,pt.y,d,sign > 0)
                    }
                }
            }
        }
        let disc = CGRect(x:apex-3*u,y:h/2-3*u,width:6*u,height:6*u)
        cap.fill(Path(ellipseIn:disc),with:.color(dye(0x826994)))
        cap.stroke(Path(ellipseIn:disc),with:.color(dye(0xe6dec9)),lineWidth:u)
        cap.fill(Path(ellipseIn:disc.insetBy(dx:1.6*u,dy:1.6*u)),with:.color(dye(0x503c60)))
    }

    func draw(_ g: inout GraphicsContext) {
        guard unit > 0, length > 0 else { return }
        prepare(&g)
        g.clip(to:outline)
        let u = unit
        func wash(_ p: Path,_ colors:[Int],_ low: CGFloat,_ high: CGFloat) {
            g.fill(p,with:.linearGradient(Gradient(colors:colors.map(dye)),startPoint:CGPoint(x:0,y:low),endPoint:CGPoint(x:0,y:high)))
        }
        wash(outline,[0x967dab,0xc9b1df,0xcdb7e1,0xdacbe7,0xbee4d2,0xa2d8c1,0x90cdb8,0x57897e],0,h)
        let relief = Gradient(stops:[
            .init(color:dye(0x433253).opacity(0.35),location:0),
            .init(color:.white.opacity(0.12),location:0.12),
            .init(color:.white.opacity(0.38),location:0.36),
            .init(color:.clear,location:0.72),
            .init(color:dye(0x422f52).opacity(0.31),location:1)])
        g.fill(outline,with:.linearGradient(relief,startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
        // Deterministic mineral grain in two batched fills.
        var seed: UInt32 = 247
        func sample() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed)/CGFloat(UInt32.max)
        }
        for tone in [Color.white,dye(0x443253)] {
            var grain = Path()
            for _ in 0..<Int(length*h/14) {
                grain.addRect(CGRect(x:sample()*length,y:sample()*h,width:0.95,height:0.8))
            }
            g.fill(grain,with:.color(tone.opacity(0.13)))
        }
        crown(&g)
        for r in tiles {
            let face = r.insetBy(dx:2.9*u,dy:6.0*u)
            let p = Path(roundedRect:face,cornerRadius:min(8*u,face.width/4),style:.continuous)
            g.stroke(p,with:.color(dye(0x633d70).opacity(0.26)),lineWidth:2.6*u)
            wash(p,[0xfffef0,0xfffae9,0xfff6e0,0xf4dfc6],face.minY,face.maxY)
            g.stroke(p,with:.color(dye(0xfffdee).opacity(0.48)),lineWidth:0.8*u)
            for b in rim(r) { bead(&g,b.x,b.y,b.d,b.y > h/2) }
        }
        g.stroke(outline,with:.color(.white.opacity(0.52)),lineWidth:0.85*u)
    }
}

struct Sprout: View {
    let c: SkinContext
    let shell: UrchinShell
    let index: Int
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start = Date()
    var body: some View {
        let r = shell.tiles[index]
        let knobs = shell.rim(r)
        let pressed = c.pressedIndex == index
        return DMAnimation(c, fps: 12) { _ in
            let time = Date().timeIntervalSince(start)
            Canvas { g,_ in
                shell.prepare(&g)
                let u = shell.unit
                g.clip(to:Path(CGRect(x:r.minX-6*u,y:0,width:r.width+12*u,height:shell.h)))
                for control in shell.controls {
                    g.clip(to:Path(control),style:FillStyle(),options:.inverse)
                }
                for b in knobs {
                    let phase = time.truncatingRemainder(dividingBy:5.6)-1.6*b.order
                    let amount = Self.extensionAmount(phase,preview:c.isPreview,reduce:reduce,pressed:pressed)
                    if amount <= 0 { continue }
                    let sway = reduce || pressed || c.isPreview ? 0 : sin(phase*3.5)*0.68
                    let tip = b.vector(unit:u,amount:amount,sway:sway)
                    var local = g
                    local.translateBy(x:b.x,y:b.y)
                    let root = CGPoint.zero
                    let width = min(1.75*u,1.05*u+b.d*0.13)*min(1,amount*4)
                    let bend: CGFloat = 0.52*u*CGFloat(amount)*sin(CGFloat(71)*b.order)
                    let mid = CGPoint(x:tip.x*0.55+(b.end ? 0 : bend),y:tip.y*0.55+(b.end ? bend : 0))
                    var needle = Path()
                    needle.move(to:root)
                    needle.addQuadCurve(to:tip,control:mid)
                    let violet = Gradient(colors:[dye(pressed ? 0x4e216a : 0x653184),dye(0x9255c2),dye(0xd3abf5)])
                    local.stroke(needle,with:.linearGradient(violet,startPoint:root,endPoint:tip),
                                 style:StrokeStyle(lineWidth:width,lineCap:.round))
                }
            }
        }
    }
    static func extensionAmount(_ phase: Double,preview: Bool,reduce: Bool,pressed: Bool) -> Double {
        if preview { return 1 }
        if pressed { return 0.58 }
        return reduce ? 1 : growth(phase)
    }
    static func growth(_ t: Double) -> Double {
        let a = min(1,max(0,min(t,3.85-t)/0.75))
        return a*a*(3-2*a)
    }
}
