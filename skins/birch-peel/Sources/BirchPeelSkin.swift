import DockMagicKit
import SwiftUI

private func pigment(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

struct BirchPeelSkin: DockSkin {
    let id = "birch-peel"
    let name = "Birch Peel"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: pigment(0x262524), secondaryText: pigment(0x514943), separator: pigment(0x706055))
    }
    func background(_ c: SkinContext) -> some View { Grove(c: c) }
}

private struct Grove: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let length = side ? c.size.height : c.size.width
        let depth = side ? c.size.width : c.size.height
        let frames = c.tiles.map { oriented($0,side) }
        let buttons = [c.pinButton,c.addButton,c.settingsButton].compactMap { $0 }.map { oriented($0,side) }
        ZStack(alignment: .topLeading) {
            Canvas { g,_ in
                if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                var bark = g
                trunk(&bark,length,depth,frames,buttons,side)
                for (index,r) in frames.enumerated() {
                    drawSheet(g,r,index,side)
                }
            }
            Group {
                ForEach(frames.indices,id: \.self) { i in
                    let visible = c.dockVisible || c.isPreview
                    let press = visible && c.pressedIndex == i
                    let hot = visible && (press || c.hoveredIndex == i)
                    let amount: CGFloat = hot ? (c.isPreview ? 0.68 : 1) : 0
                    Roll(r: frames[i], index: i, side: side, amount: amount, pressure: press ? 1 : 0)
                        .animation(!visible || reduce || c.isPreview ? nil : .easeInOut(duration: 0.15), value: press)
                        .animation(!visible || reduce || c.isPreview ? nil : .easeInOut(duration: hot ? 0.88 : 0.72), value: amount)
                }
            }
        }
        // A host can request the intrinsic size before proposing a Dock-sized frame.
        .frame(width:c.size.width,height:c.size.height,alignment:.topLeading)
    }
}

private func oriented(_ r: CGRect,_ side: Bool) -> CGRect {
    side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
}

struct Grain {
    var seed: UInt64
    mutating func sample(_ a: CGFloat,_ b: CGFloat) -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return a + (b-a)*CGFloat(seed >> 40)/16777216
    }
}
private typealias P = CGPoint
private func p(_ x: CGFloat,_ y: CGFloat) -> P { P(x:x,y:y) }
private func wash(_ colors:[Int],_ a:P,_ b:P) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors.map(pigment)),startPoint:a,endPoint:b)
}

// Independent tears along all four sides, with short fibres on longer runs.
private func torn(_ r:CGRect,_ amp:CGFloat,_ grain:inout Grain) -> Path {
    var path = Path()
    let points = [p(r.minX,r.minY),p(r.maxX,r.minY),p(r.maxX,r.maxY),p(r.minX,r.maxY),p(r.minX,r.minY)]
    for k in 0..<4 {
        let a = points[k], b = points[k+1]
        let d = max(1,hypot(b.x-a.x,b.y-a.y))
        let u = (b.x-a.x)/d, v = (b.y-a.y)/d
        func at(_ t:CGFloat,_ h:CGFloat) -> P { p(a.x+t*u-h*v,a.y+t*v+h*u) }
        if k == 0 { path.move(to:at(2,0)) } else { path.addQuadCurve(to:at(2,0),control:a) }
        var t:CGFloat = 3
        while t < d-3 {
            let h = amp*grain.sample(-0.55,0.8)
            path.addLine(to:at(t,h))
            path.addLine(to:at(t+0.45,h+grain.sample(-0.45,0.45)))
            t += grain.sample(2,9)
        }
        path.addLine(to:at(d-2,0))
    }
    path.addQuadCurve(to:p(r.minX+2,r.minY),control:points[0])
    path.closeSubpath()
    return path
}

