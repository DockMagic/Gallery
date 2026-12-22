import SwiftUI
import DockMagicKit

private let gold = Color(red: 1, green: 0.72, blue: 0.06)
private let red = Color(red: 0.94, green: 0.16, blue: 0.11)
private let green = Color(red: 0.02, green: 0.69, blue: 0.39)
private let blue = Color(red: 0.09, green: 0.42, blue: 0.96)
private let ink = Color(red: 0.047, green: 0.036, blue: 0.065)
private let cream = Color(red: 1, green: 0.95, blue: 0.8)

struct WovenStripsSkin: DockSkin {
    let id = "woven-strips"
    let name = "Woven Strips"
    var shell: SkinShell { SkinShell(cornerRadius: 4) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: cream.opacity(0.09),
                   selected: gold.opacity(0.08), text: cream,
                   secondaryText: Color(red: 1, green: 0.86, blue: 0.65), separator: cream)
    }
    func background(_ c: SkinContext) -> some View {
        ZStack {
            Canvas { g, size in
                Loom(c).cloth(&g)
            }
            DMAnimation(c, fps: 8) { time in
                Canvas { g, size in
                    Loom(c).motion(&g, time)
                }
            }
        }
    }
}

struct Loom {
    let c: SkinContext
    let side: Bool
    let length, width, hem: CGFloat
    init(_ context: SkinContext) {
        c = context
        side = context.edge != .bottom
        length = side ? context.size.height : context.size.width
        width = side ? context.size.width : context.size.height
        hem = min(24, width * 0.43, length * 0.18)
    }
    static func count(_ span: CGFloat, _ breadth: CGFloat) -> Int {
        max(1, Int((span / max(1, breadth * 1.12)).rounded()))
    }
    static func pass(_ time: Double) -> Double {
        0.5 - 0.5 * cos(time * .pi / 2.6)
    }
    static func drift(_ time: Double, _ bundle: Int) -> Double {
        2.2 * sin(time * 1.25 + Double(bundle) * 0.52)
    }
    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        side ? CGPoint(x:v,y:u) : CGPoint(x:u,y:v)
    }
    func rect(_ u: CGFloat, _ v: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGRect {
        CGRect(origin: point(u,v), size: CGSize(width:side ? b:a, height:side ? a:b))
    }
    func cloth(_ g: inout GraphicsContext) {
        let span = max(1,length - 2*hem)
        let n = Self.count(span,width)
        let step = span / CGFloat(n)
        let bases = [red,green,gold,blue,ink,gold]
        let accents = [gold,ink,red,gold,green,ink]
        g.fill(Path(CGRect(origin:.zero,size:c.size)),with:.color(ink))
        for i in 0..<n {
            let u = hem + CGFloat(i)*step
            let j = i % bases.count
            let box = rect(u,0,step,width)
            g.fill(Path(box),with:.color(bases[j]))
            // Work in screen coordinates so the peaks always point upwards.
            let field = box.insetBy(dx:side ? 0:2,dy:side ? 2:0)
            if i % 2 == 0 {
                for (scale,dye) in [(1.0,ink),(0.78,accents[j]),(0.49,ink),(0.26,j == 4 ? red : blue)] {
                    let x = field.midX, y = field.midY
                    let a = field.width*scale/2, b = field.height*scale/2
                    var p = Path()
                    p.addLines([CGPoint(x:x-a,y:y),CGPoint(x:x,y:y-b),CGPoint(x:x+a,y:y),CGPoint(x:x,y:y+b)])
                    p.closeSubpath()
                    g.fill(p,with:.color(dye))
                }
            } else {
                for k in 0..<3 {
                    var p = Path()
                    for m in 0...4 {
                        let x = field.minX + CGFloat(m)*field.width/4
                        let y = field.minY + field.height*(0.08 + CGFloat(k)*0.27 + (m.isMultiple(of:2) ? 0.30:0))
                        if m == 0 { p.move(to:CGPoint(x:x,y:y)) } else { p.addLine(to:CGPoint(x:x,y:y)) }
                    }
                    g.stroke(p,with:.color(k == 1 ? (j == 3 ? red:gold) : ink),
                             style:StrokeStyle(lineWidth:field.height*0.124,lineJoin:.bevel))
                }
            }
            for x in [u,u+step-2] {
                g.fill(Path(rect(x,0,2,width)),with:.color(ink))
            }
            var seam = Path()
            seam.move(to:point(u,0))
            seam.addLine(to:point(u,width))
            g.stroke(seam,with:.color(cream),style:StrokeStyle(lineWidth:1.3,dash:[3,2]))
        }
        for v in [CGFloat(0),width-4] {
            g.fill(Path(rect(hem,v,span,4)),with:.color(ink))
            for i in 0..<n {
                let u = hem + CGFloat(i)*step
                g.fill(Path(rect(u,v+0.6,step,2.8)),with:.color(accents[i%6]))
                g.fill(Path(rect(u,v+0.6,step*0.33,2.8)),with:.color(bases[i%6]))
            }
        }
        if let divider = c.separator {
            g.fill(Path(divider.insetBy(dx:-2,dy:-2)),with:.color(ink))
        }
        for r in c.occupied {
            let panel = Path(roundedRect:r, cornerRadius:min(6,r.height/5,r.width/5))
            g.fill(panel,with:.color(ink.opacity(0.76)))
            g.stroke(panel,with:.color(ink.opacity(0.82)),lineWidth:1.2)
        }
        var warp = Path(), weft = Path()
        for x in stride(from:hem,to:length-hem,by:2) {
            warp.move(to:point(x,0))
            warp.addLine(to:point(x,width))
        }
        for y in stride(from:CGFloat(1),to:width,by:1.5) {
            weft.move(to:point(hem,y))
            weft.addLine(to:point(length-hem,y))
        }
        g.stroke(warp,with:.color(.black.opacity(0.28)),lineWidth:0.6)
        g.stroke(weft,with:.color(cream.opacity(0.12)),style:StrokeStyle(lineWidth:0.55,dash:[3,1]))
    }

    func motion(_ g: inout GraphicsContext, _ t: Double) {
        let dyes = [gold,red,green,blue,gold,red,green]

        var fringe = g
        // Leave the exposed ends free to swing, with the roots tucked under the plates.
        let obstacles = (c.occupied + [c.separator].compactMap({ $0 })).filter { frame in
            (side ? frame.minY : frame.minX) < hem || (side ? frame.maxY : frame.maxX) > length-hem
        }
        for frame in obstacles {
            fringe.clip(to:Path(roundedRect:frame,cornerRadius:4),style:.init(eoFill:true),options:.inverse)
        }
        for end in 0...1 {
            let sign: CGFloat = end == 0 ? 1 : -1
            let start = end == 0 ? hem : length-hem
            let rim: CGFloat = end == 0 ? 0 : length
            let count = max(2,Int(width / (!side && end == 0 ? 11 : 8)))
            let pitch = width / CGFloat(count)
            for i in 0..<count {
                let v = (CGFloat(i)+0.5)*pitch
                let sway = Self.drift(t,i+end*4)
                let dye = dyes[i%dyes.count]
                let lane = rect(min(start,rim),v-3.8,hem,7.6)
                let depth = obstacles.filter { $0.intersects(lane) }.map { frame in
                    end == 0 ? (side ? frame.minY:frame.minX) : length-(side ? frame.maxY:frame.maxX)
                }.min() ?? hem
                // In narrow margins comb individual strands diagonally along the edge.
                if depth < 12 || (!side && end == 0) {
                    guard depth >= 5 else { continue }
                    let root = max(1.5,v-pitch*0.65)
                    let tip = min(width-1.5,v+pitch*0.65+sway)
                    var strand = Path()
                    strand.move(to:point(rim+sign*(depth-1),root))
                    strand.addQuadCurve(to:point(rim+sign*1.25,tip),
                                        control:point(rim+sign*2.6,v-2+sway))
                    fringe.stroke(strand,with:.color(dye),style:StrokeStyle(lineWidth:2.1,lineCap:.round))
                    continue
                }
                let reach = min(hem,depth)
                let anchor = rim+sign*reach
                var cord = Path()
                cord.move(to:point(anchor,v))
                cord.addQuadCurve(to:point(anchor-sign*reach*0.46,v+sway*0.25),
                                  control:point(anchor-sign*reach*0.3,v-1))
                fringe.stroke(cord,with:.color(dye),style:StrokeStyle(lineWidth:3.6,lineCap:.round))
                for strand in [-1.0,1.0] {
                    let tip = anchor-sign*(reach-1.3-(strand > 0 ? 1.6:0))
                    var p = Path()
                    p.move(to:point(anchor-sign*reach*0.46,v+sway*0.25+strand*0.65))
                    p.addQuadCurve(to:point(tip,v+strand*1.45+sway*0.8),
                                   control:point(anchor-sign*reach*0.8,v+strand+sway*0.5))
                    fringe.stroke(p,with:.color(dye),style:StrokeStyle(lineWidth:1.9,lineCap:.round))
                }
                var tie = Path()
                tie.move(to:point(anchor-sign*reach*0.38,v-1.9))
                tie.addLine(to:point(anchor-sign*reach*0.45,v+1.9))
                fringe.stroke(tie,with:.color(cream),lineWidth:1.35)
            }
        }
        let active = c.pressedIndex ?? c.hoveredIndex
        if let i = active, c.tiles.indices.contains(i) { shuttle(&g,c.tiles[i],t) }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: if let r = c.addButton { shuttle(&g,r,t) }
        case .settings: if let r = c.settingsButton { shuttle(&g,r,t) }
        case .pin: if let r = c.pinButton { shuttle(&g,r,t) }
        default: break
        }
    }

    func shuttle(_ g: inout GraphicsContext, _ r: CGRect, _ t: Double) {
        let border = Path(roundedRect:r,cornerRadius:min(6,r.height/5,r.width/5))
        defer {
            g.stroke(border,with:.color(gold),lineWidth:2.4)
            g.stroke(border,with:.color(cream),style:StrokeStyle(lineWidth:1.4,dash:[4,3]))
        }
        var yarn = g
        yarn.clip(to:border)
        guard min(r.width,r.height) >= 28 else { return }
        yarn.fill(border,with:.color(ink.opacity(0.56)))
        let colors = [gold,green,red,blue,green,gold]
        for (row,dye) in colors.enumerated() {
            let edge = row == 0 || row == colors.count-1
            let y = r.minY + 3.5 + (r.height-7)*CGFloat(row)/5
            let fraction = Self.pass(t + Double(row)*0.18)
            let span = r.width * 0.45
            let x = r.minX + (r.width-span)*fraction
            let line = CGRect(x:r.minX,y:y-1,width:r.width,height:2)
            yarn.fill(Path(line),with:.color(dye.opacity(edge ? 0.45:0.14)))
            var thread = Path()
            thread.move(to:CGPoint(x:x+1,y:y))
            thread.addLine(to:CGPoint(x:x+span-1,y:y))
            yarn.stroke(thread,with:.color(dye.opacity(edge ? 1:(row == 1 || row == 4 ? 0.40:0.61))),
                        style:StrokeStyle(lineWidth:2,lineCap:.round,dash:[8,2]))
        }
    }
}
