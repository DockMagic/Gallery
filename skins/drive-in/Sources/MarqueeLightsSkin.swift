import DockMagicKit
import SwiftUI

struct MarqueeLightsSkin: DockSkin {
    let id = "marquee-lights"
    let name = "Marquee Lights"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9) }
    var colors: SkinColors {
        SkinColors(palette: .rosewood, hover: .clear, pressed: .clear,
                   selected: Color.orange.opacity(0.09), text: Color(red:1,green:0.965,blue:0.85),
                   secondaryText: Color(red:1,green:0.85,blue:0.71), separator: brass)
    }
    func background(_ c: SkinContext) -> some View { Theatre(c:c) }
}

private let brass = Color(red:1, green:0.73, blue:0.31)
private let ivory = Color(red:1,green:0.99,blue:0.8)
private let ruby = Color(red:0.72,green:0.035,blue:0.105)
private let wine = Color(red:0.26,green:0.01,blue:0.055)

struct BorderLights {
    var points = [CGPoint]()
    var trim = Path()

    // Each run has a whole number of scallops. A lamp sits in each cup.
    init(_ rect: CGRect, gap: CGFloat, depth: CGFloat, corner: CGFloat) {
        let k = min(corner, min(rect.width,rect.height)*0.24)
        let vertices = [CGPoint(x:rect.minX,y:rect.minY),CGPoint(x:rect.maxX,y:rect.minY),
                        CGPoint(x:rect.maxX,y:rect.maxY),CGPoint(x:rect.minX,y:rect.maxY)]
        for i in 0..<4 {
            let a = vertices[i], b = vertices[(i+1)%4]
            let len = hypot(b.x-a.x,b.y-a.y)
            guard len > 0 else { continue }
            let dx = (b.x-a.x)/len, dy = (b.y-a.y)/len
            func pt(_ distance:CGFloat,_ inward:CGFloat) -> CGPoint {
                CGPoint(x:a.x+distance*dx-inward*dy,y:a.y+distance*dy+inward*dx)
            }
            let count = max(1,Int(((len-2*k)/gap).rounded()))
            let step = (len-2*k)/CGFloat(count)
            points.append(pt(k*0.33,k*0.33))
            if i == 0 { trim.move(to:pt(k,0)) }
            else { trim.addQuadCurve(to:pt(k,0),control:a) }
            for j in 0..<count {
                let mid = k + (CGFloat(j)+0.5)*step
                points.append(pt(mid,0))
                trim.addQuadCurve(to:pt(k+CGFloat(j+1)*step,0),control:pt(mid,2*depth))
            }
        }
        if !points.isEmpty { trim.addQuadCurve(to:trimStart(rect,k),control:vertices[0]) }
    }
    private func trimStart(_ rect:CGRect,_ k:CGFloat)->CGPoint {
        CGPoint(x:rect.minX+k,y:rect.minY)
    }
    static func intensity(_ index:Int, count:Int, time:Double)->Double {
        let waves = max(1,(Double(count)/10).rounded())
        let phase = Double(index)*waves/Double(count) - time/5
        let light = 0.5 + 0.5*cos(2 * Double.pi * phase)
        return light*light
    }
}

private func disc(_ p:CGPoint,_ radius:CGFloat)->Path {
    Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius))
}

