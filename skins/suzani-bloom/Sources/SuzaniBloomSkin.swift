import DockMagicKit
import SwiftUI

private let red = Color(red: 0.65, green: 0.015, blue: 0.135)
private let teal = Color(red: 0.01, green: 0.31, blue: 0.31)
private let gold = Color(red: 0.77, green: 0.39, blue: 0.01)
private let ivory = Color(red: 1, green: 0.975, blue: 0.89)
private let brown = Color(red: 0.20, green: 0.09, blue: 0.045)

struct SuzaniBloomSkin: DockSkin {
    let id = "suzani-bloom"
    let name = "Suzani Bloom"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: red.opacity(0.12),
                   selected: gold.opacity(0.13), text: brown,
                   secondaryText: Color(red: 0.31, green: 0.15, blue: 0.08), separator: brown.opacity(0.65))
    }
    func background(_ c: SkinContext) -> some View { Hanging(c: c) }
}

struct Pattern {
    let side: Bool
    let width: CGFloat
    let length: CGFloat
    let flowers: [CGPoint]
    let radius: CGFloat
    func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
        side ? CGPoint(x: across,y: along) : CGPoint(x: along,y: across)
    }
    func axis(_ p: CGPoint) -> CGFloat { side ? p.y : p.x }
    func nearest(_ frame: CGRect) -> Int? {
        let center = side ? frame.midY : frame.midX
        return flowers.indices.min { abs(axis(flowers[$0])-center) < abs(axis(flowers[$1])-center) }
    }
    init(side: Bool, size: CGSize, tiles: [CGRect], controls: [CGRect]) {
        self.side = side
        let w = side ? size.width : size.height
        width = w
        let l = side ? size.height : size.width
        length = l
        func low(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
        func high(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }
        let sorted = tiles.sorted { low($0) < low($1) }
        let pivot = sorted.first.map(low) ?? 0
        let start = controls.filter { high($0) <= pivot }.map(high).max() ?? 0
        let end = controls.filter { low($0) > pivot }.map(low).min() ?? l
        let seams = zip(sorted, sorted.dropFirst()).map { (high($0)+low($1))/2 }
        let gap = zip(sorted, sorted.dropFirst()).map { low($1)-high($0) }.min() ?? 0
        let corner: CGFloat = seams.isEmpty ? 9 : (side ? 14 : 12)
        let r = max(0,min(w*0.405,(end-start-4)/2,max(corner,gap/2-1)))
        radius = r
        var points = [CGPoint]()
        if r >= 7 {
            for x in seams.isEmpty ? [start+r+2] : seams {
                guard x-r >= start+1, x+r <= end-1 else { continue }
                if let last = points.last, x-(side ? last.y : last.x) < 2*r+2 { continue }
                let d = gap >= 2*r+2 ? w/2 : r+0.5
                let across = side && points.count%2 == 1 ? w-d : d
                points.append(side ? CGPoint(x:across,y:x) : CGPoint(x:x,y:across))
            }
        }
        flowers = points
    }
    static func stitches(_ time: Double) -> Int { 3 + Int(9*fill(time)) }
    static func turn(_ time: Double) -> Double { max(0,time)*0.24 }
    static func fill(_ elapsed: Double) -> Double { min(1,max(0,elapsed/3.6)) }
}

// Each link is a loop pulled to a point at the foot of the next loop.
private func chain(_ g: inout GraphicsContext, _ color: Color, _ n: Int,
                   _ thickness: CGFloat, _ sample: (CGFloat)->CGPoint) {
    var loops = Path()
    for i in 0..<n {
        let a = sample(CGFloat(i)/CGFloat(n)), b = sample(CGFloat(i+1)/CGFloat(n))
        let x = b.x-a.x, y = b.y-a.y
        let k = thickness/max(0.01,hypot(x,y))
        let m = CGPoint(x:a.x+x*0.35,y:a.y+y*0.35)
        loops.move(to:a)
        loops.addQuadCurve(to:b,control:CGPoint(x:m.x-y*k,y:m.y+x*k))
        loops.addQuadCurve(to:a,control:CGPoint(x:m.x+y*k,y:m.y-x*k))
    }
    g.stroke(loops,with:.color(color),style:StrokeStyle(lineWidth: max(0.72,thickness*0.36),lineCap:.round,lineJoin:.round))
}

