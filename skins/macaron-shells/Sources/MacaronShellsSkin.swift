import DockMagicKit
import SwiftUI

private func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}

struct MacaronShellsSkin: DockSkin {
    let id = "macaron-shells"
    let name = "Macaron Shells"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: ink(0x743728).opacity(0.06),
                   text: ink(0x341d1b), secondaryText: ink(0x573331), separator: ink(0xa67569))
    }
    func background(_ c: SkinContext) -> some View { PastryBar(c: c) }
}

private struct PastryBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        ZStack(alignment: .topLeading) {
            Paper()
            ForEach(c.tiles.indices, id: \.self) { i in
                pastry(c.tiles[i], i, c.hoveredIndex == i, c.pressedIndex == i)
            }
            if let r = c.pinButton { pastry(r, 2, c.hoveredControl == .pin, c.pressedControl == .pin) }
            if let r = c.addButton { pastry(r, c.tiles.count, c.hoveredControl == .add, c.pressedControl == .add) }
            if let r = c.settingsButton { pastry(r, c.tiles.count+1, c.hoveredControl == .settings, c.pressedControl == .settings) }
        }.frame(width: c.size.width, height: c.size.height)
    }
    func pastry(_ frame: CGRect, _ index: Int, _ hover: Bool, _ press: Bool) -> some View {
        let margin = min(1.65, min(frame.width,frame.height)*0.033)
        let r = c.edge == .bottom ? frame : frame.insetBy(dx:margin,dy:margin*0.6)
        let moving = c.dockVisible && !reduce
        let state: CGFloat = press ? -0.55 : hover ? 1 : 0
        return Cookie(index: index, side: c.edge != .bottom, lift: state)
            .animation(moving ? (press ? .easeOut(duration: 0.13) :
                .spring(response: hover ? 0.58 : 0.48, dampingFraction: hover ? 0.85 : 0.59)) : nil, value: state)
            .id(moving)
            .frame(width: r.width+12, height: r.height+12)
            .position(x: r.midX, y: r.midY)
    }
}

private struct Paper: View {
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            let r = min(11, min(w,h)*0.22)
            var p = Path()
            p.move(to: CGPoint(x:r,y:2))
            func edge(_ length: CGFloat, _ dx: CGFloat, _ dy: CGFloat) {
                let n = max(1,Int((length/12).rounded()))
                let step = length/CGFloat(n)
                for _ in 0..<n {
                    let a = p.currentPoint ?? .zero
                    p.addQuadCurve(to: CGPoint(x:a.x+step*dx,y:a.y+step*dy),
                                   control: CGPoint(x:a.x+step*dx/2+3*dy,y:a.y+step*dy/2-3*dx))
                }
            }
            edge(w-2*r,1,0)
            p.addQuadCurve(to: CGPoint(x:w-2,y:r),control: CGPoint(x:w-1,y:1))
            edge(h-2*r,0,1)
            p.addQuadCurve(to: CGPoint(x:w-r,y:h-2),control: CGPoint(x:w-1,y:h-1))
            edge(w-2*r,-1,0)
            p.addQuadCurve(to: CGPoint(x:2,y:h-r),control: CGPoint(x:1,y:h-1))
            edge(h-2*r,0,-1)
            p.addQuadCurve(to: CGPoint(x:r,y:2),control: CGPoint(x:1,y:1))
            p.closeSubpath()
            g.fill(p,with:.color(ink(0xfff5e6)))
            g.clip(to:p)
            var stripes = Path()
            for x in stride(from: -h, through: w, by: 7) {
                stripes.move(to:CGPoint(x:x,y:h))
                stripes.addLine(to:CGPoint(x:x+h,y:0))
            }
            g.stroke(stripes,with:.color(ink(0xeeb9ab).opacity(0.65)),lineWidth:1.1)
            g.stroke(p,with:.color(ink(0xc48271).opacity(0.65)),lineWidth:1.6)
        }
    }
}

