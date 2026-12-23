import SwiftUI
import DockMagicKit

struct TreadPlateSkin: DockSkin {
    let id = "tread-plate"
    let name = "Tread Plate"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .black)
    }
    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in floorPlate(&g, size, c) }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                Hatch(c: c, index: i)
                    .frame(width: r.width+8, height: r.height+12)
                    .position(x: r.midX, y: r.midY)
            }
        }.frame(width:c.size.width,height:c.size.height)
        .clipShape(CutPlate())
    }
}

func poly(_ points: [CGPoint]) -> Path {
    Path { p in p.addLines(points); p.closeSubpath() }
}
func corners(_ r: CGRect, _ d: CGFloat) -> [CGPoint] {
    let x = r.minX, y = r.minY, X = r.maxX, Y = r.maxY
    return [.init(x:x+d,y:y), .init(x:X-d,y:y), .init(x:X,y:y+d), .init(x:X,y:Y-d),
            .init(x:X-d,y:Y), .init(x:x+d,y:Y), .init(x:x,y:Y-d), .init(x:x,y:y+d)]
}
struct CutPlate: Shape {
    func path(in rect: CGRect) -> Path { poly(corners(rect,6)) }
}
func metal(_ r: CGRect, _ levels: [Double]) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:levels.map { Color(red:$0*0.93,green:$0*0.97,blue:$0) }),
                    startPoint: CGPoint(x:r.midX,y:r.minY), endPoint:CGPoint(x:r.midX,y:r.maxY))
}
func noise(_ i: Int) -> Double {
    let x = sin(Double(i)*73.39)*43758.5
    return x-floor(x)
}
// Keep a full bevel and shadow between adjacent treads, even on short runs.
func treadCenters(_ span: CGFloat) -> [CGFloat] {
    let count = max(1, Int(span / 16))
    guard count > 1 else { return [span/2] }
    let step = (span-15)/CGFloat(count-1)
    return (0..<count).map { 7.5 + CGFloat($0)*step }
}

func lug(_ g: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ i: Int, _ plus: Bool) {
    var a = g
    a.translateBy(x:x,y:y)
    a.rotate(by:.degrees(plus ? 45 : -45))
    let w = 6.8+noise(i)*0.4
    let h = 2.05
    let bar = poly([.init(x:-w,y:0),.init(x:-w+2.8,y:-h),.init(x:w-2.8,y:-h),
                    .init(x:w,y:0),.init(x:w-2.8,y:h),.init(x:-w+2.8,y:h)])
    var shadow = a
    shadow.translateBy(x:plus ? 1.1 : -1.1,y:1.1)
    shadow.fill(bar,with:.color(.black.opacity(0.78)))
    a.fill(bar,with:metal(bar.boundingRect,[0.95,0.8,0.54,0.21,0.09]))
    let crown = poly([.init(x:-w+0.8,y:0),.init(x:-w+3,y:-1.55),.init(x:w-3,y:-1.55),
                      .init(x:w-0.8,y:0),.init(x:w-3,y:0.4),.init(x:-w+3,y:0.4)])
    a.fill(crown,with:metal(crown.boundingRect,[0.77,1,0.94,0.65]))
}
func floorPlate(_ g: inout GraphicsContext, _ size: CGSize, _ c: SkinContext) {
    let r = CGRect(origin:.zero,size:size)
    let side = c.edge != .bottom
    let outline = CutPlate().path(in:r)
    g.fill(outline,with:metal(r,[0.65,0.43,0.56,0.39,0.59,0.42]))
    var brush = g
    if side {
        brush.translateBy(x:size.width,y:0)
        brush.rotate(by:.degrees(90))
    }
    for n in 0..<Int((side ? size.width : size.height)*2) {
        let streak = CGRect(x:0,y:CGFloat(n)/2,width:side ? size.height : size.width,height:0.5)
        brush.fill(Path(streak),with:.color((n%2 == 0 ? Color.white : .black).opacity(noise(n)*0.08)))
    }
    let xs = treadCenters(size.width), ys = treadCenters(size.height)
    for (j,y) in ys.enumerated() {
        for (i,x) in xs.enumerated() {
            lug(&g,x,y,j*317+i*7,(i+j)%2==0)
        }
    }
    for (button,hot,down) in [(c.addButton,c.hoveredControl == .add,c.pressedControl == .add),
                              (c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings),
                              (c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)] {
        if let b = button {
            let p = Path(ellipseIn:b.insetBy(dx:-0.6,dy:-0.6))
            g.fill(p,with:metal(b,[0.07,0.23,0.84]))
            g.fill(Path(ellipseIn:b.insetBy(dx:1,dy:1)),with:metal(b,down ? [0,0.1] : [0.24,0.08]))
            if hot { g.stroke(p,with:.color(.yellow),lineWidth:1.5) }
        }
    }
    if let b = c.separator {
        g.fill(Path(roundedRect:b.insetBy(dx:-1,dy:-1),cornerRadius:1),with:.color(.white.opacity(0.55)))
    }
    g.stroke(outline,with:metal(r,[1,0.24,0.05]),lineWidth:2.5)
}

