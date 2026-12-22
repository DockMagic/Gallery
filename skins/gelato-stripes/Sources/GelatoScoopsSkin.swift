import SwiftUI
import DockMagicKit

struct GelatoScoopsSkin: DockSkin {
    let id = "gelato-scoops"
    let name = "Gelato Scoops"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: Gelato.berry.opacity(0.12), text: Gelato.rgb(0x36191a),
                   secondaryText: Gelato.rgb(0x58302a), separator: Gelato.rgb(0x885044))
    }
    func background(_ c: SkinContext) -> some View { Gelato(c: c) }
}

struct Gelato: View {
    let c: SkinContext
    static func rgb(_ n: Int) -> Color {
        Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
    }
    static let berry = rgb(0xc72755)
    static let flavors = [0x99db99,0xff9db2,0xffefc0,0xffbe53]
    var side: Bool { c.edge != .bottom }
    var unit: CGFloat { min(c.size.width,c.size.height) }
    var active: Int? { c.pressedIndex ?? c.hoveredIndex }
    static func count(_ length: CGFloat, _ u: CGFloat) -> Int {
        max(4,Int((length/(1.55*u)).rounded()))
    }
    static func creep(_ t: Double, _ i: Int) -> CGFloat {
        0.5 + 0.5*sin(t * 0.205 + Double(i)*2.39)
    }

    var body: some View {
        ZStack {
            Canvas { g,s in
                let h = unit*0.39
                let y = s.height-h
                g.fill(Path(CGRect(x:0,y:y,width:s.width,height:h)),with:.linearGradient(
                    Gradient(colors:[Self.rgb(0xd57b36),Self.rgb(0xffc36d)]),
                    startPoint:.init(x:0,y:y),endPoint:.init(x:0,y:s.height)))
                var grid = Path()
                for x in stride(from:-h,through:s.width+h,by:max(9,unit*0.27)) {
                    for slope: CGFloat in [-1,1] {
                        grid.move(to:.init(x:x,y:y))
                        grid.addLine(to:.init(x:x+slope*h,y:s.height))
                    }
                }
                g.stroke(grid,with:.color(Self.rgb(0xb76029)),lineWidth:2.3)
                g.translateBy(x:0,y:1)
                g.stroke(grid,with:.color(Self.rgb(0xffdf93)),lineWidth:1.55)
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g,s in
                    let n = Self.count(side ? s.height : s.width,unit)
                    let w = side ? s.width : s.width/CGFloat(n)
                    let step = (s.height-unit*0.36)/CGFloat(n)
                    for i in (0..<n).reversed() {
                        let x = side ? 0 : CGFloat(i)*w
                        let y = side ? CGFloat(i)*step : 0
                        let base = side ? y+step : unit*0.64
                        let color = Self.rgb(Self.flavors[i%4])
                        var p = Path()
                        p.move(to:.init(x:x,y:y))
                        p.addLine(to:.init(x:x,y:base))
                        let m = side ? 2 : 3
                        for j in 0..<m {
                            let k = i*m+j
                            let a = x+w*CGFloat(j)/CGFloat(m)
                            let b = w/CGFloat(m)
                            let depth = (side ? min(unit,step*1.3) : unit) * (0.08 + (k%2 == 0 ? 0.09 : 0) + 0.09*Self.creep(t,k))
                            Self.lobe(&p,a,base,b,depth)
                        }
                        p.addLine(to:.init(x:x+w,y:y))
                        p.closeSubpath()
                        g.fill(p.offsetBy(dx:0,dy:1.6),with:.color(Self.rgb(0x974631).opacity(0.42)))
                        g.fill(p,with:.color(color))
                        g.fill(p,with:.linearGradient(Gradient(colors:[.white.opacity(0.35),.clear]),startPoint:.init(x:x,y:y),endPoint:.init(x:x,y:base)))
                    }
                }
            }
            Canvas { g,s in
                for (i,r) in c.tiles.enumerated() {
                    let p = Path(roundedRect:r,cornerRadius:unit*0.17)
                    g.fill(p,with:.color(.white.opacity(i == active ? 0.7 : 0.49)))
                    g.stroke(p,with:.color(.white.opacity(0.65)),lineWidth:1)
                }
                for (r,button) in [(c.addButton, SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    guard let r else { continue }
                    let p = Path(roundedRect:r,cornerRadius:min(r.width,r.height)*0.4)
                    g.fill(p,with:.color(.white.opacity(0.64)))
                    if c.hoveredControl == button || c.pressedControl == button {
                        g.stroke(p,with:.color(Self.berry),lineWidth:2)
                    }
                }
                cherry(&g,s)
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                if active == i {
                    let r = c.tiles[i]
                    let radius = unit*0.17
                    let u = min(r.width,r.height)
                    ZStack {
                        DMAnimation(c,fps:12) { t in
                            Melt().fill(LinearGradient(colors:[Self.rgb(0xff7996),Self.rgb(0xffc9d2)],startPoint:.top,endPoint:.bottom))
                                .frame(width:u*0.82,height:u*Self.stretch(t))
                                .modifier(ExtendDrip())
                                .frame(maxHeight:.infinity,alignment:.top)
                            Canvas { g,s in
                                for j in 0..<5 {
                                    let f = Self.fall(t,j)
                                    let x = j%2 == 0 ? 4.7 : s.width-4.7
                                    let y = 7+f*(s.height-14)
                                    var mark = Path()
                                    let dx: CGFloat = j%2 == 0 ? 1.4 : -1.4
                                    mark.move(to:.init(x:x-dx,y:y-1.7))
                                    mark.addLine(to:.init(x:x+dx,y:y+1.7))
                                    g.stroke(mark,with:.color(Self.rgb([0xde2858,0x108975,0xe78304,0xd32c65,0x139789][j]).opacity(min(1,6*min(f,1-f)))),style:StrokeStyle(lineWidth:2.3,lineCap:.round))
                                }
                            }
                        }
                        RoundedRectangle(cornerRadius:radius).stroke(.white,lineWidth:4)
                        RoundedRectangle(cornerRadius:radius).stroke(Self.berry,lineWidth:c.pressedIndex == i ? 3.5 : 2.4)
                    }
                    .frame(width:r.width,height:r.height)
                    .position(x:r.midX,y:r.midY)
                    .transition(.opacity)
                }
            }
        }
    }

