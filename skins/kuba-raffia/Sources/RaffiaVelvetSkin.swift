import DockMagicKit
import SwiftUI

private func dye(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}
private let ink = dye(0x2c160e)
private let straw = dye(0xf6d799)

struct RaffiaVelvetSkin: DockSkin {
    let id = "raffia-velvet"
    let name = "Raffia Velvet"
    var shell: SkinShell { SkinShell(material:false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover:.clear, pressed:.clear, selected:.clear, text:ink,
                   secondaryText:dye(0x573219), separator:ink)
    }
    func background(_ c: SkinContext) -> some View { Cloth(c:c) }
}

private func thread(_ g: inout GraphicsContext, _ p: Path, _ color: Color, _ width: CGFloat) {
    g.stroke(p, with:.color(color), style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.bevel))
}

private struct Cloth: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack {
            Canvas { g,size in
                var loom = g
                if side {
                    loom.translateBy(x:size.width,y:0)
                    loom.rotate(by:.degrees(90))
                }
                let w = side ? size.height : size.width
                let h = side ? size.width : size.height
                let end: CGFloat = side ? 7 : 8
                loom.fill(Path(CGRect(x:end,y:0,width:w-end-(side ? end : 12),height:h)),with:.color(dye(0xb8662e)))
                // Wrapped selvages and the loose ends of the warp.
                for flip in [false,true] {
                    var edge = loom
                    if flip { edge.translateBy(x:w,y:h); edge.scaleBy(x:-1,y:-1) }
                    let root: CGFloat = flip && !side ? 12 : end
                    for i in 0..<Int(h/5) {
                        let y = CGFloat(i)*5+2.5
                        let k = CGFloat(i)+(flip ? 17 : 0)
                        for f in 0..<5 {
                            let spread = CGFloat(f)-2
                            let x = 0.6 + root*(0.31+0.18*sin(k*43)+0.13*cos(k+spread*9))
                            var fibre = Path()
                            fibre.move(to:CGPoint(x:root+1,y:y+spread*0.64))
                            fibre.addQuadCurve(to:CGPoint(x:x,y:min(h-0.6,max(0.6,y+spread*1.12+1.5*sin(k*7)))),
                                               control:CGPoint(x:root*0.52,y:y+spread*0.38+cos(k)))
                            thread(&edge,fibre,dye(0x783817),1.08)
                            thread(&edge,fibre,dye([0xffdf93,0xd5893e,0xf6b758][(f+i)%3]),0.76)
                        }
                    }
                    var wraps = Path()
                    for i in 0..<Int(w/3) {
                        let x = end+CGFloat(i)*3
                        if x+2 > w-end { break }
                        wraps.move(to:CGPoint(x:x,y:4))
                        wraps.addLine(to:CGPoint(x:x+2,y:1))
                    }
                    thread(&edge,wraps,ink,2.6)
                    thread(&edge,wraps,dye(0xefad54),1.65)
                    thread(&edge,wraps.offsetBy(dx:0,dy:-0.45),dye(0xffda87),0.6)
                }
                // Carry the braid along the hems of the control panel.
                let last = c.tiles.last
                let boundary = (side ? last?.maxY : last?.maxX) ?? end
                for reverse in [false,true] {
                    var rim = loom
                    if reverse { rim.translateBy(x:0,y:h); rim.scaleBy(x:1,y:-1) }
                    var braid = Path()
                    var x = boundary
                    while x+8 < w-end {
                        braid.move(to:CGPoint(x:x,y:2))
                        braid.addLine(to:CGPoint(x:x+4,y:6))
                        braid.addLine(to:CGPoint(x:x+8,y:2))
                        x += 8
                    }
                    thread(&rim,braid,ink,3.8)
                    thread(&rim,braid,dye(0xf7bf65),1.85)
                }
                for r in c.tiles {
                    g.fill(Path(r.insetBy(dx:side ? 0 : -1.4,dy:side ? -0.8 : 0)),with:.color(straw))
                }
                var warp = Path(), weft = Path()
                for i in 1..<Int(w/1.5) {
                    let x = CGFloat(i)*1.5
                    if x < end || x > w-(side ? end : 12) {continue}
                    warp.move(to:CGPoint(x:x,y:0))
                    warp.addLine(to:CGPoint(x:x+0.4,y:h))
                }
                for i in 0..<Int(h/1.65) {
                    let y = CGFloat(i)*1.65
                    weft.move(to:CGPoint(x:end,y:y))
                    weft.addLine(to:CGPoint(x:w-(side ? end : 12),y:y+0.6))
                }
                thread(&loom,warp,ink.opacity(0.095),0.65)
                loom.stroke(weft,with:.color(.white.opacity(0.32)),style:StrokeStyle(lineWidth:0.85,dash:[2.2,1.3]))
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let active = c.hoveredIndex == i
                let down = c.pressedIndex == i
                let live = c.dockVisible && !reduce && !c.isPreview
                let start = side ? c.tiles[i].minY : c.tiles[i].minX
                let finish = side ? c.tiles[i].maxY : c.tiles[i].maxX
                let before = i > 0 ? (side ? c.tiles[i-1].maxY : c.tiles[i-1].maxX) : start-(side ? 0 : 3)
                let after = i+1 < c.tiles.count ? (side ? c.tiles[i+1].minY : c.tiles[i+1].minX) : finish+7
                let left = (before+start)/2
                let right = (after+finish)/2
                let depth = side ? c.size.width : c.size.height
                let height = min(side ? 9.4 : 8.1,depth*0.124)
                let width: CGFloat = side ? 8 : 7
                let l = right-left
                let d = depth-4
                let total = 2*(l+d)
                let sweep: CGFloat = active ? (c.isPreview ? 0.53 : 1) : 0
                let adjacent = c.hoveredIndex == i+1
                let nextSweep: CGFloat = adjacent ? (c.isPreview ? 0.53 : 1) : 0
                let nextEnd = i+1 < c.tiles.count ? (side ? c.tiles[i+1].maxY : c.tiles[i+1].maxX) : right
                let following = i+2 < c.tiles.count ? (side ? c.tiles[i+2].minY : c.tiles[i+2].minX) : nextEnd+7
                let nextLength = (following+nextEnd)/2-right
                let nextTotal = 2*(nextLength+d)
                Group {
                    ForEach(0..<2,id: \.self) { row in
                        Band(side:side, depth:depth, x:left, span:l, h:height, w:width,
                             turn:row*2, seed:7*i+row*29, offset:CGFloat(row)*(l+d), total:total,
                             other:0, sweep:sweep, reverse:0, press:down ? 1 : 0)
                    }
                    Band(side:side, depth:depth, x:right, span:d, h:height, w:width,
                         turn:1, seed:13*i+5, offset:l, total:total, other:nextTotal,
                         sweep:sweep, reverse:nextSweep, press:down || c.pressedIndex == i+1 ? 1 : 0)
                    if i == 0 {
                        Band(side:side, depth:depth, x:left, span:d, h:height, w:width,
                             turn:1, seed:17, offset:0, total:total, other:total,
                             sweep:0, reverse:sweep, press:down ? 1 : 0)
                    }
                }
                .animation(live ? .easeInOut(duration:0.92) : nil,value:active)
                .animation(live ? .easeInOut(duration:0.92) : nil,value:adjacent)
                .animation(live ? .easeOut(duration:0.16) : nil,value:c.pressedIndex)
                .transaction { if !live { $0.disablesAnimations = true } }
            }
            Canvas { g,_ in
                for (r,kind) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    guard let r else {continue}
                    let seat = Path(roundedRect:r.insetBy(dx:-0.6,dy:-0.6),cornerRadius: min(r.width,r.height)*0.36)
                    thread(&g,seat,ink,2.8)
                    thread(&g,seat,dye(0xf2b65e),1.5)
                    g.fill(seat,with:.color(c.pressedControl == kind ? dye(0xeba64c) : c.hoveredControl == kind ? dye(0xffefbc) : straw))
                }
            }
        }
    }
}