private func blossom(_ ctx: GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ index: Int,
                     turn: Double = 0, stitches: Int = 0) {
    var g = ctx
    g.translateBy(x:p.x,y:p.y)
    g.rotate(by:.radians(turn))
    g.scaleBy(x:r/10,y:r/10)
    let hot = stitches > 0
    let dyes = hot ? [Color(red:1,green:0.12,blue:0.18),Color(red:0,green:0.69,blue:0.62),Color.orange] : [red,teal,gold]
    let dye = dyes[index%3]
    func circle(_ radius: CGFloat) -> Path {
        Path(ellipseIn:CGRect(x:-radius,y:-radius,width:2*radius,height:2*radius))
    }
    g.fill(circle(10),with:.color(hot ? .yellow : ivory))
    g.fill(circle(7.7),with:.color(brown))
    for i in 0..<6 {
        var petal = g
        petal.rotate(by:.degrees(Double(i)*60))
        let lobe = Path(ellipseIn:CGRect(x:-3.25,y:-9.4,width:6.5,height:7.8))
        petal.fill(lobe,with:.color(dye))
        petal.stroke(lobe,with:.color(hot ? red : brown),lineWidth:0.85)
        chain(&petal,ivory,1,2.6) { CGPoint(x:0,y:-3-5*$0) }
        for j in 0..<2 where j*6+i < stitches {
            let sign: CGFloat = j == 0 ? 1 : -1
            chain(&petal,.yellow,1,1.9) { CGPoint(x:sign*(1+1.35*$0),y:-4-3*$0) }
        }
    }
    g.fill(circle(3.3),with:.color(index%3 == 1 ? red : teal))
    g.stroke(circle(3.1),with:.color(ivory),lineWidth:0.85)
    g.fill(circle(1.65),with:.color(hot ? .white : .yellow))
}

// Curl a stem along each free stretch of the hem.
private func vine(_ g: inout GraphicsContext, _ pat: Pattern, _ a: CGFloat, _ b: CGFloat, _ far: Bool) {
    let count = Int((b-a)/36)
    guard count > 0 else { return }
    let step = (b-a)/CGFloat(count)
    for i in 0..<count {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            pat.point(a+step*(CGFloat(i)+x/40),far ? pat.width-y : y)
        }
        chain(&g,teal,6,2.95) { t in at(40*t,3.6+1.65*sin(t*2 * .pi)) }
        for (x,y,d) in [(3.0,5.0,-1.0),(23.0,2.4,1.0)] {
            var leaf = Path()
            leaf.move(to:at(x,y))
            leaf.addQuadCurve(to:at(x+13,y+d*2),control:at(x+7,y+d*7))
            leaf.addQuadCurve(to:at(x,y),control:at(x+5,y-d*4))
            g.fill(leaf,with:.color(teal))
            chain(&g,ivory,2,2.4) { at(x+2+9*$0,y+d*(0.2+1.65*$0)) }
        }
        let bud = at(19,5.1)
        g.fill(Path(ellipseIn:CGRect(x:bud.x-3,y:bud.y-3,width:6,height:6)),with:.color(red))
        chain(&g,.yellow,1,2) { at(18+2*$0,6.6-3*$0) }
    }
}

private struct Turning: View {
    let pattern: Pattern
    let index: Int
    let c: SkinContext
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        DMAnimation(c,fps:10) { _ in
            Canvas { g,_ in
                let time = reduced ? 0 : max(0,Date().timeIntervalSince(start))

                blossom(g,pattern.flowers[index],pattern.radius,index,turn:Pattern.turn(time),
                         stitches: reduced ? 12 : Pattern.stitches(time))
            }
        }
    }
}

