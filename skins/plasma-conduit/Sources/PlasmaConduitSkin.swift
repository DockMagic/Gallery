import DockMagicKit
import SwiftUI

struct PlasmaConduitSkin: DockSkin {
    let id = "plasma-conduit"
    let name = "Plasma Conduit"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .cyan.opacity(0.09), pressed: .cyan.opacity(0.17),
                   selected: .indigo.opacity(0.16), text: .white, secondaryText: Color(white: 0.84),
                   separator: .white.opacity(0.28))
    }
    func background(_ c: SkinContext) -> some View { Reactor(c: c) }
}

enum Flow {
    static func gaps(_ tiles: [CGRect], vertical: Bool) -> [CGFloat] {
        zip(tiles, tiles.dropFirst()).map { a,b in
            vertical ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
        }
    }
    static func offset(_ t: Double) -> Double { (t*5).truncatingRemainder(dividingBy:216)-216 }
    static func wave(_ x: Double, _ t: Double) -> Double {
        0.65*sin(x*0.067-t*0.46) + 0.35*sin(x*0.112+t*0.27)
    }
    static func width(_ depth: CGFloat, vertical: Bool) -> CGFloat {
        min(vertical ? 6.8 : 8.2, depth * 0.17)
    }
    static func arcAlpha(_ progress: Double) -> Double { min(1,max(0,(0.85-progress)*3)) }
    static func charge(_ age: Double) -> Double { min(1,max(0,age/0.55)) }
    static func metal(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
    }
}