struct Hatch: View {
    let c: SkinContext
    let index: Int
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let hot = c.hoveredIndex == index
        let down = c.pressedIndex == index
        let level: CGFloat = down ? -0.28 : (hot ? 1 : 0)
        let side = c.edge != .bottom
        MovingHatch(c:c,side:side,hot:hot,down:down,reduce:reduce,level:level)
            .animation(reduce || c.isPreview ? nil : .easeInOut(duration:down ? 0.1 : 0.3),value:level)
    }
}
struct MovingHatch: View, Animatable {
    let c: SkinContext
    let side, hot, down, reduce: Bool
    var level: CGFloat
    var animatableData: CGFloat {
        get { level }
        set { level = newValue }
    }
    var body: some View {
            if hot && !reduce && !down && !c.isPreview {
                DMAnimation(c, fps: 30) { t in
                    Lid(side:side, phase:(t/1.6).truncatingRemainder(dividingBy:1), lift:level)
                }
            } else {
                Lid(side:side,phase:hot ? 0.5 : 0,lift:level)
            }
    }
}

struct Track {
    let outside, inside: [CGPoint]
    var distances: [CGFloat] = [0]
    var length: CGFloat { distances.last ?? 1 }
    var pitch: CGFloat { length/max(1,(length/16).rounded()) }
    init(_ r: CGRect, _ cut: CGFloat, _ dx: CGFloat, _ dy: CGFloat, topExtra: CGFloat = 0) {
        outside = corners(r,cut)
        var face = r.insetBy(dx:dx,dy:dy)
        face.origin.y += topExtra
        face.size.height -= topExtra
        inside = corners(face,max(1,cut-2))
        for i in 0..<8 {
            let a = outside[i], b = outside[(i+1)%8]
            distances.append(length+hypot(a.x-b.x,a.y-b.y))
        }
    }
    func point(_ d: CGFloat, _ inner: Bool) -> CGPoint {
        let t = d-floor(d/length)*length
        let i = min(7,distances.lastIndex(where:{$0<=t}) ?? 0)
        let u = (t-distances[i])/max(0.001,distances[i+1]-distances[i])
        let points = inner ? inside : outside
        let a = points[i], b = points[(i+1)%8]
        return CGPoint(x:a.x+(b.x-a.x)*u,y:a.y+(b.y-a.y)*u)
    }
    func stripes(_ phase: CGFloat) -> Path {
        Path { p in
            for j in 0..<Int((length/pitch).rounded()) {
                let d = (CGFloat(j)+phase)*pitch
                var pts = [CGPoint]()
                for k in 0...8 { pts.append(point(d+CGFloat(k)*pitch/16,false)) }
                for k in (0...8).reversed() { pts.append(point(d+CGFloat(k)*pitch/16-4,true)) }
                p.addPath(poly(pts))
            }
        }
    }
}
struct HatchLayout {
    let small: Bool
    let seat, rim: CGRect
    let track: Track