    static func stretch(_ t: Double) -> CGFloat {
        0.415 + 0.045*sin(t*0.55)
    }
    static func fall(_ t:Double,_ j:Int) -> CGFloat {
        (t/2.6 + Double(j)*0.37).truncatingRemainder(dividingBy:1)
    }
    static func lobe(_ p:inout Path,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ d:CGFloat) {
        p.addCurve(to:.init(x:x+w*0.5,y:y+d),control1:.init(x:x+w*0.25,y:y),control2:.init(x:x+w*0.09,y:y+d))
        p.addCurve(to:.init(x:x+w,y:y),control1:.init(x:x+w*0.91,y:y+d),control2:.init(x:x+w*0.75,y:y))
    }
    func cherry(_ g:inout GraphicsContext,_ s:CGSize) {
        let avoid = c.occupied + [c.separator].compactMap{$0}
        for size in stride(from:min(26,unit*0.46),through:14,by:-1) {
            let candidates = side ? [CGPoint(x:5,y:5),CGPoint(x:s.width-size-5,y:5)] :
                [CGPoint(x:(c.separator?.minX ?? s.width)-size-2,y:(s.height-size)/2),
                 CGPoint(x:(c.separator?.maxX ?? 0)+2,y:(s.height-size)/2)]
            for origin in candidates {
                let r = CGRect(origin:origin,size:.init(width:size,height:size))
                guard CGRect(origin:.zero,size:s).contains(r), !avoid.contains(where:{$0.intersects(r)}) else {continue}
                g.translateBy(x:r.minX,y:r.minY)
                g.scaleBy(x:size/20,y:size/20)
                var stem = Path()
                stem.move(to:.init(x:9,y:10))
                stem.addQuadCurve(to:.init(x:15,y:1),control:.init(x:10,y:4))
                g.stroke(stem,with:.color(Self.rgb(0x673729)),style:StrokeStyle(lineWidth:1.8,lineCap:.round))
                var leaf = Path()
                leaf.move(to:.init(x:12,y:5))
                leaf.addQuadCurve(to:.init(x:3,y:1),control:.init(x:6,y:6))
                leaf.addQuadCurve(to:.init(x:12,y:5),control:.init(x:10,y:0))
                g.fill(leaf,with:.color(Self.rgb(0x22734a)))
                g.fill(Path(ellipseIn:CGRect(x:2,y:7,width:14,height:13)),with:.linearGradient(Gradient(colors:[.red,Self.rgb(0xaa0639)]),startPoint:.init(x:6,y:8),endPoint:.init(x:12,y:19)))
                g.fill(Path(ellipseIn:CGRect(x:5,y:9,width:3,height:3)),with:.color(.white))
                return
            }
        }
    }
}
struct Melt: Shape {
    func path(in r:CGRect) -> Path {
        var p = Path()
        p.move(to:.zero)
        Gelato.lobe(&p,0,0,r.width*0.32,r.height*0.48)
        Gelato.lobe(&p,r.width*0.32,0,r.width*0.42,r.height)
        Gelato.lobe(&p,r.width*0.74,0,r.width*0.26,r.height*0.33)
        p.closeSubpath()
        return p
    }
}

struct ExtendDrip: ViewModifier {
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var extended = false

    func body(content: Content) -> some View {
        content.scaleEffect(x:1,y:extended || reduced ? 1 : 0.76,anchor:.top)
            .onAppear {
                withAnimation(reduced ? nil : .easeInOut(duration:1.45)) { extended = true }
            }
    }
}
