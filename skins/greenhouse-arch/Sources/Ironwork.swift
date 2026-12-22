import SwiftUI

func line(_ a: CGPoint, _ b: CGPoint) -> Path {
    Path { p in p.move(to: a); p.addLine(to: b) }
}

func enamel(_ g: inout GraphicsContext, _ path: Path, _ weight: CGFloat, active: Double = 0) {
    let edge = StrokeStyle(lineWidth: weight + 1.35, lineCap: .round, lineJoin: .round)
    g.stroke(path, with: .color(paint(0x26554d, 0.76)), style: edge)
    g.stroke(path, with: .color(paint(0xfffff3)), style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
    if active > 0 {
        g.stroke(path, with: .color(paint(0xe7a63e, active)), lineWidth: weight * 0.58)
    }
}

struct Pane {
    let size: CGSize
    let lift: CGFloat
    var width: CGFloat { size.width }
    var height: CGFloat { size.height }
    var rise: CGFloat { min(width * 0.37, height * 0.43, 24) }
    var sill: CGFloat { height - 1.5 }
    var rail: CGFloat { sill - min(height * 0.205, 15) * lift }
    var jamb: CGFloat { 1.9 }
    var corner: CGFloat { jamb + min(3.2, width * 0.06) * lift }

    var arch: Path {
        Path { p in
            let m = width * 0.5
            let handle = (m-jamb)*0.65
            p.move(to: CGPoint(x: corner, y: rail))
            p.addLine(to: CGPoint(x: jamb, y: rise))
            p.addCurve(to: CGPoint(x: m, y: 1.8), control1: CGPoint(x: jamb, y: rise*0.41),
                       control2: CGPoint(x: m-handle, y: 1.8))
            p.addCurve(to: CGPoint(x: width-jamb, y: rise), control1: CGPoint(x: m+handle, y: 1.8),
                       control2: CGPoint(x: width-jamb, y: rise*0.41))
            p.addLine(to: CGPoint(x: width-corner, y: rail))
            p.closeSubpath()
        }
    }
}

func architecture(_ g: inout GraphicsContext, _ frame: CGRect) {
    guard frame.width > 6, frame.height > 6 else { return }
    var a = g
    a.translateBy(x: frame.minX, y: frame.minY)
    let pane = Pane(size: frame.size, lift: 0)
    let w = pane.width, h = pane.height
    let local = CGRect(origin: .zero, size: frame.size)
    a.fill(Path(local), with: .linearGradient(
        Gradient(colors: [paint(0x27665e), paint(0x70a991), paint(0xdaf2dd)]),
        startPoint: .zero, endPoint: CGPoint(x: 0, y: pane.rise + 1)))
    enamel(&a, Path(local), 1.7)
    // Mirror the cast scrolls at either spring of the arch.
    for right in [false, true] {
        var s = a
        if right { s.translateBy(x: w, y: 0); s.scaleBy(x: -1, y: 1) }
        let unit = min(1, pane.rise / 17, w / 49)
        s.scaleBy(x: unit, y: unit)
        let scroll = Path { p in
            p.move(to: CGPoint(x: 1.2,y: 15))
            p.addCurve(to: CGPoint(x: 6.2,y: 2.7), control1: CGPoint(x: 2,y: 10),control2: CGPoint(x: 11,y: 5))
            p.addCurve(to: CGPoint(x: 4.7,y: 6.3),control1: CGPoint(x: 2.5,y: 1),control2: CGPoint(x: 1.5,y: 6.7))
            p.addQuadCurve(to: CGPoint(x: 5.3,y: 4.6),control: CGPoint(x: 6.2,y: 6))
            p.move(to: CGPoint(x: 7.5,y: 6))
            p.addQuadCurve(to: CGPoint(x: 17,y: 1), control: CGPoint(x: 9,y: 1.3))
        }
        s.stroke(scroll, with: .color(paint(0xfffeed)), style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
        if w > 84 {
            let fan = Path { p in
                p.move(to: CGPoint(x: 10, y: 11))
                p.addQuadCurve(to: CGPoint(x: w*0.35, y: 1.1), control: CGPoint(x: w*0.12, y: 1))
                p.move(to: CGPoint(x: 16, y: 6))
                p.addQuadCurve(to: CGPoint(x: w*0.16, y: 0.7), control: CGPoint(x: w*0.12, y: 1.3))
            }
            s.stroke(fan, with: .color(.white), lineWidth: 1.25)
        }
    }
    a.fill(pane.arch, with: .linearGradient(Gradient(colors: [paint(0x9bcec4), paint(Paints.openShade), paint(0xe1f7ec)]),
           startPoint: CGPoint(x:0,y:h*0.65), endPoint: CGPoint(x:0,y:h)))
    enamel(&a, line(CGPoint(x:1.4,y:pane.sill), CGPoint(x:w-1.4,y:pane.sill)), 1.7)
}

struct Sash: View, Animatable {
    var lift: CGFloat
    let pressed: Bool
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }

    var body: some View {
        Canvas { g, size in
            let pane = Pane(size: size, lift: lift)
            let w = size.width, h = size.height
            let path = pane.arch
            let end = CGPoint(x:0, y:pane.rail)
            g.fill(path, with: .linearGradient(Gradient(colors: [
                paint(Paints.shade), paint(0xe1f4e6), paint(0xeef9ed), paint(0xc9ebdf), paint(Paints.shade)
            ]), startPoint:.zero, endPoint:end))
            if lift > 0 {
                var warm = g
                warm.opacity = lift
                warm.fill(path, with: .linearGradient(Gradient(colors: [
                    paint(0xf7cd73), paint(0xffefae), paint(0xfff8d7), paint(pressed ? 0xf5bf66 : 0xffe393)
                ]), startPoint:.zero, endPoint:end))
            }
            var glass = g
            glass.clip(to: path)
            for (f, width) in [(0.23, 0.25), (0.23 + 0.34*h/w, 0.075), (0.82,0.14)] {
                let left = f*w
                let shift = pane.rail * (0.53 + 0.23*lift)
                glass.stroke(line(CGPoint(x:left+shift, y:0), CGPoint(x:left,y:pane.rail)),
                             with: .color(.white.opacity(0.29 + 0.32*lift)), lineWidth: width*h)
            }
            glass.stroke(path, with: .color(paint(0x417d69,0.19)),lineWidth: 6)
            if lift > 0 {
                for side: CGFloat in [1,-1] {
                    let x = side > 0 ? 2 : w-2
                    let brace = line(CGPoint(x:x, y:pane.sill), CGPoint(x:x+side*min(11,w*0.21)*lift,y:pane.rail))
                    enamel(&g, brace, 1.6, active: lift)
                }
                g.stroke(line(CGPoint(x:pane.corner,y:pane.rail+1.4),CGPoint(x:w-pane.corner,y:pane.rail+1.4)),
                         with: .color(paint(0x765422,lift)), lineWidth: 2.2)
            }
            enamel(&g, path, 1.8 + 0.55*lift, active: lift)
            let hinge = CGRect(x:w*0.5-4, y:0.3,width:8,height:4.4)
            let cap = Path(roundedRect:hinge,cornerRadius:1.2)
            g.fill(cap,with:.color(paint(0xfffdf0)))
            g.stroke(cap,with:.color(paint(0x51746a)), lineWidth:0.9)
            g.fill(Path(CGRect(x:hinge.minX+1.2,y:1.2,width:5.6,height:2.5)), with:.color(paint(0xcf943b)))
        }
    }
}

func cornice(_ g: inout GraphicsContext, _ plan: HousePlan) {
    let rim = Path(roundedRect:plan.bounds.insetBy(dx:1.15,dy:1.15),cornerRadius:4)
    enamel(&g, rim, 1.6)
}

struct Breath: View {
    let preview: Bool
    @State private var dissipated = false
    var body: some View {
        Mist(progress: preview ? 0.53 : dissipated ? 1 : 0)
            .onAppear {
                if !preview { withAnimation(.linear(duration:1.65)) { dissipated = true } }
            }
    }
}

struct Mist: View, Animatable {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    static func opacity(_ t: Double) -> Double {
        min(1, max(0,(t-0.12)*5)) * max(0,min(1,(1-t)*1.8))
    }
    var body: some View {
        Canvas { g, size in
            let alpha = Self.opacity(progress)
            guard alpha > 0 else { return }
            let radius: CGFloat = min(14, size.width * 0.17, size.height * 0.27)
            let base = Pane(size:size, lift:1).rail + 3
            let center = size.width*0.5
            for i in -2...2 {
                let n = CGFloat(i)
                let t: CGFloat = max(0, (CGFloat(progress)-0.12-abs(n)*0.045)*1.25)
                let r: CGFloat = radius*(0.36 + t*0.96)*(i == 0 ? 1.22 : 0.9)
                let drift: CGFloat = sin(6*t+n)*t*3
                let offset = n*radius*(0.46+t*0.91) + drift
                let x = min(size.width-r, max(r, center+offset))
                let height = min(30,size.height*0.58) * (1-abs(n)*0.26)
                let y = min(size.height-r, max(r, base-t*t*height))
                let puff = Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
                g.fill(puff, with:.radialGradient(Gradient(colors:[.white.opacity(alpha), .white.opacity(0.83*alpha), .white.opacity(0)]), center: CGPoint(x:x,y:y), startRadius:0, endRadius:r))
            }
        }
    }
}
