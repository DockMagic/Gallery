import DockMagicKit
import SwiftUI

func dye(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct SoftCowhideSkin: DockSkin {
    let id = "soft-cowhide"
    let name = "Soft Cowhide"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: dye(0x30170e), secondaryText: dye(0x59301d), separator: dye(0x754025))
    }
    func background(_ c: SkinContext) -> some View { Hide(c: c) }
}

struct Fleck {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40)/16777216
    }
}
func pt(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y) }

struct Hide: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let h = side ? c.size.width : c.size.height
        let w = side ? c.size.height : c.size.width
        ZStack(alignment:.topLeading) {
            Pelt(w:w,h:h).equatable()
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = c.tiles[i]
                let a = side ? r.minY : r.minX
                let b = side ? r.height : r.width
                let down = c.pressedIndex == i
                let active = down || c.hoveredIndex == i
                Panel(w:b,h:h,side:side,index:i,origin:a,barWidth:w,
                      brush: active ? (c.isPreview ? 0.65 : 1) : 0, push: down ? 1 : 0)
                    .frame(width:b+10,height:h)
                    .animation(reduce || !c.dockVisible || c.isPreview ? nil : .easeInOut(duration:down ? 0.14 : 0.74),value:down ? 2 : active ? 1 : 0)
                    .offset(x:a-5)
            }
            Canvas { g,_ in
                for (i,box) in [c.addButton,c.settingsButton,c.pinButton].enumerated() {
                    guard let r = box else { continue }
                    let p = side ? pt(r.midY,h-r.midX) : pt(r.midX,r.midY)
                    let control: SkinControl = i == 0 ? .add : i == 1 ? .settings : .pin
                    let d = min(r.width,r.height)*0.48
                    let k = c.pressedControl == control ? 0.84 : c.hoveredControl == control ? 1.09 : 1
                    let radius = d*k
                    g.fill(Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)),
                           with:.radialGradient(Gradient(colors:[dye(0xfff6de),dye(0xffedcd),dye(0xb57a47),dye(0x683618),dye(0xffdb9d)]),center:p,startRadius:radius*0.57,endRadius:radius))
                }
            }
        }
        .frame(width:w,height:h)
        .rotationEffect(.degrees(side ? 90 : 0))
        .frame(width:c.size.width,height:c.size.height)
    }
}

struct Pelt: View, Equatable {
    let w,h: CGFloat
    var body: some View {
        Canvas { g,_ in paint(&g) }.frame(width:w,height:h)
    }
    func boundary(_ rng: inout Fleck) -> Path {
        var outline = Path()
        let r = min(11,h*0.17,w*0.2)
        for j in 0...1 {
            let n = max(2,Int(w/3))
            for i in 0...n {
                let x = r+(w-2*r)*CGFloat(i)/CGFloat(n)
                let wave: CGFloat = sin(x*0.112+CGFloat(j))
                let y: CGFloat = 1.45+0.65*wave+0.42*cos(x*0.29)+rng.next()*0.65
                let p = j == 0 ? pt(x,y) : pt(w-x,h-y)
                if i == 0 {
                    if j == 0 {outline.move(to:p)}
                    else { outline.addQuadCurve(to:p,control:pt(w-1,h-1)) }
                } else {outline.addLine(to:p)}
            }
            if j == 0 {
                outline.addQuadCurve(to:pt(w-1,r),control:pt(w-1,1))
                outline.addLine(to:pt(w-1,h-r))
            }
        }
        outline.addQuadCurve(to:pt(1,h-r),control:pt(1,h-1))
        outline.addLine(to:pt(1,r))
        outline.addQuadCurve(to:pt(r,2),control:pt(1,1))
        outline.closeSubpath()
        return outline
    }
    func paint(_ g: inout GraphicsContext) {
        guard h > 0, w > 0 else { return }
        let bounds = CGRect(x:0,y:0,width:w,height:h)
        var rng = Fleck(seed:734)
        let outline = boundary(&rng)
        g.stroke(outline,with:.color(dye(0x704022)),lineWidth:1.6)
        g.clip(to:outline)
        g.fill(Path(bounds),with:.color(dye(0xffefd3)))
        var spots = Path()
        var x = h*0.13
        while x < w+h*0.3 {
            let y = h*(0.04+rng.next()*0.94)
            let a = h*(0.38+rng.next()*0.54)
            let b = h*(0.46+rng.next()*0.38)
            let phase = rng.next()*6
            for i in 0..<240 {
                let t = CGFloat(i)*CGFloat.pi/120
                let lobe: CGFloat = 0.18*sin(3*t+phase)+0.12*cos(5*t-phase)
                let noise: CGFloat = 0.065*sin(9*t)+0.037*cos(16*t)
                let f: CGFloat = 0.94+lobe+noise*1.7+rng.next()*0.062
                let p = pt(x+a*f*cos(t)+0.19*b*sin(t),y+b*f*sin(t))
                if i == 0 {spots.move(to:p)} else {spots.addLine(to:p)}
            }
            spots.closeSubpath()
            for m in 0..<4 {
                let z = h * (0.08+0.045*CGFloat(m))
                let u = x + a*(1.13+0.16*cos(4*CGFloat(m)))
                let v = y + b*sin(2.4*CGFloat(m))
                spots.addEllipse(in:CGRect(x:u,y:v,width:z*1.3,height:z))
            }
            x += h*(1.32+rng.next()*0.82)
        }
        g.fill(spots,with:.linearGradient(Gradient(colors:[dye(0x68250f),dye(0xb35021),dye(0x87310e),dye(0x501d0c)]),startPoint:.zero,endPoint:pt(0,h)))
        for j in 0..<6 {
            var hair = Path()
            for i in 0..<Int(w*h*0.075) {
                let u = rng.next()*(w+10)-10
                let v = rng.next()*(h+16)-8
                let turn: CGFloat = 0.44*sin(u*0.065)+0.32*cos(v*0.09)
                let t: CGFloat = 0.68+turn+rng.next()*0.35
                let length = 3+rng.next()*8
                if i % 100 == 99 {
                    g.stroke(hair,with:.color((j%2 == 0 ? dye(0xfffbee) : dye(0x4d1b08)).opacity(j%2 == 0 ? 0.19 : 0.105)),lineWidth:0.65)
                    hair = Path()
                }
                hair.move(to:pt(u,v))
                hair.addLine(to:pt(u+cos(t)*length,v+sin(t)*length))
            }
            g.stroke(hair,with:.color((j%2 == 0 ? dye(0xfffbee) : dye(0x4d1b08)).opacity(j%2 == 0 ? 0.21 : 0.115)),lineWidth:0.53)
        }
        g.stroke(outline,with:.color(dye(0x542009).opacity(0.35)),lineWidth:3)
    }
}

