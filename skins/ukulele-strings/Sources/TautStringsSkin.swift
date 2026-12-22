import DockMagicKit
import SwiftUI

private func wood(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}

struct TautStringsSkin: DockSkin {
    let id = "taut-strings"
    let name = "Taut Strings"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: wood(0xb25a10).opacity(0.16),
                   selected: wood(0xffbc47).opacity(0.18), text: wood(0x32190e),
                   secondaryText: wood(0x60331c), separator: wood(0x92522b))
    }
    func background(_ c: SkinContext) -> some View { Soundboard(c: c) }
}

struct Run {
    let side: Bool
    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        side ? CGPoint(x:v,y:u) : CGPoint(x:u,y:v)
    }
    func start(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
    func end(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }
    func span(_ s: CGSize) -> CGFloat { side ? s.height : s.width }
    func depth(_ s: CGSize) -> CGFloat { side ? s.width : s.height }
    static func rail(_ i: Int, _ t: Double, _ x: Double) -> CGFloat {
        // Each pair moves together, with a slightly stronger inner string.
        let inner = i % 2 == 1
        return (inner ? 5.5 : 2.5) - (inner ? 2.1 : 1.65)*wave(t,x,i/2)
    }
    static func rosette(between divider: CGRect, and button: CGRect, height: CGFloat) -> CGRect? {
        let gap = button.minX-divider.maxX
        let radius = min(gap/2-0.6,height/2-7,13)
        guard radius >= 5 else { return nil }
        return CGRect(x:divider.maxX+gap/2-radius,y:height/2-radius,width:2*radius,height:2*radius)
    }
    static func wave(_ t: Double, _ x: Double, _ string: Int) -> Double {
        guard t > 0, t < 1, x > 0, x < 1 else { return 0 }
        return sin(.pi*x) * sin((9 + Double(string))*Double.pi*t) * pow(1-t, 2.2)
    }
}

private struct Soundboard: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var run: Run { Run(side: c.edge != .bottom) }
    var active: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }

    var body: some View {
        ZStack {
            Canvas { g,s in
                let length = run.span(s), width = run.depth(s)
                let bounds = CGRect(origin:.zero,size:s)
                g.fill(Path(bounds), with:.linearGradient(Gradient(colors:
                    [0xd59a58,0xf5ce91,0xffe7ba,0xfad99f,0xefbd7e,0xc28344].map(wood)),
                    startPoint:.zero,endPoint:run.point(0,width)))
                // Long fibres with gently varying growth bands and short pores.
                for i in 0..<Int(width*2) {
                    let k = Double(i)
                    let y = k*0.52 + sin(k*2.8)*0.24
                    var p = Path()
                    for j in 0...Int(length/6+1) {
                        let x = Double(j)*6
                        let bend = sin(x/49+k/14)*1.25 + sin(x/17+k/8)*0.32
                        let pt = run.point(x,y+bend)
                        if j == 0 { p.move(to:pt) } else { p.addLine(to:pt) }
                    }
                    let ink = i%3 == 0 ? Color.white : wood(0xa2521c)
                    g.stroke(p,with:.color(ink.opacity(0.09+0.08*cos(k*1.73))),lineWidth:0.35+0.43*abs(sin(k*17)))
                }
                for i in 0..<Int(length*width/55) {
                    let x = length*(0.5+0.5*sin(Double(i)*132.77))
                    let y = width*(0.5+0.5*cos(Double(i)*97.23))
                    var p = Path()
                    p.move(to:run.point(x,y))
                    p.addLine(to:run.point(x+3+6*abs(sin(Double(i))),y+0.18))
                    g.stroke(p,with:.color(wood(0x9a4f16).opacity(0.14)),lineWidth:0.55)
                }
                if !run.side, let divider = c.separator,
                   let button = [c.addButton,c.settingsButton].compactMap({$0}).min(by:{$0.minX<$1.minX}),
                   let disk = Run.rosette(between:divider,and:button,height:width) {
                    rose(&g,CGPoint(x:disk.midX,y:disk.midY),disk.width/2)
                }
                if let pin = c.pinButton {
                    let d = min(pin.minX, s.width-pin.maxX, pin.midY*2)
                    if d >= 15 {
                        for x in [pin.minX/2,(pin.maxX+s.width)/2] {
                            rose(&g,CGPoint(x:x,y:pin.midY),d*0.39)
                        }
                    }
                }
                for r in c.tiles {
                    g.fill(Path(roundedRect:r,cornerRadius:5),with:.color(wood(0xfff4d8).opacity(0.49)))
                }
                let frames = (c.occupied + [c.separator].compactMap{$0}).sorted {run.start($0)<run.start($1)}
                for (a,b) in zip(frames,frames.dropFirst()) {
                    let gap = run.start(b)-run.end(a)
                    guard gap >= 2, c.tiles.contains(a), c.tiles.contains(b) else { continue }
                    let x = (run.end(a)+run.start(b))/2
                    var p = Path()
                    p.move(to:run.point(x,2))
                    p.addLine(to:run.point(x,width-2))
                    g.stroke(p,with:.color(wood(0x683714)),lineWidth:min(2.2,gap-0.2))
                    g.stroke(p,with:.color(wood(0xffedc7)),lineWidth:0.6)
                }
                if let r = active {
                    let shape = outline(r)
                    let mid = (run.start(r)+run.end(r))/2
                    let edge = run.side ? r.minX : r.minY
                    g.fill(shape,with:.linearGradient(Gradient(colors:[0xffab30,0xffdf87,0xffc350].map{ wood($0).opacity(0.86) }),
                        startPoint:run.point(mid,edge),endPoint:run.point(mid,edge+run.depth(r.size))))
                    g.stroke(shape,with:.color(wood(0x8e410f)),lineWidth:2.4)
                    g.stroke(shape,with:.color(wood(0xffe483)),lineWidth:0.95)
                }
            }
            Wires(run:run, start:c.pinButton.map { run.end($0)+1 } ?? 4,
                  end:c.separator.map { run.start($0)-2 }, tile:active, animate:!reduced && c.hoveredIndex != nil)
                .id(c.hoveredIndex)
        }.clipped()
    }

    // Two curved bouts with a shallow waist, fitted to the entire tile.
    func outline(_ r: CGRect) -> Path {
        let a = run.start(r)+1, b = run.end(r)-1
        let edge = run.side ? r.minX : r.minY
        let inset = c.tiles.contains(r) ? max(1,8.5-edge) : 1
        let w = run.depth(r.size)-2*inset
        let y = edge+inset
        let corner = min(9,w*0.25,(b-a)*0.23)
        var p = Path()
        for reverse in [false,true] {
            func pt(_ x:CGFloat,_ h:CGFloat) -> CGPoint {
                run.point(reverse ? b-x : a+x, reverse ? y+w-h : y+h)
            }
            let l = b-a
            if !reverse { p.move(to:pt(0,corner)) }
            p.addQuadCurve(to:pt(corner,0),control:pt(0,0))
            p.addCurve(to:pt(l/2,1.6),control1:pt(l*0.37,0),control2:pt(l*0.42,1.6))
            p.addCurve(to:pt(l-corner,0),control1:pt(l*0.58,1.6),control2:pt(l*0.63,0))
            p.addQuadCurve(to:pt(l,corner),control:pt(l,0))
            p.addLine(to:pt(l,w-corner))
        }
        p.closeSubpath()
        return p
    }

    func rose(_ g: inout GraphicsContext,_ o: CGPoint,_ r: CGFloat) {
        g.drawLayer { layer in
            func disk(_ f:CGFloat,_ color:Int) {
                let d = r*f
                layer.fill(Path(ellipseIn:CGRect(x:o.x-d,y:o.y-d,width:2*d,height:2*d)),with:.color(wood(color)))
            }
            disk(1,0x723418)
            disk(0.94,0xffedb8)
            disk(0.87,0x8a411c)
            let count = r >= 14 ? 14 : 8
            for i in 0..<count {
                let a = Double(i)*2*Double.pi/Double(count)
                func at(_ offset:Double,_ f:CGFloat) -> CGPoint {
                    CGPoint(x:o.x+cos(a+offset)*r*f,y:o.y+sin(a+offset)*r*f)
                }
                var p = Path()
                p.addLines([at(0,0.88),at(2.7/Double(count),0.72),at(0,0.54),at(-2.7/Double(count),0.72)])
                p.closeSubpath()
                layer.fill(p,with:.color(wood(i%2 == 0 ? 0xffefbd : 0xe8a34e)))
            }
            disk(0.54,0xffdf9c)
            disk(0.46,0x512510)
        }
    }
}

