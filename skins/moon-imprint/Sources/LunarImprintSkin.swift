import SwiftUI
import DockMagicKit

struct LunarImprintSkin: DockSkin {
    let id = "lunar-imprint"
    let name = "Lunar Imprint"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.062, green: 0.09, blue: 0.13),
                   secondaryText: Color(red: 0.16, green: 0.19, blue: 0.23),
                   separator: gray(0.28))
    }
    func background(_ c: SkinContext) -> some View { Moon(c: c) }
}

private func gray(_ v: Double) -> Color {
    Color(red: v * 0.97, green: v * 0.99, blue: min(1,v * 1.025))
}

struct Soil {
    static func diameter(_ u: Double) -> Double {
        u < 0.91 ? 1+2*u : 3+(u-0.91)*44
    }
    var seed: UInt64
    mutating func sample() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double(seed >> 32) / 4294967296
    }
}

private func grain(_ g: inout GraphicsContext,_ r: CGRect,seed: UInt64,alpha: Double) {
    var rng = Soil(seed:seed)
    for value in [0.22,0.99] {
        var p = Path()
        for i in 0..<Int(r.width*r.height*0.34) {
            if i % 220 == 219 {
                g.fill(p,with:.color(gray(value).opacity(alpha)))
                p = Path()
            }
            let s = 0.32+0.75*rng.sample()
            p.addRect(CGRect(x:r.minX+r.width*rng.sample(),y:r.minY+r.height*rng.sample(),width:s,height:s))
        }
        g.fill(p,with:.color(gray(value).opacity(alpha)))
    }
}

private struct Moon: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        ZStack {
            Canvas { g, size in
                let side = c.edge != .bottom
                let w = side ? size.height : size.width
                let h = side ? size.width : size.height
                if side {
                    g.translateBy(x: c.edge == .left ? size.width : 0, y: 0)
                    g.concatenate(CGAffineTransform(a: 0,b: 1,c: c.edge == .left ? -1 : 1,d: 0,tx: 0,ty: 0))
                }
                let area = CGRect(x: 0,y: 0,width: w,height: h)
                g.clip(to: Path(roundedRect: area, cornerRadius: min(10,h/5)))
                g.fill(Path(area), with: .color(.black))
                var rng = Soil(seed: 516)
                var ground = Path()
                ground.move(to: .zero)
                ground.addLine(to: CGPoint(x: 0,y: h-3))
                var x = 0.0
                while x < w {
                    let next = x + 5 + 13*rng.sample()
                    ground.addQuadCurve(to: CGPoint(x: next,y: h-2.5-2.8*rng.sample()),
                                        control: CGPoint(x: (x+next)/2,y: h-1-5*rng.sample()))
                    x = next
                }
                ground.addLine(to: CGPoint(x: x,y: 0))
                ground.closeSubpath()
                g.clip(to: ground)
                g.fill(Path(area),with: .color(gray(0.76)))
                for _ in 0..<Int(w*h/320) {
                    let p = CGPoint(x:w*rng.sample(),y:h*rng.sample())
                    let radius = 7+22*rng.sample()
                    let tint = gray(rng.sample()<0.5 ? 0.36 : 0.96)
                    g.fill(Path(area.intersection(CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius))),
                           with:.radialGradient(Gradient(colors:[tint.opacity(0.34),tint.opacity(0)]),
                                                center:p,startRadius:0,endRadius:radius))
                }
                for _ in 0..<Int(w*h/47) {
                    let d = Soil.diameter(rng.sample())
                    let r = CGRect(x:rng.sample()*w,y:rng.sample()*h,width:d,height:d*(0.64+0.32*rng.sample()))
                    var hole = Path()
                    for k in 0..<10 {
                        let angle = Double(k)*Double.pi/5
                        let scale = 0.43+0.12*rng.sample()
                        let p = CGPoint(x:r.midX+cos(angle)*d*scale,y:r.midY+sin(angle)*r.height*scale)
                        if k == 0 { hole.move(to:p) } else { hole.addLine(to:p) }
                    }
                    hole.closeSubpath()
                    let lip = min(0.7,d*0.18)
                    let shift = side && c.edge == .left ? -lip : lip
                    g.fill(hole.offsetBy(dx:lip,dy:shift),with:.color(gray(0.9)))
                    g.fill(hole,with:.color(gray(0.42)))
                    let basin = r.insetBy(dx:d*0.13,dy:r.height*0.15)
                        .offsetBy(dx:d*0.1,dy:shift*0.55)
                    g.fill(Path(ellipseIn:basin),with:.color(gray(0.66)))
                }
                grain(&g,area,seed:725,alpha:0.23)
            }
            DMAnimation(c, fps: 1) { t in
                ForEach(c.tiles.indices, id: \.self) { i in
                    let depth = c.pressedIndex == i ? 1.38 : (c.hoveredIndex == i ? (c.isPreview ? 0.62 : 1.0) : 0)
                    PrintView(rect: c.tiles[i].offsetBy(dx:c.edge == .left ? 1.15 : (c.edge == .right ? -1.15 : 0),dy:0), side: c.edge != .bottom, index: i,
                              angle: (c.isPreview || reduced ? 0 : t * .pi / 210), depth: depth, quiet: reduced || depth == 0)
                        .animation(reduced || c.isPreview ? nil : .easeInOut(duration: depth > 1 ? 0.14 : 0.62), value: depth)
                }
            }
            Canvas { g,_ in
                for (i,r) in c.tiles.enumerated() {
                    var dust = g
                    let f = Stamp.floor(r,side:c.edge != .bottom)
                    let border = f.insetBy(dx:-2,dy:-4)
                    dust.clip(to:Path(roundedRect:border,cornerRadius:8))
                    grain(&dust,border,seed:UInt64(810+i),alpha:0.095)
                }
                for (r,hot,down) in [(c.addButton,c.hoveredControl == .add,c.pressedControl == .add),
                                     (c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings),
                                     (c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)] {
                    guard let r else { continue }
                    let d = min(r.width,r.height,19)
                    let seat = CGRect(x: r.midX-d/2,y: r.midY-d/2,width: d,height: d)
                    g.fill(Path(ellipseIn: seat.offsetBy(dx: 0,dy: 1)),with: .color(gray(1)))
                    g.fill(Path(ellipseIn: seat),with: .color(gray(0.31)))
                    g.fill(Path(ellipseIn: seat.insetBy(dx: 0.8,dy: down ? 2 : 1).offsetBy(dx: hot ? -0.6 : 0.5,dy: 0.9)),with: .color(gray(hot ? 0.95 : 0.83)))
                }
            }
        }
    }
}

