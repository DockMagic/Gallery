import DockMagicKit
import SwiftUI

struct IcedGingerbreadSkin: DockSkin {
    let id = "iced-gingerbread"
    let name = "Iced Gingerbread"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.05), text: .white,
                   secondaryText: .white, separator: .white.opacity(0.65))
    }
    func background(_ c: SkinContext) -> some View { Bakery(c: c) }
}

private func bakedColor(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}

private func bead(_ p: CGPoint, _ radius: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: p.x-radius, y: p.y-radius, width: radius*2, height: radius*2))
}

// Local coordinates proceed clockwise, positive depth always points inward.
struct Border {
    var line = Path()
    var dots = Path()
    var pearls = [CGPoint]()
    var counts = [Int]()

    init(_ r: CGRect, corner: CGFloat, pitch: CGFloat, amplitude: CGFloat, wave: Bool = false) {
        let corners = [CGPoint(x:r.minX,y:r.minY), CGPoint(x:r.maxX,y:r.minY),
                       CGPoint(x:r.maxX,y:r.maxY), CGPoint(x:r.minX,y:r.maxY)]
        for i in 0..<4 {
            let a = corners[i], b = corners[(i+1)%4]
            let length = max(0.01, hypot(b.x-a.x,b.y-a.y))
            let dx = (b.x-a.x)/length, dy = (b.y-a.y)/length
            func point(_ u: CGFloat, _ v: CGFloat = 0) -> CGPoint {
                CGPoint(x:a.x+dx*u-dy*v, y:a.y+dy*u+dx*v)
            }
            let n = max(1,Int(((length-2*corner)/pitch).rounded()))
            counts.append(n)
            let step = (length-2*corner)/CGFloat(n)
            if i == 0 { line.move(to: point(corner)) }
            for j in 0..<n {
                let x = corner+CGFloat(j)*step
                if wave {
                    for k in 0..<2 {
                        let u = x+CGFloat(k)*step/2
                        let h = (k == 0 ? -1.0 : 1.0)*amplitude*4/3
                        line.addCurve(to:point(u+step/2),control1:point(u+step/6,h),control2:point(u+step/3,h))
                    }
                } else {
                    let h = -amplitude*4/3
                    line.addCurve(to:point(x+step),control1:point(x+step*0.22,h),control2:point(x+step*0.78,h))
                    dots.addPath(bead(point(x+step/2,0.35),amplitude*0.48))
                }
            }
            line.addQuadCurve(to:point(length,corner),control: b)
            pearls.append(point(length-corner*0.31,corner*0.31))
        }
        line.closeSubpath()
    }
}

private func stroke(_ g: GraphicsContext, _ path: Path, _ color: Color, _ width: CGFloat, _ drop: CGFloat = 0) {
    g.stroke(path.offsetBy(dx:0,dy:drop),with:.color(color),
             style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
}

private func slab(_ g: GraphicsContext, _ size: CGSize, _ c: SkinContext) {
    let r = CGRect(origin:.zero,size:size)
    let edge = Border(r.insetBy(dx:1.45,dy:1.45),corner:6,pitch:14,amplitude:1.05,wave:true).line
    stroke(g,edge,bakedColor(0x54200c),1.1,0.65)
    g.fill(edge,with:.color(bakedColor(0xb15a26)))
    var crumb = g
    crumb.clip(to:edge)
    var seed: UInt64 = 811
    func random() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40)/16777216
    }
    var pores = Path(), crumbs = Path(), cracks = Path()
    let area = Int(r.width*r.height)
    for i in 0..<(area/5) {
        let p = CGPoint(x:random()*r.width,y:random()*r.height)
        let radius = 0.18+random()*0.63
        if c.tiles.contains(where: { $0.contains(p) }) { continue }
        let grain = CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)
        if i%3 == 0 { crumbs.addEllipse(in:grain) } else { pores.addEllipse(in:grain) }
    }
    for _ in 0..<(area/85) {
        let p = CGPoint(x:random()*r.width,y:random()*r.height)
        if c.tiles.contains(where: { $0.insetBy(dx:6,dy:6).contains(p) }) { continue }
        let angle = random()*6.28
        for branch in 0..<3 {
            var q = p
            cracks.move(to:q)
            for _ in 0..<3 {
                let direction = angle+CGFloat(branch)*2.09+random()*1.5
                let d = random()*2.5+0.5
                q.x += cos(direction)*d
                q.y += sin(direction)*d
                cracks.addLine(to:q)
            }
        }
    }
    crumb.fill(pores,with:.color(bakedColor(0x501500).opacity(0.38)))
    crumb.fill(crumbs,with:.color(bakedColor(0xffc16a).opacity(0.5)))
    stroke(crumb,cracks,bakedColor(0xffbd69).opacity(0.45),0.78,0.65)
    stroke(crumb,cracks,bakedColor(0x551703).opacity(0.67),0.65)
    for case let button? in [c.pinButton,c.settingsButton,c.addButton] {
        let center = CGPoint(x:button.midX,y:button.midY)
        crumb.fill(edge,with:.radialGradient(Gradient(colors:[bakedColor(0x401002).opacity(0.72),bakedColor(0x531802).opacity(0.61),.clear]),center:center,startRadius:5,endRadius:21))
    }
    stroke(crumb,edge,bakedColor(0x651e04).opacity(0.48),3,-0.95)
    stroke(crumb,edge,bakedColor(0xffbc61).opacity(0.85),1.6,0.65)
}