    init(w: CGFloat, h: CGFloat, side: Bool, lift: CGFloat) {
        let small = h <= 54 && (side || w <= 54)
        let dy = side ? (small ? 0.35 : 2.5) : (small ? -2.3 : 1.6)
        let dx = side ? (small ? 1.8 : 2.5) : (small ? -2.5 : -2.85)
        let seat = CGRect(x:4+dx,y:6+dy,width:w-2*dx,height:h-2*dy)
        let travel = small ? 2.0 : 3.0
        let hot = max(0,lift)
        var r = seat.offsetBy(dx:0,dy:-travel*lift)
        if side && !small {
            r = r.insetBy(dx:-1.6*hot,dy:0)
            r.size.height += 1.7*hot
        } else if !side && !small {
            // Stretch from the fixed bottom seat as the top rises.
            r.size.height += travel*lift
        }
        let cut: CGFloat = 6
        let tx: CGFloat = side ? (small ? 4.5 : 4+1.6*hot) : (small ? 2.6 : 2.5)
        let ty: CGFloat = small ? 4.3 : (side ? 3.6 : 4.2)
        self.small = small
        self.seat = seat
        self.rim = r
        self.track = Track(r,cut,tx,ty,topExtra:side || small ? 0 : hot)
    }
}
struct Lid: View {
    let side: Bool
    let phase: CGFloat
    let lift: CGFloat
    var body: some View {
        Canvas { g,size in
            let w = size.width-8, h = size.height-12
            let layout = HatchLayout(w:w,h:h,side:side,lift:lift)
            let small = layout.small, seat = layout.seat, r = layout.rim
            let hot = max(0,lift), cut: CGFloat = 6
            let track = layout.track
            if small {
                g.fill(poly(corners(seat,6)),with:.color(Color(white:0.057)))
                var mask = Path(CGRect(origin:.zero,size:size))
                let radius = min(27,min(w,h)*0.54)
                mask.addEllipse(in:CGRect(x:size.width/2-radius,y:size.height/2-radius,width:radius*2,height:radius*2))
                g.clip(to:mask,style:FillStyle(eoFill:true))
            }
            let face = poly(track.inside)
            let rim = poly(track.outside)
            let socket = poly(corners(seat.insetBy(dx:-0.7,dy:-0.7),cut))
            g.fill(socket,with:.color(.black))
            // Cast mounting ears tie the corner bolts into the deck.
            for x in [seat.minX+4,seat.maxX-4] {
                let ear = CGRect(x:x-3.2,y:seat.minY-1.2,width:6.4,height:seat.height+2.4)
                g.fill(poly(corners(ear,1.4)),with:metal(ear,[0.94,0.28,0.15,0.64,0.24]))
                let post = CGRect(x:x-1.9,y:r.maxY-6,width:3.8,height:seat.maxY-r.maxY+6)
                g.fill(Path(post),with:.linearGradient(Gradient(colors:[.black,.white,.gray,.black]),
                       startPoint:CGPoint(x:x-2,y:0),endPoint:CGPoint(x:x+2,y:0)))
            }
            if !side && !small {
                let shadow = r.offsetBy(dx:0,dy:1.4+2.2*hot)
                g.fill(poly(corners(shadow,cut)),with:.color(.black.opacity(0.8)))
            }
            let wall = r.offsetBy(dx:0,dy:1.1)
            g.fill(poly(corners(wall,cut)),with:metal(wall,[0.4,0.14,0.39]))
            g.fill(rim,with:metal(r,[0.2,0.045,0.12]))
            let paint = Color(red:0.97+0.03*hot,green:0.69+0.25*hot,blue:0.025)
            g.fill(track.stripes(phase),with:.color(paint))
            for k in 0..<Int(w/9) {
                let x = r.minX+6+noise(k+27)*(r.width-13)
                let y = k%2==0 ? r.minY+0.9 : r.maxY-1.7
                g.fill(poly([CGPoint(x:x,y:y),CGPoint(x:x+2.6,y:y+0.4),CGPoint(x:x+0.6,y:y+0.8)]),with:.color(.black.opacity(0.42)))
            }
            g.stroke(rim,with:metal(r,[0.97,0.22,0.03]),lineWidth:0.6)
            g.fill(face,with:.color(Color(white:0.057)))
            g.stroke(face,with:metal(r,[0.04,0.09,0.35]),lineWidth:0.65)
            for x in [r.minX+4,r.maxX-4] {
                for y in [r.minY+4,r.maxY-4] {
                    let b = CGRect(x:x-3,y:y-3,width:6,height:6)
                    g.fill(Path(ellipseIn:b),with:.color(.black))
                    g.fill(poly(corners(b.insetBy(dx:0.6,dy:0.6),1.25)),with:metal(b,[1,0.86,0.3,0.65]))
                    g.fill(Path(ellipseIn:b.insetBy(dx:2,dy:2)),with:.color(.black))
                }
            }
        }
    }
}