struct Stamp {
    static func vector(_ a: Double,_ depth: Double) -> CGSize {
        let b = a + 0.79 + depth*1.54
        let l = 4.55 + depth*3.1
        return CGSize(width: cos(b)*l,height: sin(b)*l)
    }
    static func floor(_ r: CGRect, side: Bool) -> CGRect {
        let y = side ? min(19,max(-3.8,(r.height-50)*0.385)) : min(6,r.height*0.1)
        return r.insetBy(dx:side ? 3.8 : 0,dy:y)
    }
    static func sunk(_ r: CGRect,side: Bool,depth: Double) -> CGRect {
        let f = floor(r,side:side)
        let travel = min(1,depth)*min(1.45,max(0.55,(r.height-f.height)*0.3))
        return f.offsetBy(dx:0,dy:travel)
    }
    static let lugPitch = 10.4
    static func pitchCount(_ length: Double) -> Int {
        max(1,Int((length/lugPitch).rounded()))
    }
    static func lugWidth(_ pitch: Double) -> Double {
        min(7,max(3,pitch-3.6))
    }
    static func lift(_ t: Double) -> Double {
        4*t*(1-t)
    }
}

private struct PrintView: View, Animatable {
    let rect: CGRect
    let side: Bool
    let index: Int
    var angle: Double
    var depth: Double
    let quiet: Bool
    var animatableData: Double {
        get { depth }
        set { depth = newValue }
    }
    var body: some View {
        Canvas { g,size in
            let floor = Stamp.sunk(rect,side:side,depth:depth)
            let v = Stamp.vector(angle,depth)
            let radius = min(7,floor.height*0.22)
            let face = Path(roundedRect:floor,cornerRadius:radius)
            let dx = side ? 5.45 : 4
            let dy = side ? min(8.3,4+(rect.height-floor.height)*0.32) : 7.5
            let span = hypot(v.width,v.height)
            let ux = v.width/span
            let uy = v.height/span
            // Nested contours blend the loose bank into the compressed slope.
            for k in (1...8).reversed() {
                let t = Double(k)/8
                let bank = floor.insetBy(dx:-dx*t,dy:-dy*t)
                let contour = Path(roundedRect:bank,cornerRadius:radius+dx*t)
                let h = 0.54+0.26*pow(t,3)
                let d = min(floor.width,floor.height)*0.55
                let p = CGPoint(x:floor.midX-ux*d,y:floor.midY-uy*d)
                let q = CGPoint(x:floor.midX+ux*d,y:floor.midY+uy*d)
                g.fill(contour,with:.linearGradient(Gradient(colors:[gray(h-0.15),gray(h+0.065)]),startPoint:p,endPoint:q))
            }
            var rng = Soil(seed: UInt64(index+18))
            for edge in 0..<4 {
                let horizontal = edge < 2
                let length = max(5,(horizontal ? floor.width : floor.height)-radius*1.45)
                let n = Stamp.pitchCount(length)
                let pitch = Stamp.lugPitch
                let runLength = pitch*Double(n)
                let sign = edge%2 == 0 ? -1.0 : 1.0
                let reach = horizontal ? (side ? max(4,dy-sign*min(1,depth)) : dy-sign*(1+min(1,depth))) : dx
                var layer = g
                layer.translateBy(x: horizontal ? floor.midX : floor.midX+sign*floor.width/2,
                                  y: horizontal ? floor.midY+sign*floor.height/2 : floor.midY)
                if !horizontal { layer.concatenate(CGAffineTransform(a: 0,b: 1,c: 1,d: 0,tx: 0,ty: 0)) }
                layer.scaleBy(x: 1,y: sign)
                let sx = horizontal ? ux : uy
                let sy = sign*(horizontal ? uy : ux)
                // A continuous, broken crest of loose soil outside the cuts.
                var crest = Path()
                let run = length+radius
                let knots = max(3,Int(run/2.8))
                for j in 0...knots {
                    let x = run*(Double(j)/Double(knots)-0.5)
                    let y = reach-0.85+(rng.sample()-0.5)*min(1.8,reach*0.26)
                    let p = CGPoint(x:x,y:y)
                    if j == 0 { crest.move(to:p) } else { crest.addLine(to:p) }
                }
                let stroke = StrokeStyle(lineWidth:min(2.7,reach*0.34),lineCap:.round,lineJoin:.round)
                layer.stroke(crest.offsetBy(dx:0,dy:0.65),with:.color(gray(0.54).opacity(0.62)),style:stroke)
                layer.stroke(crest,with:.color(gray(0.8-0.115*sy)),style:stroke)
                for j in 0..<n {
                    let x = (Double(j)+0.5)*pitch-runLength/2
                    let width = Stamp.lugWidth(pitch)-rng.sample()*0.38
                    let high = max(3.95,reach-0.12-rng.sample()*0.48)
                    let low = max(0,high-4.95)
                    let lean = (x < 0 ? -1.0 : 1.0)*(0.25+0.65*rng.sample())
                    var lug = Path(roundedRect:CGRect(x:x-width/2,y:low,width:width,height:high-low),cornerRadius:0.85)
                    lug = lug.applying(CGAffineTransform(a:1,b:0,c:lean/(high-low),d:1,tx:-lean*0.5-lean*low/(high-low),ty:0))
                    let cast = lug.offsetBy(dx:sx*(1.75+depth),dy:sy*0.64)
                    layer.fill(cast,with:.color(gray(0.29).opacity(0.72)))
                    let a = CGPoint(x:x-sx*3,y:(high+low)/2-sy*3)
                    let b = CGPoint(x:x+sx*3,y:(high+low)/2+sy*3)
                    layer.fill(lug,with:.linearGradient(Gradient(colors:[gray(0.85),gray(0.8),gray(0.69)]),startPoint:a,endPoint:b))
                    for _ in 0..<8 {
                        let u = rng.sample()*2-1
                        let s = 0.45+rng.sample()
                        let y = high+1.5*rng.sample()
                        let crumb = CGRect(x:x+width*0.6*u,y:y-s/2,width:s,height:s*0.76)
                        layer.fill(Path(ellipseIn:crumb),with:.color(gray(0.57+0.33*rng.sample()).opacity(0.67)))
                    }
                }
                if !quiet && depth > 0 && depth < 1 {
                    let lift = Stamp.lift(depth)
                    let tan = Color(red:0.8,green:0.74,blue:0.64)
                    let groups = max(2,n/3)
                    for i in 0..<groups {
                        let x = length*((Double(i)+0.5)/Double(groups)-0.5)*(0.52+depth*0.6)
                        var mist = layer
                        mist.translateBy(x:x,y:reach*(0.23+0.48*lift))
                        mist.scaleBy(x:1,y:reach/19)
                        let tint = tan.opacity(0.94*lift)
                        mist.fill(Path(ellipseIn:CGRect(x:-9,y:-9,width:18,height:18)),
                                  with:.radialGradient(Gradient(colors:[tint,tint.opacity(0)]),center:.zero,startRadius:0,endRadius:9))
                        for _ in 0..<24 {
                            let u = rng.sample()-0.5
                            let px = x+u*(6+depth*13)
                            let py = reach*(0.1+lift*(0.25+0.72*rng.sample()))
                            let s = 0.48+rng.sample()*1.18
                            let speck = CGRect(x:px,y:py,width:s,height:s*0.85)
                            layer.fill(Path(ellipseIn:speck),with:.color((rng.sample()<0.48 ? gray(0.25) : gray(0.94)).opacity(lift*0.88)))
                        }
                    }
                }
            }
            // Only the wall facing away from the light casts into the print.
            for k in (1...5).reversed() {
                let t = 0.62+0.38*Double(k)/5
                let shadow = face.offsetBy(dx:-t*max(-dx,min(dx,v.width)),dy:-t*max(-dy,min(dy,v.height)))
                g.fill(shadow,with:.color(gray(0.22).opacity(0.14)))
            }
            g.fill(face,with:.color(gray(0.82-0.102*depth)))
        }
    }
}