// A cross seam belongs to both neighbours. Measure the brush clockwise
// from either tile so the reverse trip never needs a second layer.
private struct Band: View, Animatable {
    let side: Bool
    let depth, x, span, h, w: CGFloat
    let turn, seed: Int
    let offset, total, other: CGFloat
    var sweep, reverse, press: CGFloat
    var animatableData: AnimatablePair<AnimatablePair<CGFloat,CGFloat>,CGFloat> {
        get { .init(.init(sweep,reverse),press) }
        set { sweep = newValue.first.first; reverse = newValue.first.second; press = newValue.second }
    }

    func nap(_ u: CGFloat) -> CGFloat {
        func level(_ q: CGFloat) -> CGFloat {
            let t = min(1,max(0,q/0.21))
            return t*t*(3-2*t)
        }
        let a = level(1.21*sweep-(offset+u)/total)
        return other > 0 ? max(a,level(1.21*reverse-(1-u/other))) : a
    }

    func pigment(_ t: CGFloat, _ light: Bool) -> Color {
        let s = (1-0.34*press)/255
        let r: CGFloat = light ? 239+11*t : 51+157*t
        let g: CGFloat = light ? 174+29*t : 23+117*t
        let b: CGFloat = light ? 81+34*t : 13+57*t
        return Color(red:r*s,green:g*s,blue:b*s)
    }