private struct Theatre: View {
    let c: SkinContext
    var body: some View {
        let side = c.edge != .bottom
        let bounds = CGRect(origin:.zero,size:c.size)
        let inset:CGFloat = side ? 2.25 : 3.25
        let radius:CGFloat = side ? 1.65 : 2.15
        let rim = BorderLights(bounds.insetBy(dx:inset,dy:inset),gap:side ? 11 : 14,depth:radius+0.9,corner:6)
        let controls = [c.separator,c.addButton,c.settingsButton,c.pinButton].compactMap{$0}
        let bulbs = rim.points.filter { p in
            !controls.contains { $0.insetBy(dx:-radius-0.5,dy:-radius-0.5).contains(p) }
        }
        ZStack {
            Canvas { g,_ in
                let start = CGPoint(x:bounds.minX,y:bounds.minY)
                let end = side ? CGPoint(x:bounds.width,y:0) : CGPoint(x:0,y:bounds.height)
                g.fill(Path(bounds),with:.linearGradient(Gradient(colors:[ruby,wine,wine,ruby]),startPoint:start,endPoint:end))
                // Tone-on-tone velvet folds run vertically on every edge.
                for x in stride(from:CGFloat(-8),to:bounds.width,by:19) {
                    g.fill(Path(CGRect(x:x,y:0,width:17,height:bounds.height)),
                           with:.linearGradient(Gradient(colors:[.clear,.black.opacity(0.14),.clear]),startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:x+17,y:0)))
                }
                g.stroke(Path(roundedRect:bounds.insetBy(dx:0.6,dy:0.6),cornerRadius:8.4),with:.color(brass),lineWidth:1.2)
                var edge = g
                var mask = Path(bounds)
                for r in controls { mask.addRect(r.insetBy(dx:-0.4,dy:-0.4)) }
                edge.clip(to:mask,style:FillStyle(eoFill:true))
                edge.stroke(rim.trim,with:.color(.black.opacity(0.55)),lineWidth:2.5)
                edge.stroke(rim.trim,with:.color(brass.opacity(0.9)),lineWidth:1.15)
                for r in c.occupied {
                    let plate = Path(roundedRect:r,cornerRadius:min(8,r.height/4))
                    g.fill(plate,with:.color(wine.opacity(0.52)))
                    g.stroke(plate,with:.color(brass.opacity(0.21)),lineWidth:0.8)
                }
                for p in bulbs {
                    g.fill(disc(p,radius+0.55),with:.color(.black.opacity(0.8)))
                    g.fill(disc(p,radius),with:.color(Color(red:1,green:0.58,blue:0.16)))
                }
            }
            DMAnimation(c,fps:6) { t in
                Canvas { g,_ in
                    var groups = Array(repeating:Path(),count:12)
                    for (i,p) in bulbs.enumerated() {
                        let value = BorderLights.intensity(i,count:bulbs.count,time:t)
                        let level = Int((value*11).rounded())
                        groups[level].addPath(disc(p,radius*(0.65+0.35*value)))
                        if level > 2 {
                            g.fill(disc(p,radius*2.7),with:.radialGradient(Gradient(colors:[brass.opacity(0.88*value),.clear]),center:p,startRadius:radius,endRadius:radius*2.7))
                        }
                    }
                    for i in groups.indices {
                        g.fill(groups[i],with:.color(ivory.opacity(0.35+0.65*Double(i)/11)))
                    }
                }
            }
            Canvas { g,_ in
                let index = c.pressedIndex ?? c.hoveredIndex
                if let i = index, c.tiles.indices.contains(i) {
                    let r = c.tiles[i]
                    let frame = BorderLights(r,gap:9,depth:0,corner:7)
                    g.fill(frame.trim,with:.color(ruby.opacity(c.pressedIndex == nil ? 0.32 : 0.55)))
                    g.stroke(frame.trim,with:.color(.orange.opacity(0.42)),lineWidth:4)
                    g.stroke(frame.trim,with:.color(brass),lineWidth:1.3)
                    for p in frame.points {
                        g.fill(disc(p,4.4),with:.radialGradient(Gradient(colors:[.yellow,.orange.opacity(0)]),center:p,startRadius:1,endRadius:4.4))
                        g.fill(disc(p,2.35),with:.color(.orange))
                        g.fill(disc(p,1.85),with:.color(ivory))
                    }
                }
                let control = c.pressedControl ?? c.hoveredControl
                let button = control == .add ? c.addButton : control == .settings ? c.settingsButton : control == .pin ? c.pinButton : nil
                if let r = button {
                    let path = Path(roundedRect:r,cornerRadius:5)
                    g.fill(path,with:.color(ruby.opacity(0.5)))
                    g.stroke(path,with:.color(brass),lineWidth:1.5)
                }
            }
        }
    }
}