struct ShellGeometry {
    let unit, rise, tilt, base, depth, taper, gap, start, width: CGFloat
    init(height h: CGFloat, width w: CGFloat, lift: CGFloat, side: Bool) {
        unit = min(1,min(h,w)/38)
        width = w
        let phase = min(1.04,max(-0.6,lift))
        rise = phase*unit*(side ? 4.25 : 4.8)
        start = (side ? 2.75 : 1.65)*unit
        tilt = sin(.pi*min(1,max(0,phase)))*0.65*unit
        let compact = side ? min(1,max(0,(1.10-h/w)/0.19))
                           : min(1,max(0,(1.55-w/h)/0.30))
        base = h + (side ? 3.65+compact : 3.75)*unit
        let space = side ? min(16,h/unit*0.235+1.8) : min(16,h/unit*0.315+0.25)
        depth = (space + phase*0.95)*unit
        let centre = max(5.9, h/(2*unit) - 14.1)
        taper = compact*max(0,depth-centre*unit)
        gap = max(0,phase)*3.4*unit
    }
    func thickness(_ x: CGFloat) -> CGFloat {
        let end = max(0,1-min(x,width-x)/(5.8*unit))
        let t = abs(x-width/2)/(21*unit)
        return depth + max(0,16*unit-depth)*end*end - taper*max(0,1-t*t)
    }
    // The lower shell stays planted. Only the waist narrows under a gauge.
    func y(_ x: CGFloat, _ layer: CGFloat, upper: Bool = false) -> CGFloat {
        let shell = 5.5*unit
        let waist = thickness(x)-shell
        let opening = gap*min(1,waist/(8*unit))
        return base-shell-(waist-opening)*(layer-5.5)/10.5-(upper ? opening : 0)
    }
}