struct Reactor: View {
    let c: SkinContext
    @State private var entered: Date?
    @Environment(\.accessibilityReduceMotion) private var reduce
    var vertical: Bool { c.edge != .bottom }
    var length: CGFloat { vertical ? c.size.height : c.size.width }
    var depth: CGFloat { vertical ? c.size.width : c.size.height }
    var tube: CGFloat { Flow.width(depth,vertical:vertical) }
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        vertical ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
    }
    func rim(_ inset: CGFloat) -> Path {
        Path(roundedRect: CGRect(origin:.zero,size:c.size).insetBy(dx:inset,dy:inset), cornerRadius:10-inset)
    }
    var focus: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }
    var body: some View {
        ZStack {
            Canvas { g,_ in
                g.fill(rim(0), with:.color(Flow.metal(0x090e16)))
                for r in c.occupied {
                    let plate = Path(roundedRect:r,cornerRadius:min(7,r.height/4))
                    g.fill(plate,with:.linearGradient(Gradient(colors:[Flow.metal(0x242c36),Flow.metal(0x12171f)]),
                        startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY)))
                    g.stroke(plate,with:.color(.white.opacity(0.13)),lineWidth:0.8)
                }
                g.stroke(rim(tube/2),with:.color(.indigo.opacity(0.19)),lineWidth:tube+3)
            }
            DMAnimation(c,fps: 8) { t in
                Canvas { g,_ in
                    plasma(&g,Double(t))
                    if let r = focus {
                        let age = entered.map { Date().timeIntervalSince($0) } ?? 1
                        highlight(&g,r,reduce ? 1 : Flow.charge(age))
                    }
                }
            }
            Canvas { g,_ in
                // Reflections on the outer lip and a shaded inner glass wall.
                g.stroke(rim(0.45),with:.color(.black.opacity(0.9)),lineWidth:0.9)
                g.stroke(rim(1.55),with:.color(.white.opacity(0.85)),lineWidth:0.95)
                g.stroke(rim(2.45),with:.color(.white.opacity(0.23)),lineWidth:0.85)
                g.stroke(rim(tube-1.45),with:.color(.black.opacity(0.52)),lineWidth:1.9)
                g.stroke(rim(tube-0.95),with:.color(.white.opacity(0.57)),lineWidth:0.65)
                g.stroke(rim(tube-0.2),with:.color(.black),lineWidth:0.65)
                for x in Flow.gaps(c.tiles,vertical:vertical) {
                    let height = tube+2.5
                    for y in [CGFloat.zero,depth-height] {
                        func band(_ center: CGFloat, _ width: CGFloat, _ inset: CGFloat, _ shades: [Int]) {
                            let p = point(center-width/2,y+inset)
                            let q = point(center+width/2,y+height-inset)
                            let shape = Path(roundedRect:CGRect(x:p.x,y:p.y,width:q.x-p.x,height:q.y-p.y),cornerRadius:1.2)
                            let steel = Gradient(colors:shades.map(Flow.metal))
                            g.fill(shape,with:.linearGradient(steel,startPoint:p,endPoint:point(center-width/2,y+height-inset)))
                            g.stroke(shape,with:.color(Flow.metal(0x05090f)),lineWidth:0.85)
                        }
                        band(x,13,1,[0x323f51,0x95acc5,0x384458,0x101927,0x59697d])
                        band(x,8,0,[0x4f6278,0xcad9ea,0xffffff,0xa0b3cb,0x46576b,0x233144,0x9bb2c6])
                        for dx in [-3.1,3.1] {
                            var bevel = Path()
                            bevel.move(to:point(x+dx,y+1))
                            bevel.addLine(to:point(x+dx,y+height-1))
                            g.stroke(bevel,with:.color(.white.opacity(0.6)),lineWidth:0.7)
                        }
                    }
                }
            }
        }.onChange(of:c.hoveredIndex) { _,_ in entered = Date() }
    }

    func plasma(_ g: inout GraphicsContext,_ t: Double) {
        let offset = Flow.offset(t)
        let cycles = Int(ceil(length/216))+1
        let colors = [0x237fff,0x24eaff,0x635aff,0xf125ff,0xff74dc,0x9531ff].map(Flow.metal)
        let spectrum = Gradient(colors:(0...cycles*6).map { colors[$0 % 6] })
        let paint = GraphicsContext.Shading.linearGradient(spectrum,startPoint:point(offset,0),
            endPoint:point(offset+Double(cycles)*216,0))
        g.stroke(rim(tube/2),with:paint,lineWidth:tube)
        for side in [1.0,-1.0] {
            let y = side > 0 ? tube/2 : depth-tube/2
            var strand = Path()
            strand.move(to:point(9,y))
            for x in stride(from:10.0,to:length-9,by:3) {
                let w = Flow.wave(x+side*38,t)*tube*0.18
                strand.addLine(to:point(x,y+w))
            }
            g.stroke(strand,with:.color(.white.opacity(0.67)),lineWidth:tube*0.16)
        }
    }

    func highlight(_ g: inout GraphicsContext,_ r: CGRect,_ progress: Double) {
        let inner = CGRect(origin:.zero,size:c.size).insetBy(dx:tube+0.45,dy:tube+0.45)
        let frame = r.insetBy(dx:0.85,dy:0.85).intersection(inner)
        guard !frame.isEmpty else { return }
        let radius = min(7, min(frame.width,frame.height)/4)
        let ice = Flow.metal(0x68edff)
        let x = vertical ? frame.midY : frame.midX
        let near = c.edge == .left
        let y = near ? frame.minX : (vertical ? frame.maxX : frame.maxY)
        let start = near ? tube/2 : depth-tube/2
        var arc = Path()
        arc.move(to:point(x-8,start))
        arc.addQuadCurve(to:point(x,y),control:point(x-2,y+(near ? -4 : 4)))
        let pulse = sin(progress * .pi)
        arc = arc.trimmedPath(from:0,to:min(1,progress*5))
        var outline = Path()
        let far = near ? frame.maxX : (vertical ? frame.minX : frame.minY)
        let inward: CGFloat = near ? 1 : -1
        let span = (vertical ? frame.height : frame.width)/2
        for sign in [-1.0,1.0] {
            let end = x+sign*span
            var half = Path()
            half.move(to:point(x,y))
            half.addLine(to:point(end-sign*radius,y))
            half.addQuadCurve(to:point(end,y+inward*radius),control:point(end,y))
            half.addLine(to:point(end,far-inward*radius))
            half.addQuadCurve(to:point(end-sign*radius,far),control:point(end,far))
            half.addLine(to:point(x,far))
            outline.addPath(half.trimmedPath(from:0,to:min(1,max(0,(progress-0.15)/0.68))))
        }
        let alpha = Flow.arcAlpha(progress)
        if alpha > 0 {
            g.stroke(arc,with:.color(ice.opacity(alpha*0.8)),lineWidth:1.5+2*pulse)
            g.stroke(arc,with:.color(.white.opacity(alpha)),lineWidth:1)
        }
        g.stroke(outline,with:.color(ice.opacity(0.13+0.12*pulse)),lineWidth:3.6)
        let light = Gradient(colors:[ice,.white,Flow.metal(0xa080ff)])
        g.stroke(outline,with:.linearGradient(light,startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)),
                 lineWidth:1.1+0.65*pulse)
    }
}