private struct Wires: View {
    let run: Run
    let start: CGFloat
    let end: CGFloat?
    let tile: CGRect?
    let animate: Bool
    @State private var progress = 0.0
    var body: some View {
        Pluck(run:run,start:start,end:end,tile:tile,t:progress)
            .onAppear {
                if animate { withAnimation(.linear(duration:0.78)) { progress = 1 } }
            }
    }
}

private struct Pluck: View, Animatable {
    let run: Run
    let start: CGFloat
    let end: CGFloat?
    let tile: CGRect?
    var t: Double
    var animatableData: Double {
        get { t }
        set { t = newValue }
    }
    var body: some View {
        Canvas { g,s in
            let length = run.span(s), width = run.depth(s)
            let a = run.start(tile ?? .zero), b = run.end(tile ?? .zero)
            for i in 0..<4 {
                let inset = Run.rail(i,0,0)
                let v = i<2 ? inset : width-inset
                var path = Path()
                path.move(to:run.point(start,v))
                if t > 0 && t < 1 && b-a > 5 {
                    path.addLine(to:run.point(a,v))
                    for j in 1...36 {
                        let x = Double(j)/36
                        let offset = Run.rail(i,t,x)
                        path.addLine(to:run.point(a+x*(b-a),i<2 ? offset : width-offset))
                    }
                    if i%2 == 1 {
                        let center = run.point((a+b)/2,v)
                        let radius = 3+18*t
                        let ring = CGRect(x:center.x-radius,y:center.y-radius,width:2*radius,height:2*radius)
                        g.stroke(Path(ellipseIn:ring),with:.color(.white.opacity(0.85*(1-t))),lineWidth:1.5)
                    }
                }
                path.addLine(to:run.point(end ?? length-4,v))
                let shift = run.point(0,0.85)
                g.stroke(path.offsetBy(dx:shift.x,dy:shift.y),with:.color(wood(0x57260b).opacity(0.42)),lineWidth:1.25)
                g.stroke(path,with:.color(wood(0x57260b)),lineWidth:1.6)
                g.stroke(path.offsetBy(dx:-shift.x*0.6,dy:-shift.y*0.6),with:.color(wood(0xfffacd)),lineWidth:0.7)
            }
        }
    }
}