private func scaleFor(_ r: CGRect) -> CGFloat {
    min(1.25,min(r.width,r.height)/40)
}

private func plaque(_ g: GraphicsContext, _ r: CGRect, _ pressed: Bool, _ hovered: Bool) {
    let s = scaleFor(r)
    let plate = Path(roundedRect:r.insetBy(dx:-1.52*s,dy:-1.05*s),cornerRadius:6*s)
    stroke(g,plate,bakedColor(0x481100).opacity(0.79),1.9,pressed ? 0 : 0.85)
    let colors = pressed ? [0x461509,0x61240f] : (hovered ? [0x913f1b,0x71270f] : [0x793015,0x5d1f0a])
    g.fill(plate,with:.linearGradient(Gradient(colors:colors.map(bakedColor)),
           startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
    stroke(g,plate,bakedColor(0xe78b40).opacity(0.75),0.8)
    let rim = Border(r.insetBy(dx:1.35*s,dy:2.05*s),corner:4*s,pitch:11.4*s,amplitude:2.14*s)
    stroke(g,rim.line,bakedColor(0x320e03).opacity(0.8),2.15*s,0.65*s)
    stroke(g,rim.line,bakedColor(0xeac39d),1.85*s)
    stroke(g,rim.line,bakedColor(0xfffdf2),1.38*s,-0.22*s)
    g.fill(rim.dots.offsetBy(dx:0,dy:0.5*s),with:.color(bakedColor(0x361104)))
    g.fill(rim.dots,with:.color(.white))
    for p in rim.pearls {
        g.fill(bead(p,2.67*s),with:.color(bakedColor(0xfff2cf)))
        let light = CGPoint(x:p.x-0.68*s,y:p.y-0.86*s)
        g.fill(bead(p,2.12*s),with:.radialGradient(Gradient(colors:[bakedColor(0xff7260),bakedColor(0xf21922),bakedColor(0x940009)]),center:light,startRadius:0,endRadius:2.8*s))
        g.fill(bead(light,0.57*s),with:.color(.white))
    }
}

struct Piping {
    let progress: Double
    let gloss: Double
    init(seconds: Double) {
        progress = min(1,max(0,seconds/1.25))
        gloss = min(1,max(0,(2.15-seconds)/0.9))
    }
}

private struct Bakery: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var entered: Date?
    var body: some View {
        ZStack {
            Canvas { g,size in
                slab(g,size,c)
                for (i,r) in c.tiles.enumerated() where min(r.width,r.height)>0 {
                    plaque(g,r,c.pressedIndex == i,c.hoveredIndex == i)
                }
            }
            DMAnimation(c,fps:10) { t in
                Canvas { g,size in
                    if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                        let seconds = reduced ? 3 : (entered.map { Date().timeIntervalSince($0) } ?? 3)
                        pipe(g,c.tiles[i],Piping(seconds:seconds))
                    }
                    if !reduced { sparkle(g,size,t) }
                }
            }
        }
        .onChange(of:c.hoveredIndex) { _, index in entered = index == nil ? nil : Date() }
    }

    func pipe(_ g: GraphicsContext, _ r: CGRect, _ state: Piping) {
        let s = scaleFor(r)
        guard s>0 else { return }
        let horizontal = c.size.width > c.size.height
        let frame = r.insetBy(dx:horizontal ? min(2.85*s,2.85) : 4.65*s,dy:4.65*s)
        let line = Border(frame,corner:3*s,pitch:11*s,amplitude:0.56*s,wave:true).line
        let p = state.progress == 1 ? line : line.trimmedPath(from:0,to:state.progress)
        var g = g
        if horizontal {
            // Keep even the wet tip outside the leading text inset.
            var mask = Path(r)
            mask.addRect(r.insetBy(dx:3.6,dy:7*s))
            g.clip(to:mask,style:FillStyle(eoFill:true))
        }
        let wet = state.gloss
        stroke(g,p,bakedColor(0x3d1002).opacity(0.83),(2+wet)*s,(0.45+wet*0.55)*s)
        stroke(g,p,bakedColor(0xffedcf),(1.45+wet*0.85)*s)
        if wet>0 {
            stroke(g,p,.white.opacity(wet),1.1*s,-0.5*s)
            if let tip = p.currentPoint, state.progress<1 {
                g.fill(bead(tip,1.75*s),with:.color(.white))
            }
        }
    }

    func sparkle(_ g: GraphicsContext, _ size: CGSize, _ t: Double) {
        let phase = t.truncatingRemainder(dividingBy:7)/2.4
        guard phase>0,phase<1,!c.tiles.isEmpty else { return }
        let cycle = Int(t/7)
        let r = c.tiles[abs(cycle % c.tiles.count)]
        let horizontal = size.width>size.height
        let side = cycle.isMultiple(of:2)
        let shift = (phase-0.5)*11
        let x = horizontal ? r.midX+shift : (side ? r.minX : r.maxX)
        let y = horizontal ? (side ? r.minY : r.maxY) : r.midY-shift
        let strength = sin(.pi*phase)
        var star = Path()
        for k in 0..<8 {
            let a = CGFloat(k)*CGFloat.pi/4
            let d: CGFloat = (k.isMultiple(of:2) ? 3.5 : 0.75)*strength
            let p = CGPoint(x:x+cos(a)*d,y:y+sin(a)*d)
            if k == 0 { star.move(to:p) } else { star.addLine(to:p) }
        }
        star.closeSubpath()
        g.fill(star,with:.color(.white.opacity(0.7*strength)))
    }
}