private struct Cookie: View, Animatable {
    let index: Int
    let side: Bool
    var lift: CGFloat
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }
    static let flavors = [
        [0xe4f5c9,0xc5e69f,0x97c771,0x628b4a],
        [0xffdae0,0xffb6c6,0xee859d,0xb45167],
        [0xeee3ff,0xd7c4fa,0xb09ada,0x8061aa]
    ]
    var body: some View {
        Canvas { g, size in draw(&g, size) }
    }
    func draw(_ g: inout GraphicsContext, _ size: CGSize) {
        g.translateBy(x:6,y:6)
        let w = size.width-12, h = size.height-12
        guard w > 0, h > 0 else { return }
        let m = ShellGeometry(height:h,width:w,lift:lift,side:side)
        let u = m.unit
        let f = Self.flavors[index%3].map(ink)
        var seed = UInt64(index+71)
        func grain() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(seed >> 48)/65536
        }
        // Measure each contour up from the bottom in pastry cross-section points.
        func contour(_ level: CGFloat, inset: CGFloat, upper: Bool = false,
                     noise: CGFloat = 0) -> [CGPoint] {
            let count = max(8,Int(w/(1.25*u)))
            return (0...count).map { i in
                let x = inset*u+(w-2*inset*u)*CGFloat(i)/CGFloat(count)
                let y = m.y(x,level+noise*(grain()-0.5),upper:upper)
                return CGPoint(x:x,y:y)
            }
        }
        func band(_ a: [CGPoint], _ b: [CGPoint]) -> Path {
            var p = Path()
            p.addLines(a)
            for v in b.reversed() { p.addLine(to:v) }
            p.closeSubpath()
            return p
        }
        func line(_ points: [CGPoint], _ color: Color, _ width: CGFloat) {
            var p = Path()
            p.addLines(points)
            g.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:width*u,lineCap:.round,lineJoin:.round))
        }
        let lip = contour(5.5,inset:0.45)
        let lower = contour(8.5,inset:3.4,noise:0.85)
        let upper = contour(13,inset:3.4,upper:true,noise:0.85)
        let cap = contour(16,inset:2.2,upper:true,noise:0.34)
        var bottom = Path()
        bottom.addLines(lip)
        bottom.addQuadCurve(to:CGPoint(x:w-9*u,y:m.base),control:CGPoint(x:w-u,y:m.base))
        bottom.addLine(to:CGPoint(x:9*u,y:m.base))
        bottom.addQuadCurve(to:lip[0],control:CGPoint(x:u,y:m.base))
        bottom.closeSubpath()
        let pastel = Gradient(colors:[f[1],f[1],f[1],f[2]])
        g.fill(bottom,with:.linearGradient(pastel,startPoint:lip[0],endPoint:CGPoint(x:u*0.45,y:m.base)))
        g.stroke(bottom,with:.color(f[3].opacity(0.85)),lineWidth:0.7*u)

        // A convex vanilla ribbon, shaded where it meets each baked edge.
        let gold = ink(0xffe49c), shade = f[2]
        let creamTop = contour(13.6,inset:2.9)
        let creamBase = contour(8,inset:2.9)
        var cream = Path()
        cream.addLines(creamTop)
        let last = creamBase.count-1
        let mid = m.y(2.9*u,10.8)
        cream.addQuadCurve(to:creamBase[last],control:CGPoint(x:w+0.8*u,y:mid))
        for v in creamBase.reversed() { cream.addLine(to:v) }
        cream.addQuadCurve(to:creamTop[0],control:CGPoint(x:-0.8*u,y:mid))
        g.fill(cream,with:.color(gold))
        g.stroke(cream,with:.color(shade.opacity(0.62)),lineWidth:0.6*u)
        line(contour(10.8,inset:2),ink(0xffed9b),1.25)
        for level: CGFloat in [8.5,13] {
            let edge = contour(level,inset:3)
            line(edge,shade.opacity(0.18),1.9)
            line(edge,shade.opacity(0.35),0.85)
        }
        if m.gap > 0 {
            let recess = band(upper,contour(13,inset:3.4))
            g.fill(recess,with:.color(f[2].opacity(0.64)))
            // Small pools at each end of a pulled ribbon, with a narrow centre.
            let n = min(4,max(1,Int(w/(43*u))))
            let pitch = (w-10*u)/CGFloat(n)
            for i in 0..<n {
                let x = 5*u+pitch*(CGFloat(i)+0.47+0.09*sin(CGFloat(i)*4))
                let a = m.y(x,13.6,upper:true), b = m.y(x,11.6)
                let r = min(10*u,pitch*0.26)*(0.85+0.15*cos(CGFloat(i)*3))
                let neck = r*0.24
                let c = (a+b)/2
                var thread = Path()
                thread.move(to:CGPoint(x:x-r,y:a))
                thread.addLine(to:CGPoint(x:x+r,y:a))
                thread.addCurve(to:CGPoint(x:x+neck,y:c),control1:CGPoint(x:x+r,y:a+0.6*u),control2:CGPoint(x:x+neck,y:a))
                thread.addCurve(to:CGPoint(x:x+r,y:b),control1:CGPoint(x:x+neck,y:b),control2:CGPoint(x:x+r,y:b-0.6*u))
                thread.addLine(to:CGPoint(x:x-r,y:b))
                thread.addCurve(to:CGPoint(x:x-neck,y:c),control1:CGPoint(x:x-r,y:b),control2:CGPoint(x:x-neck,y:b))
                thread.addCurve(to:CGPoint(x:x-r,y:a),control1:CGPoint(x:x-neck,y:a),control2:CGPoint(x:x-r,y:a))
                g.fill(thread,with:.color(gold))
            }
        }
        func pied(_ a: [CGPoint], _ b: [CGPoint], level: CGFloat, lifted: Bool) {
            let crust = band(a,b)
            g.fill(crust,with:.color(f[2]))
            var holes = Path(), flecks = Path()
            var x = 3.6*u
            while x < w-3*u {
                let y = m.y(x,level+grain()-0.5,upper:lifted)
                let r = (0.48+grain()*0.82)*u
                let v = min(r*0.82,(m.thickness(x)-5.5*u)*0.085)
                holes.addEllipse(in:CGRect(x:x-r,y:y-v,width:2*r,height:2*v))
                flecks.addEllipse(in:CGRect(x:x-r,y:y-v,width:r*1.3,height:v*0.75))
                x += r+(0.5+grain()*1.4)*u
            }
            g.fill(holes,with:.color(f[3].opacity(0.86)))
            g.fill(flecks,with:.color(f[0].opacity(0.9)))
            line(b,f[3].opacity(0.72),0.55)
        }
        pied(lower,lip,level:7,lifted:false)
        pied(cap,upper,level:14.5,lifted:true)
        let left = m.start-m.rise-m.tilt, right = m.start-m.rise+m.tilt
        let r = 10*u
        var face = Path()
        face.addLines(cap)
        let end = cap[cap.count-1]
        face.addQuadCurve(to:CGPoint(x:w,y:end.y-5*u),control:CGPoint(x:w,y:end.y-u))
        face.addLine(to:CGPoint(x:w,y:right+r))
        face.addQuadCurve(to:CGPoint(x:w-r,y:right),control:CGPoint(x:w,y:right))
        face.addLine(to:CGPoint(x:r,y:left))
        face.addQuadCurve(to:CGPoint(x:0,y:left+r),control:CGPoint(x:0,y:left))
        face.addLine(to:CGPoint(x:0,y:cap[0].y-5*u))
        face.addQuadCurve(to:cap[0],control:CGPoint(x:0,y:cap[0].y-u))
        face.closeSubpath()
        let matte = Gradient(colors:[f[0],f[1],f[1],f[1],f[1]])
        g.fill(face,with:.linearGradient(matte,startPoint:CGPoint(x:0,y:left),endPoint:CGPoint(x:0,y:h)))
        g.stroke(face,with:.color(f[3].opacity(0.62)),lineWidth:0.7*u)
    }
}