struct Panel: View, Animatable {
    let w,h: CGFloat
    let side: Bool
    let index: Int
    var origin: CGFloat = 0
    var barWidth: CGFloat = 0
    var brush,push: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(brush,push) }
        set { brush = newValue.first; push = newValue.second }
    }
    var rim: CGFloat { min(side ? 9.6 : 11.5,h*(side ? 0.13 : 0.15)) }
    var scale: CGFloat { max(0.1,rim/(side ? 9.6 : 11.5)) }
    var count: Int { max(1,Int((w/(scale*19)).rounded())) }
    var body: some View {
        Canvas { g,_ in
            g.translateBy(x:5,y:0)
            let s = scale
            let inset = rim
            if brush > 0 {
                var nap = g
                var seed = Fleck(seed:734)
                let hide = Pelt(w:max(w,barWidth),h:h).boundary(&seed)
                nap.clip(to:hide.applying(CGAffineTransform(translationX:-origin,y:0)))
                satin(&nap)
                for j in 0...1 {
                    var edge = nap
                    if j == 1 { edge.translateBy(x:0,y:h); edge.scaleBy(x:1,y:-1) }
                    comb(&edge,j)
                }
            }
            let face = panelPath()
            g.stroke(face,with:.color(dye(0x381303).opacity(0.3)),lineWidth:6*s)
            g.stroke(face,with:.color(dye(0x723517)),lineWidth:3*s)
            g.fill(face,with:.linearGradient(Gradient(colors:[dye(0xfff9e9),dye(0xfff2da),dye(0xf7e4c4)]),startPoint:pt(0,inset),endPoint:pt(0,h-inset)))
            g.stroke(face,with:.color(dye(0xe2af72)),lineWidth:1.3*s)
            for j in 0...1 {
                var edge = g
                if j == 1 {edge.translateBy(x:w,y:h); edge.scaleBy(x:-1,y:-1)}
                lace(&edge,j)
            }
        }
    }

    var pitch: CGFloat { w/CGFloat(count) }
    var tension: CGFloat { min(1,brush*1.18)+0.21*push }
    var corner: CGFloat { min(10*scale,pitch*0.44) }

    // Both the cut edge and the inner punches follow the same gathers.
    func edgeY(_ x: CGFloat) -> CGFloat {
        let phase = (x/pitch-0.67)*2*CGFloat.pi
        return rim - scale*tension*(0.6+1.18*cos(phase))
    }

    func panelPath() -> Path {
        var path = Path()
        let r = corner
        for j in 0...1 {
            func point(_ x:CGFloat,_ y:CGFloat) -> CGPoint {
                j == 0 ? pt(x,y) : pt(w-x,h-y)
            }
            let start = point(-0.7,rim+r)
            if j == 0 { path.move(to:start) } else { path.addLine(to:start) }
            path.addQuadCurve(to:point(r,edgeY(r)),control:point(-0.7,edgeY(r)))
            for i in 1...count*16 {
                let x = r+(w-2*r)*CGFloat(i)/CGFloat(count*16)
                path.addLine(to:point(x,edgeY(x)))
            }
            path.addQuadCurve(to:point(w+0.7,rim+r),control:point(w+0.7,edgeY(w-r)))
        }
        path.closeSubpath()
        return path
    }

    // The two lobes cross softly at the centre. Only the exposed hide
    // receives light, since the opaque panel and lace are drawn afterwards.
    var sheen: CGFloat { min(1,brush*1.56)*(1-0.28*push) }

    func satin(_ g: inout GraphicsContext) {
        let low = dye(0x1d100c).opacity(0.33*sheen)
        let high = Color.white.opacity(0.34*sheen)
        let shade = side ? high : low
        let shine = side ? low : high
        let fade = min(0.12,8/(w+9))
        let band = Gradient(stops:[
            .init(color:shade.opacity(0),location:0),
            .init(color:shade,location:fade),
            .init(color:shade,location:0.39),
            .init(color:shade.opacity(0),location:0.5),
            .init(color:shine,location:0.61),
            .init(color:shine,location:1-fade),
            .init(color:shine.opacity(0),location:1)
        ])
        let area = CGRect(x:-4.5,y:0,width:w+9,height:h)
        g.fill(Path(area),with:.linearGradient(band,startPoint:pt(-4.5,0),endPoint:pt(w+4.5,0)))
    }

    func fan(_ x: CGFloat) -> CGFloat {
        let axis = tanh((x-w/2)/min(18,max(5,w*0.12)))
        return axis*(1.14*brush+0.27*push)
    }

    func comb(_ g: inout GraphicsContext,_ j:Int) {
        var rng = Fleck(seed:UInt64(235+j+41*index))
        let n = max(6,Int(w/1.55))
        for layer in 0..<3 {
            var hair = Path()
            for i in 0..<n {
                let x = (CGFloat(i)+rng.next())*w/CGFloat(n)
                let angle = fan(x)*(0.89+0.2*rng.next())
                let length = 8+4*rng.next()
                let dx = length*sin(angle)
                let dy = length*cos(angle)
                let root = rim-0.6-rng.next()*2.2
                let end = x+dx
                hair.move(to:pt(x,root))
                hair.addQuadCurve(to:pt(end,root-dy),
                                  control:pt(x+dx*0.32,root-dy*0.68))
            }
            let bright = Color.white.opacity(layer == 2 ? 0.59 : 0.28)
            let dark = dye(0x301608).opacity(layer == 2 ? 0.43 : 0.25)
            let reverse = (layer == 0) != side
            let left = reverse ? bright : dark
            let right = reverse ? dark : bright
            let ramp = Gradient(stops:[
                .init(color:left.opacity(0),location:0),
                .init(color:left,location:0.09),
                .init(color:left,location:0.41),
                .init(color:right,location:0.59),
                .init(color:right,location:0.91),
                .init(color:right.opacity(0),location:1)
            ])
            g.opacity = Double(sheen)
            g.stroke(hair,with:.linearGradient(ramp,
                     startPoint:pt(-4,0),endPoint:pt(w+4,0)),
                     style:StrokeStyle(lineWidth:1.2-0.15*CGFloat(layer),lineCap:.round))
        }
    }

    func holes(_ i:Int,_ j:Int) -> (CGPoint,CGPoint) {
        let shift = sin(CGFloat(index*17+i*5+j))*0.035
        let x = pitch*(CGFloat(i)+0.67+shift)
        let run = pitch*(0.49-0.29*tension)
        let y = rim-scale*((side ? 4.65 : 6.3)+0.48*tension)
        return (pt(x-run,y),pt(x,edgeY(x)+1.55*scale))
    }

    func lace(_ g: inout GraphicsContext,_ j:Int) {
        let s = scale
        var turns = Path()
        var strap = Path()
        var punches = Path()
        var previous: CGPoint?
        for i in 0..<count {
            let (a,b) = holes(i,j)
            if let p = previous {
                turns.move(to:p)
                turns.addCurve(to:a,control1:pt(p.x+2*s,a.y+2*s),control2:pt(a.x-3*s,a.y+3*s))
            }
            previous = b
            for p in [a,b] {
                punches.addEllipse(in:CGRect(x:p.x-2.4*s,y:p.y-1.85*s,width:4.8*s,height:3.7*s))
            }
            let slack = max(0,1-tension)*2.65*s
            strap.move(to:a)
            strap.addQuadCurve(to:b,control:pt((a.x+b.x)/2+slack,(a.y+b.y)/2-slack))
        }
        // The recessed return lies in shadow under each wider, overhand pass.
        g.stroke(turns,with:.color(dye(0x523321)),lineWidth:2.7*s)
        g.stroke(turns,with:.color(dye(0x966841)),lineWidth:1.75*s)
        g.fill(punches,with:.color(dye(0x472817)))
        var shadow = g
        shadow.translateBy(x:0.35*s,y:0.68*s)
        shadow.stroke(strap,with:.color(dye(0x381a09).opacity(0.42)),lineWidth:3.7*s)
        g.stroke(strap,with:.color(dye(0x795132)),lineWidth:3.65*s)
        g.stroke(strap,with:.color(dye(0xd2a371)),lineWidth:2.8*s)
    }
}