    var body: some View {
        let pad: CGFloat = w/2 + 2
        let start = x-pad
        let extent = (turn == 1 ? 0 : span)+2*pad
        Canvas { g,size in
            guard span > 2*h else {return}
            if side {
                g.translateBy(x:size.width,y:0)
                g.rotate(by:.degrees(90))
            }
            g.translateBy(x:pad,y:2)
            let cross = turn == 1
            let b = cross ? w : h
            if cross { g.translateBy(x:w/2,y:0); g.rotate(by:.degrees(90)) }
            if turn == 2 { g.translateBy(x:span,y:depth-4); g.scaleBy(x:-1,y:-1) }
            var shape = Path()
            if cross {
                shape.addLines([CGPoint(x:0,y:b/2),CGPoint(x:h,y:0),CGPoint(x:span-h,y:0),
                                CGPoint(x:span,y:b/2),CGPoint(x:span-h,y:b),CGPoint(x:h,y:b)])
            } else {
                shape.addLines([.zero,CGPoint(x:span,y:0),CGPoint(x:span-w/2,y:b),CGPoint(x:w/2,y:b)])
            }
            shape.closeSubpath()
            for n in 1...3 {
                thread(&g,shape,ink.opacity(0.14),CGFloat(n)*1.22)
            }
            var a = g
            a.clip(to:shape)
            func shade(_ light: Bool) -> GraphicsContext.Shading {
                let count = max(2,Int(span/5))
                let stops = (0...count).map { i -> Gradient.Stop in
                    let t = CGFloat(i)/CGFloat(count)
                    return .init(color:pigment(nap(t*span),light),location:t)
                }
                return .linearGradient(Gradient(stops:stops),startPoint:.zero,endPoint:CGPoint(x:span,y:0))
            }
            a.fill(shape,with:shade(false))
            let margin = cross ? h : w*0.5
            let count = max(1,Int(((span-2*margin)/(b*2.8)).rounded()))
            let pitch = (span-2*margin)/CGFloat(count)
            var pattern = Path()
            func run(_ p: [(CGFloat,CGFloat)]) {
                pattern.move(to:CGPoint(x:p[0].0,y:p[0].1))
                for v in p.dropFirst() {pattern.addLine(to:CGPoint(x:v.0,y:v.1))}
            }
            // Fold the binding diagonally into the ends of the shared joint.
            if cross {
                for tip in [CGFloat(0),span] {
                    let u = tip == 0 ? h : -h
                    run([(tip+u*0.86,b*0.16),(tip+u*0.36,b*0.5),(tip+u*0.86,b*0.84)])
                }
            } else {
                run([(0,0),(margin,b*0.54),(margin+2,b*0.54)])
                run([(span,0),(span-margin,b*0.54),(span-margin-2,b*0.54)])
            }
            var previous = margin
            for j in 0..<count {
                let k = CGFloat(seed*31+j*17)
                let end = margin+CGFloat(j+1)*pitch+(j+1 == count ? 0 : pitch*0.12*sin(k))
                let drift = 0.065*cos(k*3.7)
                let tilt = 0.09*sin(k*1.7)
                func stitch(_ points:[(CGFloat,CGFloat)]) {
                    run(points.map { pair in
                        let v = pair.1
                        let u = pair.0+tilt*(v-0.5)
                        return (previous+(end-previous)*u,(v+drift)*b)
                    })
                }
                switch (seed+j+Int(2+2*sin(k*0.29)))%4 {
                case 0:
                    stitch([(0,0.76),(0.36,0.76),(0.36,0.21),(0.14,0.21)])
                    stitch([(1,0.2),(0.61,0.2),(0.61,0.78),(0.83,0.78)])
                case 1:
                    stitch([(0,0.5),(0.2,0.5),(0.2,0.26),(0.36,0.26),(0.36,0.06),(0.62,0.06),(0.62,0.27),(0.79,0.27),(0.79,0.5)])
                    stitch([(0.2,0.5),(0.49,0.99),(0.79,0.5)])
                    stitch([(0.74,0.5),(1,0.5)])
                case 2:
                    stitch([(0,0.8),(0.25,0.2),(0.52,0.8),(0.76,0.2),(1,0.2)])
                    stitch([(0.02,0.18),(0.27,0.8)])
                    stitch([(0.68,0.12),(0.93,0.8)])
                default:
                    stitch([(0,0.2),(0.25,0.2),(0.25,0.8),(0.73,0.8),(0.73,0.18),(1,0.18)])
                    stitch([(0.48,0),(0.48,0.45)])
                }
                previous = end
            }
            let thickness = b*(0.315-0.127*press)
            thread(&a,pattern.offsetBy(dx:0,dy:0.65),ink.opacity(0.62),thickness+0.65)
            a.stroke(pattern,with:shade(true),style:StrokeStyle(lineWidth:thickness,lineCap:.square,lineJoin:.miter,miterLimit:2))
            // Short bunches of cut fibre, their lit tips reversing with the nap.
            var glints = Path(), roots = Path(), fuzz = Path()
            var random = UInt64(seed+53)
            func sample() -> CGFloat {
                random = random &* 1664525 &+ 1013904223
                return CGFloat((random >> 16)&65535)/65536
            }
            for i in 0..<Int(span*1.45) {
                let u = CGFloat(i)/1.45
                let lean = (2*nap(u)-1)*(1.1-0.55*press)
                for _ in 0..<Int(b*0.48) {
                    let y = sample()*b
                    let pt = CGPoint(x:u+sample()*0.5,y:y)
                    if sample() < 0.48 {
                        glints.move(to:pt)
                        glints.addLine(to:CGPoint(x:pt.x+lean,y:y-0.5-sample()))
                    } else {
                        roots.move(to:pt)
                        roots.addLine(to:CGPoint(x:pt.x+lean*0.7,y:y+sample()))
                    }
                }
                if u > margin && u < span-margin {
                    for v in [CGFloat(0),b] {
                        fuzz.move(to:CGPoint(x:u,y:v))
                        fuzz.addLine(to:CGPoint(x:u+lean*0.55,y:v+(v==0 ? -1 : 1)*sample()*1.23))
                    }
                }
            }
            thread(&a,roots,ink.opacity(0.39),0.61)
            thread(&a,glints,dye(0xffce80).opacity(0.31),0.56)
            g.stroke(fuzz,with:shade(false),lineWidth:0.72)
        }
        .frame(width:side ? depth : extent,height:side ? extent : depth)
        .position(x:side ? depth/2 : start+extent/2,y:side ? start+extent/2 : depth/2)
    }
}