private func lens(_ g:inout GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ length:CGFloat,_ thickness:CGFloat,_ angle:CGFloat,_ ink:Int) {
    var a = g
    a.translateBy(x:x,y:y)
    a.rotate(by:.radians(angle))
    a.scaleBy(x:length,y:thickness)
    var line = Path()
    line.move(to:p(-0.5,0))
    line.addCurve(to:p(0.5,0),control1:p(-0.22,-0.57),control2:p(0.06,-0.75))
    line.addCurve(to:p(-0.5,0),control1:p(0.2,0.48),control2:p(-0.17,0.81))
    a.fill(line,with:.color(pigment(ink)))
}

private func knot(_ g:inout GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ s:CGFloat,_ side:Bool) {
    var a = g
    a.translateBy(x:x,y:y)
    if side { a.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
    a.scaleBy(x:s*(side ? 1.75 : 1),y:s)
    func scar(_ points:[P],_ color:Int) {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        a.fill(path,with:.color(pigment(color)))
    }
    scar([p(-4,-2),p(-1.7,-1.5),p(-1,-2.1),p(0,-1),p(4,-2.5),
          p(2.1,0.6),p(1,0.4),p(0,2.5),p(-2,1.3)],0x986e51)
    scar([p(-4.2,-1),p(-2.4,-0.7),p(-2.7,-1.3),p(-0.2,0),p(3.9,-1.6),
          p(1.3,0.4),p(2,0.6),p(-0.3,1.7),p(-1.7,0.3)],0x352e29)
}

private func trunk(_ g:inout GraphicsContext,_ l:CGFloat,_ d:CGFloat,_ tiles:[CGRect],_ buttons:[CGRect],_ side:Bool) {
    var grain = Grain(seed: 782)
    let outline = torn(CGRect(x:1,y:1,width:max(1,l-2),height:max(1,d-2)),1.35,&grain)
    g.fill(outline,with:wash([0xb8aa99,0xfffffa,0xece8de,0xf5f1e7,0xfffdf8,0xc1b29e],p(0,0),p(0,d)))
    g.clip(to:outline)
    let scale = max(0.8,min(2,d/48))
    for _ in 0..<Int(l*d/25) {
        let x = grain.sample(0,l), y = grain.sample(0,d)
        let box = CGRect(x:x,y:y,width:grain.sample(0.3,2.4),height:grain.sample(3,23))
        g.fill(Path(ellipseIn:box),with:.color(grain.sample(0,1)>0.5 ? .white.opacity(0.37) : .brown.opacity(0.12)))
    }
    // Lenticels stay horizontal in screen space on both orientations.
    func mark(_ x:CGFloat,_ y:CGFloat,_ span:CGFloat) {
        let tilt = grain.sample(-0.11,0.11)
        let tint = grain.sample(0,1)
        let ink = tint < 0.3 ? 0x887767 : (tint < 0.65 ? 0x62564d : 0x393633)
        lens(&g,x,y,span,grain.sample(1.25,2.35)*scale,tilt+(side ? .pi/2 : 0),ink)
    }
    for edge in [CGFloat(0),d] {
        var x:CGFloat = 7
        while x < l {
            let y = grain.sample(2.6,5.7)*scale
            let span = grain.sample(7,21)*scale
            mark(x,abs(edge-y),side ? min(span,9) : span)
            if grain.sample(0,1)>0.42 {
                mark(x+grain.sample(3,9),abs(edge-y-2.3),span*0.55)
            }
            x += grain.sample(side ? 7 : 14,side ? 17 : 33)*scale
        }
    }
    for i in tiles.indices.dropLast() {
        let x = (tiles[i].maxX+tiles[i+1].minX)/2
        var y = grain.sample(6,12)
        while y < d-3 {
            mark(x+grain.sample(-0.7,0.7),y,side ? grain.sample(7,16) : grain.sample(3,6))
            y += grain.sample(8,19)*scale
        }
    }
    if let first = tiles.first, let last = tiles.last {
        knot(&g,first.minX*0.5,d*(side ? 0.24 : 0.52),min(scale*1.3,first.minX/8),side)
        knot(&g,l-5.6*scale,d*0.48,scale*1.12,side)
        if l-last.maxX>38 { knot(&g,last.maxX+5,d*0.72,0.95*scale,side) }
    }
    for r in buttons {
        let box = r.insetBy(dx:0.8,dy:0.8)
        let seat = Path(roundedRect:box,cornerRadius:min(box.width,box.height)*0.41)
        g.fill(seat.offsetBy(dx:0.5,dy:1),with:.color(pigment(0xad8665)))
        g.fill(seat,with:wash([0xead8c1,0xfffefa,0xfaf5ea],p(0,r.minY),p(0,r.maxY)))
    }
}

struct Peel {
    let breadth, reach, diameter, progress: CGFloat
    let outer: CGFloat

    // In trunk coordinates x runs back from the tile end, y across the exposed rim.
    init(_ tile: CGRect, _ margin: CGFloat, _ amount: CGFloat, _ pressure: CGFloat) {
        outer = max(1, tile.minY - 4)
        breadth = max(0, min(8, tile.minY + margin - outer))
        progress = min(1,max(0,amount))
        let travel = min(32, tile.width * 0.61)
        reach = travel * progress * (1 - 0.21 * pressure)
        diameter = min(10, travel * 0.42) * progress * (1 - 0.42 * pressure)
    }

    func crest(_ t:CGFloat) -> CGFloat {
        reach * (1 - 0.15*t*t) + progress * 0.4*sin(t*5)
    }
    func rim(_ t:CGFloat) -> CGFloat {
        progress*(0.45+1.25*pow(abs(2*t-1),4)+0.36*sin(t*13))
    }
    func band(_ first:(CGFloat)->CGFloat,_ last:(CGFloat)->CGFloat) -> Path {
        var path = Path()
        for i in 0...32 {
            let t = CGFloat(i)/32
            let point = p(first(t),breadth*t)
            if i==0 { path.move(to:point) } else { path.addLine(to:point) }
        }
        for i in (0...32).reversed() {
            let t = CGFloat(i)/32
            path.addLine(to:p(last(t),breadth*t))
        }
        path.closeSubpath()
        return path
    }
}

private func drawSheet(_ context: GraphicsContext,_ r:CGRect,_ index:Int,_ side:Bool) {
    var g = context
    g.translateBy(x:r.maxX,y:r.minY)
    g.scaleBy(x:-1,y:1)
    let margin = min(side ? 4.7 : 3.6,r.height*0.094)
    let box = CGRect(x:0.25,y:margin,width:r.width-0.5,height:r.height-2*margin)
    var grain = Grain(seed:UInt64(index+1)*1387)
    let backing = torn(box.insetBy(dx:-0.8,dy:-1.55),1.1,&grain)
    let inner = torn(box.offsetBy(dx:0.6,dy:0.25).insetBy(dx:-0.65,dy:-0.95),1.15,&grain)
    let sheet = torn(box,1.28,&grain)
    let paper = g
    var shade = paper
    shade.addFilter(.shadow(color:pigment(0x412913).opacity(0.46),radius:0.85,x:0.4,y:0.8))
    shade.fill(backing,with:.color(pigment(0xb77a4d)))
    paper.fill(inner,with:.color(pigment(0xf5d3a4)))
    paper.stroke(inner,with:.color(pigment(0xfffaf0)),lineWidth:0.65)
    paper.fill(sheet.offsetBy(dx:0.4,dy:0.75),with:.color(pigment(0x966746).opacity(0.6)))
    paper.fill(sheet,with:wash([0xf5ebdc,0xfffefa,0xfffef9,0xfefdf8,0xf7eddf],p(0,0),p(0,r.height)))
    paper.stroke(sheet,with:.color(.white),lineWidth:0.9)
}

struct Roll: View, Animatable {
    let r:CGRect
    let index:Int
    let side:Bool
    var amount:CGFloat
    var pressure:CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(amount,pressure) }
        set { amount = newValue.first; pressure = newValue.second }
    }
    var body: some View {
        let strip = oriented(CGRect(x:r.minX,y:0,width:r.width,height:r.minY+5),side)
        Canvas { g,_ in
            if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            g.translateBy(x:r.width,y:0)
            g.scaleBy(x:-1,y:1)
            let margin = min(side ? 4.7 : 3.6,r.height*0.094)
            if amount > 0.001 {
                let peel = Peel(r,margin,amount,pressure)
                g.translateBy(x:1,y:peel.outer)
                g.clip(to:Path(CGRect(x:0,y:0,width:r.width-2,height:peel.breadth)))
                lift(&g,peel)
            }
        }
        .frame(width:strip.width,height:strip.height)
        .offset(x:strip.minX,y:strip.minY)
    }

    private func lift(_ g:inout GraphicsContext,_ peel:Peel) {
        let d = peel.diameter, h = peel.breadth
        let flap = peel.band(peel.rim,peel.crest)
        let amber = [0xb45a25,0xe68d49,0xf5b069,0xc66930,0x863d1c]
        g.fill(flap,with:wash(amber,p(0,0),p(peel.reach,0)))
        var fibres = g
        fibres.clip(to:flap)
        var grain = Grain(seed:UInt64(index+1)*1987)
        for i in 0..<9 {
            let t = (CGFloat(i)+grain.sample(0.12,0.86))/9
            let x = peel.crest(t)*grain.sample(0.16,0.56)
            lens(&fibres,x,t*h,grain.sample(4,11)*peel.progress,grain.sample(0.7,1.4),grain.sample(-0.15,0.15),i%3==0 ? 0xffe4b7 : 0xa95729)
        }
        // Shade across the bowed surface, following the curve at every station.
        func at(_ t:CGFloat,_ u:CGFloat) -> CGFloat {
            let cap = min(1,min(t,1-t)*h/max(0.01,d*0.36))
            let round = sqrt(max(0,1-pow(1-cap,2)))
            return peel.crest(t) + d*(u-0.5)*(0.46+0.54*round)
        }
        let roll = peel.band({at($0,0)},{at($0,1)})
        // Taper the cast shadow into the rim before either end of the curl.
        for i in 1...8 {
            let spread = d * CGFloat(i) / 12
            let shade = peel.band(peel.crest, { at($0,1) + spread * sin(.pi * $0) })
            g.fill(shade,with:.color(pigment(0x54280f).opacity(0.095)))
        }
        g.fill(roll,with:.color(pigment(0xffe9ce)))
        let shades = [0xa54e21,0xcd7135,0xe49452,0xf3b777,0xffd7a1,0xffebc7,
                      0xfff7e2,0xfffcf0,0xfff9e9,0xf9e6ca,0xe0b787,0xb87744,0x8e4923]
        for (i,color) in shades.enumerated() {
            let u = CGFloat(i)/CGFloat(shades.count)
            let v = CGFloat(i+1)/CGFloat(shades.count)
            let strip = peel.band({at($0,u)-0.38},{at($0,v)+0.38})
            g.fill(strip,with:.color(pigment(color)))
        }
        // One open return wraps into the darker fold.
        let cap = CGRect(x:peel.crest(1)-d*0.49,y:h-min(h,d*0.42),width:d*0.95,height:min(h*0.95,d*0.4))
        g.fill(Path(ellipseIn:cap),with:wash([0x713617,0xc87538,0xffdfa6],p(cap.minX,0),p(cap.maxX,0)))
        g.stroke(Path(ellipseIn:cap.insetBy(dx:d*0.04,dy:d*0.04)),with:.color(pigment(0xffefd1)),lineWidth:d*0.08)
    }
}