private struct Hanging: View {
    let c: SkinContext
    var body: some View {
        let controls = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }
        let pat = Pattern(side:c.edge != .bottom,size:c.size,tiles:c.tiles,controls:controls)
        let hot = c.pressedIndex ?? c.hoveredIndex
        let active = hot.flatMap { pat.nearest(c.tiles[$0]) }
        ZStack {
            ivory
            Canvas { g,size in
                for y in stride(from:0.0,to:size.height,by:2.5) {
                    g.fill(Path(CGRect(x:0,y:y,width:size.width,height:0.6)),with:.color(brown.opacity(0.075)))
                }
                for x in stride(from:0.0,to:size.width,by:2.5) {
                    g.fill(Path(CGRect(x:x,y:0,width:0.55,height:size.height)),with:.color(gold.opacity(0.11)))
                }
                for (i,tile) in c.tiles.enumerated() {
                    let shape = Path(roundedRect:tile,cornerRadius:8)
                    g.fill(shape,with:.color(i==hot ? gold.opacity(0.22) : ivory.opacity(0.4)))
                    if i==hot {
                        g.stroke(shape,with:.color(gold),lineWidth:1)
                    }
                }
                for (button,kind) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    if let button {
                        let on = c.hoveredControl == kind || c.pressedControl == kind
                        let path = Path(roundedRect:button,cornerRadius:6)
                        g.fill(path,with:.color(on ? gold.opacity(0.42) : ivory.opacity(0.7)))
                        if on { g.stroke(path,with:.color(red),lineWidth:1.5) }
                    }
                }
                for far in [false,true] {
                    let border = !pat.side && far
                    var spans = [(CGFloat,CGFloat)]()
                    for f in controls {
                        let margin = far ? pat.width-(pat.side ? f.maxX : f.maxY) : (pat.side ? f.minX : f.minY)
                        if margin < 5.5 { spans.append(pat.side ? (f.minY-1,f.maxY+1) : (f.minX-1,f.maxX+1)) }
                    }
                    for p in pat.flowers {
                        let d = pat.side ? p.x : p.y
                        if (far ? pat.width-d : d) < pat.radius+9 {
                            spans.append((pat.axis(p)-pat.radius,pat.axis(p)+pat.radius))
                        }
                    }
                    var a: CGFloat = 2
                    spans.sort { $0.0 < $1.0 }
                    for (b,end) in spans+[(pat.length-2,pat.length)] {
                        if !border && b-a >= 36 && !controls.contains(where: { f in
                            let margin = far ? pat.width-(pat.side ? f.maxX : f.maxY) : (pat.side ? f.minX : f.minY)
                            return margin < 9 && (pat.side ? f.maxY : f.maxX) > a && (pat.side ? f.minY : f.minX) < b
                        }) {
                            vine(&g,pat,a,b,far)
                        } else if b-a >= 6 {
                            let n = max(1,Int((b-a)/15))
                            chain(&g,red,3*n,2.8) { t in
                                let d = 1.6+2.6*abs(sin(t*CGFloat(n) * .pi))
                                return pat.point(a+t*(b-a),far ? pat.width-d : d)
                            }
                        }
                        a = max(a,end)
                    }
                }
                for far in [false,true] {
                    let clearance = controls.map { f in
                        far ? pat.length-(pat.side ? f.maxY : f.maxX) : (pat.side ? f.minY : f.minX)
                    }.min() ?? pat.length
                    guard clearance >= 5.5 else { continue }
                    let n = max(1,Int(pat.width/16))
                    chain(&g,teal,n*3,2.5) { t in
                        let d = 1.7+2*abs(sin(t*CGFloat(n) * .pi))
                        return pat.point(far ? pat.length-d : d,4+t*(pat.width-8))
                    }
                }
                for i in pat.flowers.indices where i != active {
                    blossom(g,pat.flowers[i],pat.radius,i)
                }
            }
            if let active {
                Turning(pattern:pat,index:active,c:c).id(hot)
            }
        }
    }
}
